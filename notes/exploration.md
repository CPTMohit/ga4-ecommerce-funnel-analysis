# Phase 2 Exploration Notes

Dataset: `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`  
All numbers below come directly from executed SQL files in `sql/` (each under the 1 GB `maximum_bytes_billed` cap).

---

## 1. Date Range & Volume (`sql/02_explore_date_range.sql`, 125.66 MB)

| Metric | Value |
|---|---|
| Min `event_date` | `20201101` |
| Max `event_date` | `20210131` |
| Distinct days (tables) | `92` |
| Total event rows | `4,295,584` |
| Distinct `user_pseudo_id` | `270,154` |
| Null or empty `user_pseudo_id` | `0` |
| Non-null `user_id` rows | `0` |
| Distinct non-null `user_id` | `0` |

**Key takeaway:** This is 3 full months of data (Nov 2020 – Jan 2021). Because `user_id` is completely empty (0 rows) in this obfuscated public sample, `user_pseudo_id` is our sole user identifier. That also means the same person on two devices/browsers appears as two different `user_pseudo_id` values — a key limitation we will note in the README.

---

## 2. Event Names & Counts (`sql/02_explore_events.sql`, 138.05 MB)

There are **17 distinct event names**:

| `event_name` | `event_count` | `distinct_users` | `% of events` |
|---|---:|---:|---:|
| `page_view` | 1,350,428 | 269,792 | 31.44% |
| `user_engagement` | 1,058,721 | 213,004 | 24.65% |
| `scroll` | 493,072 | 138,098 | 11.48% |
| **`view_item`** | **386,068** | **61,252** | **8.99%** |
| `session_start` | 354,970 | 267,116 | 8.26% |
| `first_visit` | 257,462 | 257,314 | 5.99% |
| `view_promotion` | 190,104 | 102,443 | 4.43% |
| **`add_to_cart`** | **58,543** | **12,545** | **1.36%** |
| **`begin_checkout`** | **38,757** | **9,715** | **0.90%** |
| `select_item` | 31,007 | 13,180 | 0.72% |
| `view_search_results` | 26,172 | 14,449 | 0.61% |
| `add_shipping_info` | 19,722 | 9,714 | 0.46% |
| `add_payment_info` | 13,899 | 5,751 | 0.32% |
| `select_promotion` | 9,450 | 8,164 | 0.22% |
| **`purchase`** | **5,692** | **4,419** | **0.13%** |
| `click` | 1,446 | 1,010 | 0.03% |
| `view_item_list` | 71 | 44 | 0.00% |

**Key takeaway:**
- Our 4 core funnel events (`view_item`, `add_to_cart`, `begin_checkout`, `purchase`) are bolded above.
- Those numbers are **raw** counts — they do **not** yet enforce time order per user. In Phase 3 we will count each `user_pseudo_id` once per step **only if they completed the previous step earlier in time**.
- Notice `add_shipping_info` (`9,714` users) and `add_payment_info` (`5,751` users) exist too, which is a nice clue for understanding where checkout drop-off happens.

---

## 3. Top-Level Schema & Nested Fields

Metadata lookup on `events_20210131` (0 bytes billed) shows **23 top-level columns**, including:
- **Scalar fields:** `event_date` (STRING), `event_timestamp` (INTEGER, microseconds), `event_name` (STRING), `user_id` (STRING), `user_pseudo_id` (STRING), `user_first_touch_timestamp` (INTEGER), `stream_id` (INTEGER), `platform` (STRING).
- **Repeated records (arrays of structs — require `UNNEST`):** `event_params`, `user_properties`, `items`.
- **Nullable records (structs — accessed with dot notation):** `device`, `geo`, `traffic_source`, `ecommerce`, `privacy_info`, `user_ltv`, `app_info`, `event_dimensions`.

### Nested Field Coverage (`sql/02_explore_users_and_nested.sql`, 258.65 MB)

> **Why a 14-day sample?** A dry-run scanning `event_params` + `items` across all 92 days estimated **1,978.99 MB** (over our 1 GB safety cap). We scoped this coverage check to `20210118`–`20210131` (258.65 MB).

| `event_name` | `event_count` | `has_ga_session_id` | `has_items` | `has_device_category` | `has_geo_country` | `has_first_user_source` | `has_first_user_medium` |
|---|---:|---:|---:|---:|---:|---:|---:|
| `view_item` | 46,758 | 46,758 (100%) | 32,121 (68.70%) | 46,758 (100%) | 46,758 (100%) | 46,758 (100%) | 46,758 (100%) |
| `add_to_cart` | 7,379 | 7,379 (100%) | 7,379 (100%) | 7,379 (100%) | 7,379 (100%) | 7,379 (100%) | 7,379 (100%) |
| `begin_checkout` | 6,331 | 6,331 (100%) | 6,331 (100%) | 6,331 (100%) | 6,331 (100%) | 6,331 (100%) | 6,331 (100%) |
| `purchase` | 738 | 738 (100%) | 738 (100%) | 738 (100%) | 738 (100%) | 738 (100%) | 738 (100%) |

**Key takeaway:**
- `device.category`, `geo.country`, and `traffic_source.source` / `medium` (which represent **first-user acquisition source**, not necessarily the session's source) are 100% populated on the 4 funnel events in the sample.
- `ga_session_id` inside `event_params` is 100% populated on the sample.
- Because `view_item` only has `items` on 68.70% of rows in the sample, we will **not** filter out events with empty `items` in the main funnel.
