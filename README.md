# GA4 Ecommerce Marketing Funnel Analysis

![GA4 Ecommerce Marketing Funnel Dashboard](notes/dashboard.png)

> **5-line summary:**
> 1. **Question:** Where do shoppers drop off before buying on the Google Merchandise Store (`2020-11-01` to `2021-01-31`), and what 3 actions should we take?
> 2. **Biggest drop-off:** `view_item → add_to_cart` loses **48,714 of 61,252 users (79.53%)** in the strict ordered funnel (`18,777 / 23,207 = 80.91%` in the later period `2020-12-21` to `2021-01-31`).
> 3. **Likely data problem:** Before `2020-11-25`, **85.79%** of checkout users had no `add_to_cart` event recorded (vs. **18.58%–22.94%** after) — a likely tracking problem, not confirmed without tag logs.
> 4. **Purchase counts:** **2,856** users completed all 4 steps in order (**4.66%**), while **4,419** distinct users purchased overall (**7.17%** unordered `view_item`-to-`purchase` rate, `4,393 / 61,252`).
> 5. **Three actions:** Audit `add_to_cart` / self-referral tracking, test product-page improvements to lift `view_item → add_to_cart`, and reduce cart-to-checkout and payment-step friction.

---

## Method

- **Data:** `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` — **`2020-11-01` to `2021-01-31` (92 days)**, **`4,295,584`** events, **`17`** event names.
- **User ID:** `user_pseudo_id` (**`270,154`** distinct users, **`0`** nulls). Logged-in `user_id` is empty (**`0`** rows).
- **Strict ordered funnel** ([`sql/03_funnel.sql`](sql/03_funnel.sql)): `view_item → add_to_cart → begin_checkout → purchase`, each user counted once per step in time order (`>=` previous step timestamp).
- **Unordered view-to-purchase check** ([`sql/03_unordered_conversion.sql`](sql/03_unordered_conversion.sql)): counts all distinct purchasers and computes conversion using **only `view_item` users** in both numerator and denominator.
- **Segments & dashboard:** Users are anchored to their first `view_item` across `device`, `country`, `entry_month`, and **`first_user_traffic_source`** ([`sql/04_segments.sql`](sql/04_segments.sql)). Three rebuildable BigQuery Sandbox summary tables (`scripts/build_tables.py`, DDL only, 1 GB query cap) power the Looker Studio dashboard.

> Full SQL logic, timestamp tie check, skipped-step breakdown, 3-user hand-check, and nested-field notes are in [`notes/technical_details.md`](notes/technical_details.md).

---

## Key Findings

### 1. Strict Ordered Funnel vs. All Distinct Purchasers

| Step / Metric | Users | % of `view_item` (`61,252`) | % of Prev Step | Drop-off |
|---|---:|---:|---:|---:|
| 1. `view_item` | **61,252** | 100.00% | 100.00% | — |
| 2. `add_to_cart` | **12,538** | 20.47% | 20.47% | **48,714 (79.53%)** |
| 3. `begin_checkout` | **5,034** | 8.22% | 40.15% | **7,504 (59.85%)** |
| 4. `purchase` *(strict ordered funnel)* | **2,856** | **4.66%** | 56.73% | **2,178 (43.27%)** |
| Viewed & purchased *(no step order)* | **4,393** | **7.17%** | — | — |
| All distinct purchasers *(includes `26` with no `view_item`)* | **4,419** | *(not divided by `61,252`)* | — | — |

**Why `2,856` and `4,419` differ (in plain English):** `4,419` counts **every** buyer during those 92 days. Of those, **`2,856`** went through all 4 steps in order, **`1,537`** viewed a product and bought but skipped or reordered `add_to_cart` or `begin_checkout`, and **`26`** bought without any recorded `view_item` (so they are excluded from the **7.17%** rate).

Raw event counts ([`sql/02_explore_events.sql`](sql/02_explore_events.sql)) also show checkout users stay flat from `begin_checkout` (**`9,715`**) to `add_shipping_info` (**`9,714`**), then fall sharply at `add_payment_info` (**`5,751`**).

### 2. Likely Tracking Problem Before Nov 25

