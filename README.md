# GA4 Ecommerce Marketing Funnel Analysis

![GA4 Ecommerce Marketing Funnel Dashboard](notes/dashboard.png)

## Question
Where do online shoppers drop off before buying on the Google Merchandise Store (`bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`), and what **3 actions** should we take?

---

## Method

1. **Scope & Identifier** ([`sql/02_explore_date_range.sql`](sql/02_explore_date_range.sql))
   - Full available range: **`2020-11-01` to `2021-01-31` (92 days)**, **`4,295,584`** event rows, **`17`** distinct event names.
   - Identifier: **`user_pseudo_id`** (**`270,154`** distinct users, **`0`** nulls). Logged-in `user_id` is empty (**`0`** non-null rows) in this anonymized public sample.
2. **Strict Time-Ordered Funnel** ([`sql/03_funnel.sql`](sql/03_funnel.sql))
   - Steps: `view_item` → `add_to_cart` → `begin_checkout` → `purchase`.
   - Each `user_pseudo_id` is counted **at most once per step**, using **greedy earliest-timestamp chaining** (`>=` previous step timestamp):
     - Unlike comparing `MIN(view_ts) <= MIN(cart_ts)`, chaining `>=` guarantees we find a valid ordered sequence even if a user fired an out-of-order event earlier.
     - Tie-check ([`sql/03_funnel_tie_check.sql`](sql/03_funnel_tie_check.sql)): using `>=` vs. `>` retains **`486`** users at `add_to_cart`, **`125`** at `begin_checkout`, and **`23`** at `purchase` who had same-bundle identical microsecond timestamps.
   - Verified manually on **3 real users** ([`notes/phase3_hand_check.md`](notes/phase3_hand_check.md)): a full converter with duplicate checkouts (`1111007.3250339243`), a checkout drop-off (`1015216.5764188090`), and an out-of-order purchase skipping `add_to_cart` (`1549372.9570751941`).
3. **Segmentation & Exact Reconciliation** ([`sql/04_segments.sql`](sql/04_segments.sql))
   - Every user is anchored to their **earliest `view_item` event** (`QUALIFY ROW_NUMBER() ... = 1`) so each user appears in **exactly one** bucket per dimension (`device`, `country`, `entry_month`, **`first_user_traffic_source`**).
   - All 4 dimensions reconcile exactly to Phase 3 (`61,252 / 12,538 / 5,034 / 2,856`).
4. **Rebuildable Dashboard Layer** ([`scripts/build_tables.py`](scripts/build_tables.py))
   - Created 3 summary tables in BigQuery Sandbox (`ga4_funnel`) using **DDL only** (`CREATE OR REPLACE TABLE ... AS SELECT`, zero DML):
     - `funnel_overall` (**4** rows)
     - `funnel_daily_segments` (**21,869** rows — powers Looker Studio cross-filtering across date, device, country, and first-user traffic source)
     - `funnel_daily_trend` (**92** rows — daily monitoring and tracking-artifact check)
   - All rates in Looker Studio use weighted `SUM(numerator) / SUM(denominator)` calculated fields (never `AVG()` of daily percentages).

---

## Key Findings

### 1. Overall Ordered Funnel (Full 92-Day Range)
From [`sql/03_funnel.sql`](sql/03_funnel.sql) and [`sql/02_explore_events.sql`](sql/02_explore_events.sql):

| Step | Event | Ordered Users | % of Step 1 | % of Prev Step | Drop-off Users | Drop-off % | Raw Distinct Users |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1 | `view_item` | **61,252** | 100.00% | 100.00% | 0 | 0.00% | 61,252 |
| 2 | `add_to_cart` | **12,538** | 20.47% | 20.47% | **48,714** | **79.53%** | 12,545 |
| 3 | `begin_checkout` | **5,034** | 8.22% | 40.15% | **7,504** | **59.85%** | 9,715 |
| 4 | `purchase` | **2,856** | 4.66% | 56.73% | **2,178** | **43.27%** | 4,419 |

