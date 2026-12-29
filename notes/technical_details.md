# Technical Details & Audit Notes

This file holds the deeper SQL, validation, and data-quality details moved out of the main [README.md](../README.md) so the README stays quick to scan.

---

## 1. Strict Ordered Funnel vs. Unordered Purchase Counts

Two queries measure purchases in complementary ways across `2020-11-01` to `2021-01-31`:

- **Strict ordered funnel** ([`sql/03_funnel.sql`](../sql/03_funnel.sql), 170.83 MB): requires `view_item` → `add_to_cart` → `begin_checkout` → `purchase` in time order (`>=` previous step timestamp), counting each `user_pseudo_id` at most once per step via greedy earliest-timestamp chaining.
- **Unordered view-to-purchase** ([`sql/03_unordered_conversion.sql`](../sql/03_unordered_conversion.sql), 170.83 MB): counts all distinct purchasers regardless of order, and computes view-to-purchase rate using **only users with `view_item`** in both numerator and denominator.

| Metric | Users | Rate (base: `61,252` `view_item` users) |
|---|---:|---:|
| Distinct `view_item` users | 61,252 | 100.00% |
| Strict ordered purchasers (`view → cart → checkout → purchase`) | 2,856 | 4.66% |
| Viewed & purchased, NOT in strict 4-step order | 1,537 | — |
| **Viewed & purchased (unordered)** | **4,393** | **7.17%** |
| Purchased with NO `view_item` at all | 26 | *(excluded from rate)* |
| **All distinct purchasers** | **4,419** | *(not divided by `61,252`)* |

Reconciliation: `2,856 + 1,537 = 4,393`; `4,393 + 26 = 4,419`; `4,419 - 2,856 = 1,563`.

**Why greedy earliest-timestamp chaining beats `MIN()` per step:** If a user accidentally fired `add_to_cart` before `view_item` in November and then completed a valid `view → cart → checkout → purchase` in December, comparing `MIN(view) <= MIN(cart)` would wrongly reject them. Chaining `event_timestamp >= prev_step_ts` finds a valid sequence whenever one exists.

---

## 2. Timestamp Tie Check (`>=` vs. `>`)

From [`sql/03_funnel_tie_check.sql`](../sql/03_funnel_tie_check.sql) (170.83 MB):

| Step | `>=` (at or after) | `>` (strictly after) | Difference (`tie_diff`) |
|---|---:|---:|---:|
| `view_item` | 61,252 | 61,252 | 0 |
| `add_to_cart` | 12,538 | 12,052 | 486 |
| `begin_checkout` | 5,034 | 4,909 | 125 |
| `purchase` | 2,856 | 2,833 | 23 |

**Why `>=` was kept:** GA4 can batch multiple events from the same bundle under an identical microsecond timestamp (seen directly in our hand-check for user `1549372.9570751941`, bundle `-9694052784`). Keeping `>=` avoids dropping same-bundle progressions.

---

## 3. Skipped-Step Breakdown for `begin_checkout`

From [`sql/03_check_skipped_steps.sql`](../sql/03_check_skipped_steps.sql) (170.83 MB), explaining why `begin_checkout` drops from **`9,715`** raw distinct users to **`5,034`** strict ordered users:

| Group | Users |
|---|---:|
| `has_view_cart_and_checkout` (strict order) | 5,034 |
| `has_view_no_add_to_cart` | 3,981 |
| `checkout_before_cart` | 622 |
| `no_view_item_at_all` | 78 |
| **Total** | **9,715** |

---

## 4. Three-User Manual Hand-Check

Full event timelines live in [`notes/phase3_hand_check.md`](phase3_hand_check.md) (from [`sql/03_hand_check_users.sql`](../sql/03_hand_check_users.sql), 244.57 MB):

- `1111007.3250339243` (full converter): `view_item` → `add_to_cart` → 4× `begin_checkout` → `purchase` on `2020-12-11`. Counted once at steps 1–4.
- `1015216.5764188090` (checkout drop-off): `view_item` → 3× `add_to_cart` → 3× `begin_checkout`, no `purchase` on `2021-01-13`. Counted once at steps 1–3 only.
- `1549372.9570751941` (out-of-order purchase): `2020-11-21` had `view_item` → `begin_checkout` → 2× `purchase` (no `add_to_cart`); `2020-12-07` had `view_item` → 3× `add_to_cart` (including a same-timestamp bundle tie). Counted at steps 1–2 only.

