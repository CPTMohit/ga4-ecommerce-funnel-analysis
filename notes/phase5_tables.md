# Phase 5: Dashboard Summary Tables & Trend Check

Dataset: `ga4-funnel-sandbox-519118.ga4_funnel` (location: `US`)  
Rebuild command: `python scripts/build_tables.py`  
Method: DDL `CREATE OR REPLACE TABLE ... AS SELECT ...` (no DML, no streaming inserts — safe for BigQuery Sandbox). Sandbox tables expire after 60 days, so every table is 100% rebuildable from `sql/`.

---

## 1. Tables Built

| Table | Source SQL | Bytes Scanned | Rows | Purpose |
|---|---|---:|---:|---|
| `funnel_overall` | `sql/05_create_funnel_overall.sql` | 170.83 MB | 4 | Overall funnel steps, conversion & drop-off metrics |
| `funnel_daily_segments` | `sql/05_create_funnel_daily_segments.sql` | 379.89 MB | 21,869 | Grain: `(entry_date, device_category, country, first_user_traffic_source)` for interactive Looker Studio filters & cross-filtering |
| `funnel_daily_trend` | `sql/05_create_funnel_daily_trend.sql` | 1.02 MB | 92 | One row per `entry_date` (Nov 1, 2020 – Jan 31, 2021) for fast trend charts |

---

## 2. Reconciliation Check (`sql/05_verify_tables.sql`)

Expected Phase 3 totals: `(61252, 12538, 5034, 2856)`

| Table | Rows | `view_item` | `add_to_cart` | `begin_checkout` | `purchase` | Match? |
|---|---:|---:|---:|---:|---:|---|
| `funnel_overall` | 4 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |
| `funnel_daily_segments` | 21,869 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |
| `funnel_daily_trend` | 92 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |

---

## 3. Major Finding from the Daily Trend: Likely `add_to_cart` Tracking Problem Before Nov 25

Inspecting `funnel_daily_trend` revealed a sharp jump right around `2020-11-25` / `2020-11-26`:
- `2020-11-24`: `view_item=898`, `add_to_cart=65` (**7.24%**)
- `2020-11-25`: `view_item=916`, `add_to_cart=113` (**12.34%**)
- `2020-11-26`: `view_item=735`, `add_to_cart=251` (**34.15%**)
- `2020-11-27`: `view_item=700`, `add_to_cart=272` (**38.86%**)
- `2020-11-30`: `view_item=941`, `add_to_cart=358` (**38.04%**), **overall `view→purchase` = 11.37%** (peak day)
- Lowest day: `2020-11-01` (`view_item=516`, `add_to_cart=10`, **1.94%**, overall **0.58%**).

### Period Summary (from `outputs/phase5_daily_trend.json`)

| Period | Days | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall |
|---|---:|---:|---:|---:|---:|---:|
| `2020-11-01` to `2020-11-24` | 24 | 16,936 | 1,214 (7.17%) | 626 (51.57%) | 430 (68.69%) | 2.54% |
| `2020-11-25` to `2020-12-20` | 26 | 21,109 | 6,894 (32.66%) | 2,827 (41.01%) | 1,550 (54.83%) | 7.34% |
| `2020-12-21` to `2021-01-31` | 42 | 23,207 | 4,430 (19.09%) | 1,581 (35.69%) | 876 (55.41%) | 3.77% |

### Diagnostic Check (`sql/05_check_cart_tracking_artifact.sql`, 179.02 MB)

| Period (by user's first `begin_checkout`) | `users_with_checkout` | `checkout_users_no_cart` | `% missing add_to_cart` | `checkout_users_who_purchased` |
|---|---:|---:|---:|---:|
| `2020-11-01` to `2020-11-24` | 3,203 | 2,748 | **85.79%** | 1,134 |
| `2020-11-25` to `2020-12-20` | 4,215 | 783 | **18.58%** | 2,030 |
| `2020-12-21` to `2021-01-31` | 2,297 | 527 | **22.94%** | 1,255 |
| **Total** | **9,715** | **4,058** | — | **4,419** |

**What this means:**
- Before `2020-11-25`, **85.79%** of users who began checkout had **no `add_to_cart` event recorded** — pointing to a **likely tracking problem** before Nov 25 (unconfirmed without engineering/tag logs; holiday promo demand also began around Thanksgiving/Black Friday).
- After `2020-11-25`, missing `add_to_cart` fell sharply to **18.58%–22.94%** — still a ~1-in-5 gap worth auditing.
- Even in the **later period** (`2020-12-21` to `2021-01-31`, which should not be treated as fully clean data), **`view_item → add_to_cart` is only 19.09%**, so it remains the biggest drop-off step by volume and rate.