In the daily trend, `view_item → add_to_cart` spiked briefly on `2020-11-17` (**29.43%**) and `2020-11-18` (**22.18%**), fell back on `2020-11-19` (**6.77%**), then jumped permanently around `2020-11-25`–`26` (`2020-11-24`: **7.24%** → `2020-11-26`: **34.15%**). Checking checkout users ([`sql/05_check_cart_tracking_artifact.sql`](sql/05_check_cart_tracking_artifact.sql)) points to a **likely tracking problem** (unconfirmed without engineering/tag logs):

| Period (by user's first `begin_checkout`) | Checkout Users | No `add_to_cart` Recorded | `% Missing add_to_cart` | Purchased |
|---|---:|---:|---:|---:|
| `2020-11-01` to `2020-11-24` | 3,203 | 2,748 | **85.79%** | 1,134 |
| `2020-11-25` to `2020-12-20` | 4,215 | 783 | **18.58%** | 2,030 |
| `2020-12-21` to `2021-01-31` *(later period)* | 2,297 | 527 | **22.94%** | 1,255 |

In the **later period** (`2020-12-21` to `2021-01-31`), **`22.94%`** of checkout users still lack `add_to_cart`, so it is **not** fully clean data. Even so, `view_item → add_to_cart` remains the largest drop-off: **`4,430 / 23,207` (19.09% progressed; `18,777` or 80.91% dropped)**, followed by `add_to_cart → begin_checkout`: **`1,581 / 4,430` (35.69% progressed; `2,849` or 64.31% dropped)**, and `begin_checkout → purchase`: **`876 / 1,581` (55.41%; 3.77% overall)**.

### 3. Segment Highlights ([`sql/04_segments.sql`](sql/04_segments.sql))
- **Device is flat:** `desktop` (`35,710`, **4.56%** overall), `mobile` (`24,152`, **4.80%**), `tablet` (`1,390`, **4.89%**).
- **Entry month swings:** `2020-11` (`21,440`, **12.52%** `view→cart`, **46.52%** `cart→chk`, **3.54%** overall), `2020-12` (`21,359`, **30.33%**, **39.25%**, **6.61%**), `2021-01` (`18,453`, **18.28%**, **36.81%**, **3.72%**).
- **First-user traffic source** *(first-touch acquisition, not purchase session)*: `google / organic` (`20,207`, **19.45%** `view→cart`, **4.31%** overall) and `google / cpc` (`2,908`, **19.15%**, **4.33%**) sit slightly below `(direct) / (none)` (`14,284`, **20.93%**, **4.63%**). That gap is **small and observational** — not proof that search underperforms. `shop.googlemerchandisestore.com / referral` (`4,189`, **5.75%**) looks like a self-referral; `(data deleted) / (data deleted)` (`2,267`, **7.72%**) is redacted.
- **Country:** United States (`26,953`, **4.76%**), India (`5,795`, **4.52%**), and Canada (`4,653`, **4.81%**) make up **`37,401 / 61,252` (61.06%)** of viewers. Smaller markets have wide uncertainty (see Limits and [`notes/phase4_segments.md`](notes/phase4_segments.md)).

---

## 3 Recommendations

1. **Audit GA4 tracking and self-referrals before making big budget changes.**
   - **Evidence:** **85.79%** of checkout users before `2020-11-25` had no `add_to_cart` recorded, **18.58%–22.94%** still lacked it afterward, **`4,189`** viewers came from `shop.googlemerchandisestore.com / referral`, and `items` was empty on **31.30%** of sampled `view_item` events.
   - **Action:** Check whether `add_to_cart` fires on all quick-buy and saved-cart flows, exclude the store's own domain from referrals, and populate `items` on every `view_item` event.
   - **Metric:** Share of `begin_checkout` users with a recorded `add_to_cart`, and share of self-referral sessions.

2. **Test product-page changes to lift `view_item → add_to_cart`.**
   - **Evidence:** This is the biggest drop-off both across the full range (**48,714 / 61,252 = 79.53%**) and in the later period (**18,777 / 23,207 = 80.91%**).
   - **Action:** A/B test clearer price/shipping details, stock and size cues, and more prominent add-to-cart buttons on high-traffic product pages.
   - **Metric:** `view_item → add_to_cart` rate and `view_item → purchase` rate after the tracking audit.

3. **Simplify the move from cart to payment.**
   - **Evidence:** In the later period (`2020-12-21` to `2021-01-31`), **64.31%** of cart users (`2,849 / 4,430`) did not start checkout (`2021-01` was **36.81%**). In raw event totals, users stay flat from `begin_checkout` (**9,715**) to `add_shipping_info` (**9,714**) and drop at `add_payment_info` (**5,751**).
   - **Action:** Show shipping costs earlier, test guest checkout, and shorten the steps between shipping details and payment.
   - **Metric:** `add_to_cart → begin_checkout` rate and `add_shipping_info → add_payment_info` progression.

---

## Limits

- **No logged-in `user_id`:** `user_id` is null on 100% of rows; one person on two devices counts as two `user_pseudo_id` users.
- **Short, holiday-heavy window:** Only 92 days (`2020-11-01` to `2021-01-31`), overlapping Black Friday/Cyber Monday and December gifting.
- **Unconfirmed tracking gaps & obfuscation:** Missing `add_to_cart` events (**85.79%** pre-Nov-25; **18.58%–22.94%** after), duplicate sub-second events, `<Other>` / `(data deleted)` sources, and empty `items` on **31.30%** of sampled `view_item` rows.
- **First-user attribution only:** `traffic_source` reflects how a user first arrived, not the session where they bought.
- **Step-1 anchoring:** Users switching device, country, or month mid-journey are kept in their earliest `view_item` bucket.
- **No revenue or causality:** Counts only progression (no AOV, margin, or spend); differences across channels or periods are observational.
- **Small country samples:** Mid-sized markets have few checkouts (e.g., Italy `66`, South Korea `72`, Singapore `63`), so no country-specific actions are recommended here.

---

## Number Traceability

| Number(s) in README | Exact Source File | Bytes Scanned |
|---|---|---:|
| `2020-11-01`–`2021-01-31`, `92` days, `4,295,584` rows, `270,154` users, `0` `user_id` | [`sql/02_explore_date_range.sql`](sql/02_explore_date_range.sql) | 125.66 MB |
| `17` event names, raw users (`61,252`, `9,715`, `9,714`, `5,751`, `4,419`) | [`sql/02_explore_events.sql`](sql/02_explore_events.sql) | 138.05 MB |
| `items` missing on `31.30%` of sampled `view_item` events (`14,637 / 46,758`) | [`sql/02_explore_users_and_nested.sql`](sql/02_explore_users_and_nested.sql) | 258.65 MB |
| Strict ordered funnel (`61,252 → 12,538 → 5,034 → 2,856`) & drop-offs | [`sql/03_funnel.sql`](sql/03_funnel.sql) | 170.83 MB |
| Total purchasers (`4,419`), viewed & purchased (`4,393`, `7.17%`), `1,537`, `26` | [`sql/03_unordered_conversion.sql`](sql/03_unordered_conversion.sql) | 170.83 MB |
| Segments (`device`, `country`, `entry_month`, `first_user_traffic_source`) | [`sql/04_segments.sql`](sql/04_segments.sql) | 379.89 MB |
| Missing `add_to_cart` (`85.79%`, `18.58%`, `22.94%`, `3,203 / 4,215 / 2,297`) | [`sql/05_check_cart_tracking_artifact.sql`](sql/05_check_cart_tracking_artifact.sql) | 179.02 MB |
| Daily trend spikes (`2020-11-17`–`26`) & later period (`23,207`, `4,430`, `1,581`, `876`) | [`sql/05_create_funnel_daily_trend.sql`](sql/05_create_funnel_daily_trend.sql) | 1.02 MB |

---

## How to Reproduce (Free BigQuery Sandbox Only)
```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env   # add your free Sandbox project ID & credentials path

pytest -v                                              # offline checks (0 bytes)
python scripts/run_query.py sql/03_funnel.sql          # strict ordered funnel
python scripts/run_query.py sql/03_unordered_conversion.sql
python scripts/run_phase4.py                           # segments + reconciliation
python scripts/build_tables.py                         # rebuild 60-day Sandbox tables
```
See [`notes/`](notes/) for all phase notes, [`notes/technical_details.md`](notes/technical_details.md) for audit details, and [`notes/phase6_looker_studio_guide.md`](notes/phase6_looker_studio_guide.md) for Looker Studio steps.