---

## 5. Nested Fields Sampling & Query-Cap Decision

- Metadata check on `events_20210131` (0 bytes billed): 23 top-level columns; `event_params`, `user_properties`, and `items` are `REPEATED` records requiring `UNNEST`.
- A full-range dry-run scanning `event_params` + `items` estimated **1,978.99 MB**, exceeding our 1 GB (`1_000_000_000` bytes) cap.
- [`sql/02_explore_users_and_nested.sql`](../sql/02_explore_users_and_nested.sql) was scoped to 14 days (`20210118`–`20210131`, **258.65 MB**). On that sample, `ga_session_id`, `device.category`, `geo.country`, `traffic_source.source`, and `traffic_source.medium` were 100% populated on the 4 funnel events; `items` was populated on **32,121 / 46,758 (68.70%)** of `view_item` events (missing on **14,637**, or **31.30%**) and 100% of `add_to_cart` (`7,379`), `begin_checkout` (`6,331`), and `purchase` (`738`).

---

## 6. Segmentation Anchoring & Reconciliation

- [`sql/04_segments.sql`](../sql/04_segments.sql) (379.89 MB) anchors every `user_pseudo_id` to their earliest `view_item` event (`QUALIFY ROW_NUMBER() ... = 1`).
- Every dimension (`device`, `country`, `entry_month`, `first_user_traffic_source`) sums to the exact Phase 3 totals: `(61,252, 12,538, 5,034, 2,856)`.
- Full segment tables live in [`notes/phase4_segments.md`](phase4_segments.md). Note that mid-sized country checkout samples are small (for example, Italy `66` checkouts, South Korea `72`, Singapore `63`) and should not drive country-specific action plans.

---

## 7. Daily Trend Periods & Likely Tracking Problem Detail

From `funnel_daily_trend` (92 rows) and [`sql/05_check_cart_tracking_artifact.sql`](../sql/05_check_cart_tracking_artifact.sql) (179.02 MB):

| Period | Days | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall |
|---|---:|---:|---:|---:|---:|---:|
| `2020-11-01` to `2020-11-24` | 24 | 16,936 | 1,214 (7.17%) | 626 (51.57%) | 430 (68.69%) | 2.54% |
| `2020-11-25` to `2020-12-20` | 26 | 21,109 | 6,894 (32.66%) | 2,827 (41.01%) | 1,550 (54.83%) | 7.34% |
| `2020-12-21` to `2021-01-31` *(later period)* | 42 | 23,207 | 4,430 (19.09%) | 1,581 (35.69%) | 876 (55.41%) | 3.77% |

- Notable days: `2020-11-01` (`1.94%` view→cart), brief spike on `2020-11-17` (`29.43%`) and `2020-11-18` (`22.18%`), back down on `2020-11-19` (`6.77%`), then jump from `2020-11-24` (`7.24%`) → `2020-11-25` (`12.34%`) → `2020-11-26` (`34.15%`) → `2020-11-27` (`38.86%`) → peak `view→cart` on `2020-11-29` (`39.42%`) and peak overall conversion on `2020-11-30` (`11.37%`).
- Even in the **later period** (`2020-12-21` to `2021-01-31`), **22.94%** of checkout users still had no `add_to_cart` recorded, so it should **not** be treated as fully clean data.

---

## 8. Rebuildable BigQuery Sandbox Layer & Safety Rules

- Summary tables in `ga4_funnel` (location `US`): `funnel_overall` (4 rows), `funnel_daily_segments` (21,869 rows), `funnel_daily_trend` (92 rows).
- Built solely via DDL `CREATE OR REPLACE TABLE ... AS SELECT` inside [`scripts/build_tables.py`](../scripts/build_tables.py). No DML (`INSERT`, `UPDATE`, `DELETE`, `MERGE`) exists in any `.sql` file — enforced by `tests/test_tables.py`.
- `maximum_bytes_billed = 1_000_000_000` (1 GB) is enforced in [`scripts/bq_utils.py`](../scripts/bq_utils.py).
- Looker Studio calculated fields use weighted `SUM(numerator) / SUM(denominator)` ratios, never `AVG()` of daily percentages. Setup steps live in [`notes/phase6_looker_studio_guide.md`](phase6_looker_studio_guide.md).