- **Biggest drop-off:** `view_item → add_to_cart` loses **48,714 users (79.53%)** across the full range.
- **Why `begin_checkout` dropped from `9,715` raw to `5,034` ordered** ([`sql/03_check_skipped_steps.sql`](sql/03_check_skipped_steps.sql)): `5,034` strict order + **`3,981`** had no `add_to_cart` at all + **`622`** began checkout before their first `add_to_cart` + **`78`** had no `view_item` at all = **`9,715`**.
- **Checkout sub-step clue** ([`sql/02_explore_events.sql`](sql/02_explore_events.sql)): raw users stay flat from `begin_checkout` (**`9,715`**) to `add_shipping_info` (**`9,714`**), then fall sharply at `add_payment_info` (**`5,751`**).

### 2. Major Data-Quality Catch: `add_to_cart` Tracking Gap Before Nov 25
Inspecting the daily trend (`funnel_daily_trend`) showed a brief 2-day spike (`2020-11-17`: **29.43%**, `2020-11-18`: **22.18%**, back to **6.77%** on `2020-11-19`) followed by a permanent jump around **`2020-11-25`–`26`** (`2020-11-24`: **7.24%** → `2020-11-25`: **12.34%** → `2020-11-26`: **34.15%** → peak `2020-11-29`: **39.42%** `view→cart`; peak overall conversion `2020-11-30`: **11.37%**).

Checking users who started checkout confirmed it ([`sql/05_check_cart_tracking_artifact.sql`](sql/05_check_cart_tracking_artifact.sql)):

