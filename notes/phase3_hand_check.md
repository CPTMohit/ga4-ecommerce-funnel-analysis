# Phase 3: Strict Time-Ordered Funnel & Hand-Check

Date range: `2020-11-01` to `2021-01-31` (92 days)  
Identifier: `user_pseudo_id` (counted at most once per step)  
Ordering rule: greedy earliest-timestamp matching (`>=` for same-bundle timestamp ties)

---

## 1. Funnel Results (`sql/03_funnel.sql`, 170.83 MB)

| Step | Event Name | Ordered Users | % of Step 1 | % of Prev Step | Drop-off Users | Drop-off % | Raw Distinct Users (Phase 2) |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1 | `view_item` | 61,252 | 100.00% | 100.00% | 0 | 0.00% | 61,252 |
| 2 | `add_to_cart` | 12,538 | 20.47% | 20.47% | 48,714 | 79.53% | 12,545 |
| 3 | `begin_checkout` | 5,034 | 8.22% | 40.15% | 7,504 | 59.85% | 9,715 |
| 4 | `purchase` | 2,856 | 4.66% | 56.73% | 2,178 | 43.27% | 4,419 |

**Monotonicity check:** `61,252 >= 12,538 >= 5,034 >= 2,856` — **PASS** (counts never increase).

**Biggest drop-off:**
- **By volume and rate:** `view_item` → `add_to_cart` loses **48,714 users (79.53%)**.
- **Second largest rate:** `add_to_cart` → `begin_checkout` loses **7,504 users (59.85%)**.
- **Checkout drop-off:** `begin_checkout` → `purchase` loses **2,178 users (43.27%)**.

---

## 2. Timestamp Tie Check (`sql/03_funnel_tie_check.sql`, 170.83 MB)

Comparing `>=` (at or after previous step timestamp) vs. `>` (strictly after):

| Step | `users_ge` (`>=`) | `users_gt` (`>`) | `tie_diff` |
|---|---:|---:|---:|
| `view_item` | 61,252 | 61,252 | 0 |
| `add_to_cart` | 12,538 | 12,052 | 486 |
| `begin_checkout` | 5,034 | 4,909 | 125 |
| `purchase` | 2,856 | 2,833 | 23 |

**Why we kept `>=`:** Some events in the same GA4 bundle share the exact same microsecond timestamp (for example, User 3 below has `add_to_cart` and `view_item` at `1607358244467182` in bundle `-9694052784`). Using `>=` avoids discarding valid same-bundle progressions.

---

## 3. Why `begin_checkout` Dropped from 9,715 Raw to 5,034 Ordered (`sql/03_check_skipped_steps.sql`, 170.83 MB)

Every raw `begin_checkout` user is accounted for:

| Group | Users |
|---|---:|
| `has_view_cart_and_checkout` (strict order) | 5,034 |
| `has_view_no_add_to_cart` | 3,981 |
| `checkout_before_cart` | 622 |
| `no_view_item_at_all` | 78 |
| **Total** | **9,715** |

Reconciliation: `5,034 + 3,981 + 622 + 78 = 9,715` (matches Phase 2 raw `begin_checkout` users exactly).

---

## 4. Hand-Check of 3 Real Users (`sql/03_find_hand_check_candidates.sql`, `sql/03_hand_check_users.sql`)

### User 1: Full Converter — `1111007.3250339243`

| UTC Timestamp | Event | Counted? |
|---|---|---|
| `2020-12-11 07:20:30.989339` | `view_item` | Step 1 ✅ |
| `2020-12-11 07:20:37.430482` | `add_to_cart` | Step 2 ✅ (+6.4 s) |
| `2020-12-11 07:21:40.142302` | `begin_checkout` | Step 3 ✅ (+62.7 s) |
| `2020-12-11 07:21:40.178288` | `begin_checkout` | Duplicate — ignored |
| `2020-12-11 07:24:02.423123` | `begin_checkout` | Duplicate — ignored |
| `2020-12-11 07:24:02.470176` | `begin_checkout` | Duplicate — ignored |
| `2020-12-11 07:25:34.281757` | `purchase` | Step 4 ✅ (+234.1 s after first checkout) |

**Result:** Counted once at steps 1, 2, 3, 4. **Matches SQL: YES.**

### User 2: Checkout Drop-off — `1015216.5764188090`

| UTC Timestamp | Event | Counted? |
|---|---|---|
| `2021-01-13 20:58:53.860042` | `view_item` | Step 1 ✅ |
| `2021-01-13 20:59:05.306264` | `add_to_cart` | Step 2 ✅ |
| `2021-01-13 20:59:14.474677` | `add_to_cart` | Duplicate — ignored |
| `2021-01-13 20:59:20.406258` | `add_to_cart` | Duplicate — ignored |
| `2021-01-13 21:01:34.681415` | `begin_checkout` | Step 3 ✅ |
| `2021-01-13 21:01:34.876919` | `begin_checkout` | Duplicate — ignored |
| `2021-01-13 21:01:34.892361` | `begin_checkout` | Duplicate — ignored |

*(No `purchase` event.)*

**Result:** Counted once at steps 1, 2, 3; NOT counted at step 4. **Matches SQL: YES.**

### User 3: Out-of-Order Purchase — `1549372.9570751941`

| UTC Timestamp | Event | Bundle ID | Counted? |
|---|---|---|---|
| `2020-11-21 17:07:41.905440` | `view_item` | `-2190672164` | Step 1 ✅ |
| `2020-11-21 17:07:46.372677` | `view_item` | `-9088977207` | Duplicate — ignored |
| `2020-11-21 17:40:43.897772` | `view_item` | `65116117` | Duplicate — ignored |
| `2020-11-21 17:41:31.298658` | `begin_checkout` | `-5813998495` | Skipped `add_to_cart` — NOT Step 3 |
| `2020-11-21 17:42:45.042955` | `purchase` | `7637483591` | No prior ordered Step 3 — NOT Step 4 |
| `2020-11-21 17:42:45.072117` | `purchase` | `-8343249862` | No prior ordered Step 3 — NOT Step 4 |
| `2020-12-07 16:23:37.034828` | `view_item` | `-4128394293` | Duplicate — ignored |
| `2020-12-07 16:23:49.270228` | `add_to_cart` | `-8615837790` | Step 2 ✅ (after Step 1) |
| `2020-12-07 16:23:59.020399` | `add_to_cart` | `-6499180542` | Duplicate — ignored |
| `2020-12-07 16:24:04.467182` | `add_to_cart` | `-9694052784` | Same-timestamp bundle tie with `view_item` |
| `2020-12-07 16:24:04.467182` | `view_item` | `-9694052784` | Same-timestamp bundle tie with `add_to_cart` |
| `2020-12-07 16:24:39.751558` | `view_item` | `-3166431158` | Duplicate — ignored |

**Result:** Counted at steps 1 and 2 only (`ord_view=true`, `ord_cart=true`, `ord_checkout=false`, `ord_purchase=false`). Even though this user purchased in November, they never had an `add_to_cart` before that checkout/purchase. **Matches SQL: YES.**