| Period (by user's first `begin_checkout`) | Checkout Users | No `add_to_cart` Recorded | `% Missing add_to_cart` | Purchased |
|---|---:|---:|---:|---:|
| `2020-11-01` to `2020-11-24` | 3,203 | 2,748 | **85.79%** | 1,134 |
| `2020-11-25` to `2020-12-20` | 4,215 | 783 | **18.58%** | 2,030 |
| `2020-12-21` to `2021-01-31` | 2,297 | 527 | **22.94%** | 1,255 |

- **Post-holiday baseline (`2020-12-21` to `2021-01-31`, 42 days):** `23,207` viewers → **`4,430` add_to_cart (`19.09%`)** → **`1,581` checkout (`35.69%`)** → **`876` purchase (`55.41%`, `3.77%` overall)**. Even after removing the pre-Nov-25 artifact and holiday surge, **`view_item → add_to_cart` still drops 80.91% (`18,777 / 23,207`)** and **`add_to_cart → begin_checkout` drops 64.31% (`2,849 / 4,430`)**.

### 3. Segment Highlights ([`sql/04_segments.sql`](sql/04_segments.sql))
- **Device is flat (not the bottleneck):** `desktop` (`35,710` viewers, **4.56%** overall), `mobile` (`24,152`, **4.80%**), `tablet` (`1,390`, **4.89%**).
- **Entry Month swings sharply** (reflecting both the tracking artifact and holiday demand): `2020-11` (`21,440` viewers, **12.52%** `view→cart`, **46.52%** `cart→chk`, **3.54%** overall), `2020-12` (`21,359`, **30.33%**, **39.25%**, **6.61%**), `2021-01` (`18,453`, **18.28%**, **36.81%**, **3.72%**).
- **First-User Traffic Source** *(GA4 `traffic_source` = how the user first discovered the site, not necessarily the purchase session)*:
  - Largest channels: `google / organic` (`20,207`, **19.45%** `view→cart`, **4.31%** overall) and `(direct) / (none)` (`14,284`, **20.93%**, **4.63%**).
  - Paid search (`google / cpc`, `2,908` viewers) had the lowest clean major-channel `view→cart` (**19.15%**, **4.33%** overall).
  - `shop.googlemerchandisestore.com / referral` (`4,189`, **5.75%** overall) indicates **self-referral** traffic.
  - `(data deleted) / (data deleted)` (`2,267`, **7.72%**) is redacted by Google and not actionable.
- **Country:** Top 3 markets drive **`37,401 / 61,252` (61.06%)** of viewers — United States (`26,953`, **4.76%**), India (`5,795`, **4.52%**), Canada (`4,653`, **4.81%**). Checkout→purchase lags in Italy (**45.45%**, `30 / 66`), South Korea (**45.83%**, `33 / 72`), and Singapore (**49.21%**, `31 / 63`), though sample sizes are small.

---

## 3 Recommendations

1. **Fix GA4 tracking & attribution hygiene before shifting marketing budget.**
   - *Evidence:* **85.79%** of checkout users before `2020-11-25` had no `add_to_cart` recorded, **18.58%–22.94%** still lacked it afterward, **`4,189`** viewers carried the self-referral `shop.googlemerchandisestore.com / referral`, and `items` was empty on **31.30%** of sampled `view_item` events (`14,637 / 46,758`).
   - *Action:* Audit `add_to_cart` firing on quick-buy/saved-cart paths, configure referral exclusions for the store domain, and populate `items` consistently on `view_item`.
   - *Metric to track:* `% of begin_checkout users with a prior add_to_cart` (drive toward 100%) and self-referral share (drive toward 0%).

2. **Run product-page experiments to lift `view_item → add_to_cart`, starting with `google / organic` and `google / cpc`.**
   - *Evidence:* `view_item → add_to_cart` is the biggest drop-off both across the full range (**48,714 users / 79.53%**) and in the cleaner post-holiday baseline (**18,777 / 23,207 = 80.91%**). Search traffic underperforms `(direct) / (none)` (**20.93%**): `google / organic` (**19.45%**) and `google / cpc` (**19.15%**).
   - *Action:* A/B test clearer pricing/shipping info, inventory/sizing visibility, and add-to-cart CTA placement on top landing pages; align `google / cpc` ad copy with the destination product page.
   - *Metric to track:* `view_item → add_to_cart` rate and `view_item → purchase` rate on a clean post-fix baseline.

3. **Reduce cart-to-checkout and shipping-to-payment friction.**
   - *Evidence:* In the post-holiday baseline (`2020-12-21` to `2021-01-31`), **64.31%** of cart users (`2,849 / 4,430`) did not begin checkout (`2021-01` hit **36.81%** `cart→checkout`, the lowest month). Raw event counts stay flat from `begin_checkout` (**9,715**) to `add_shipping_info` (**9,714**) before dropping to `add_payment_info` (**5,751**).
   - *Action:* Simplify cart-to-checkout flow, surface shipping/delivery costs before payment, test guest checkout and cart-recovery reminders, and review checkout/payment methods in lower-converting markets (Italy, South Korea, Singapore) once larger samples accumulate.
   - *Metric to track:* `add_to_cart → begin_checkout` rate and `add_shipping_info → add_payment_info` progression.

---

## Limits

- **No logged-in `user_id`:** `user_id` is null on **100%** of rows, so `user_pseudo_id` approximates a user. One person using multiple devices or clearing cookies appears as multiple users.
- **92-day holiday-skewed window:** Only `2020-11-01` to `2021-01-31` is available, heavily shaped by Black Friday/Cyber Monday and December gifting.
- **Tracking & obfuscation artifacts:** Missing `add_to_cart` events (**85.79%** pre-Nov-25; **18.58%–22.94%** post-Nov-25), duplicate sub-second event firings (observed in our 3-user hand-check), `<Other>` / `(data deleted)` traffic sources, and empty `items` on **31.30%** of sampled `view_item` events.
- **First-user attribution only:** `traffic_source` in `events_*` reflects **first-user** acquisition, not the session-level channel of the purchase.
- **Step-1 anchoring:** Users who switched devices, countries, or months mid-journey are attributed solely to their earliest `view_item` event to prevent double-counting.
- **No revenue / causal inference:** This analysis tracks user progression counts (not margin, AOV, or ad spend), and all segment differences are observational — experiments are needed to prove causality.
- **Small country samples:** Mid-sized markets like Italy (`66` checkouts), South Korea (`72`), and Singapore (`63`) have wide uncertainty bands.

---

## Number Traceability

| Number(s) in README | Exact Source File | Bytes Scanned |
|---|---|---:|
| `2020-11-01`–`2021-01-31`, `92` days, `4,295,584` rows, `270,154` users, `0` `user_id` | [`sql/02_explore_date_range.sql`](sql/02_explore_date_range.sql) | 125.66 MB |
| `17` event names, raw counts (`61,252`, `12,545`, `9,715`, `4,419`, `9,714`, `5,751`) | [`sql/02_explore_events.sql`](sql/02_explore_events.sql) | 138.05 MB |
| `items` on `32,121 / 46,758` (`68.70%`) sampled `view_item` rows | [`sql/02_explore_users_and_nested.sql`](sql/02_explore_users_and_nested.sql) | 258.65 MB |
| Ordered funnel (`61,252 → 12,538 → 5,034 → 2,856`) & drop-offs | [`sql/03_funnel.sql`](sql/03_funnel.sql) | 170.83 MB |
| Tie-check diffs (`486`, `125`, `23`) | [`sql/03_funnel_tie_check.sql`](sql/03_funnel_tie_check.sql) | 170.83 MB |
| Skipped-step breakdown (`5,034 + 3,981 + 622 + 78 = 9,715`) | [`sql/03_check_skipped_steps.sql`](sql/03_check_skipped_steps.sql) | 170.83 MB |
| 3 hand-checked real users | [`sql/03_hand_check_users.sql`](sql/03_hand_check_users.sql) | 244.57 MB |
| Device, country, entry month, first-user traffic source segments | [`sql/04_segments.sql`](sql/04_segments.sql) | 379.89 MB |
| Tracking gap (`85.79%`, `18.58%`, `22.94%`) | [`sql/05_check_cart_tracking_artifact.sql`](sql/05_check_cart_tracking_artifact.sql) | 179.02 MB |
| Daily trend periods, Nov 17–18 spike, Nov 25–26 jump, peaks | [`sql/05_create_funnel_daily_trend.sql`](sql/05_create_funnel_daily_trend.sql) | 1.02 MB |

---

## Project Structure
```text
ga4-funnel/
├── notes/            # Exploration notes, hand-checks, Looker Studio guide, dashboard.png
├── scripts/          # BigQuery helpers, query runner, Phase 4 & Phase 5 runners
├── sql/              # Standalone .sql files (source of truth, zero DML)
├── tests/            # pytest unit, reconciliation, DML-guard, and README checks
├── .env.example      # Template for local config (no secrets)
├── .gitignore        # Excludes .env, keys/, *.json, .venv/, outputs/
├── requirements.txt  # Pinned Python dependencies
└── README.md         # Final portfolio write-up
```

## How to Reproduce (Free BigQuery Sandbox Only)
```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env   # add your free Sandbox project ID & credentials path

pytest -v                                              # offline checks (0 bytes)
python scripts/run_query.py sql/03_funnel.sql --dry-run # dry-run estimate first
python scripts/run_query.py sql/03_funnel.sql          # core ordered funnel
python scripts/run_phase4.py                           # segments + reconciliation
python scripts/build_tables.py                         # rebuild 60-day Sandbox tables
```

## Free-Tier & Safety Rules
- **BigQuery Sandbox only**: no billing, no streaming inserts, no DML (`INSERT`, `UPDATE`, `DELETE`, `MERGE` — enforced by `tests/test_tables.py`).
- **1 GB query cap**: `maximum_bytes_billed = 1_000_000_000` enforced in `scripts/bq_utils.py`.
- **Rebuildable tables**: Sandbox tables expire after 60 days; `python scripts/build_tables.py` recreates all 3 tables from `sql/`.
- **Secrets protected**: `.env` and `keys/*.json` are git-ignored and never committed or printed.
