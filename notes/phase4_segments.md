# Phase 4: Segmented Funnel Analysis & Reconciliation

Query: `sql/04_segments.sql` (379.89 MB scanned, 125 rows returned)  
Runner: `scripts/run_phase4.py`  
Rule: Every `user_pseudo_id` is anchored to their earliest `view_item` event so every user appears in **exactly one** bucket per dimension.

---

## 1. Reconciliation vs. Phase 3

Expected totals from Phase 3 (`sql/03_funnel.sql`): `(61,252, 12,538, 5,034, 2,856)`

| Segment Dimension | Distinct Buckets | `view_item` | `add_to_cart` | `begin_checkout` | `purchase` | Match Phase 3? |
|---|---:|---:|---:|---:|---:|---|
| `device` | 3 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |
| `country` | 109 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |
| `entry_month` | 3 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |
| `first_user_traffic_source` | 10 | 61,252 | 12,538 | 5,034 | 2,856 | ✅ Exact match |

---

## 2. By Device (`device.category`)

| Device | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall (`view→purchase`) |
|---|---:|---:|---:|---:|---:|
| `desktop` | 35,710 | 7,248 (20.30%) | 2,900 (40.01%) | 1,629 (56.17%) | 4.56% |
| `mobile` | 24,152 | 5,016 (20.77%) | 2,025 (40.37%) | 1,159 (57.23%) | 4.80% |
| `tablet` | 1,390 | 274 (19.71%) | 109 (39.78%) | 68 (62.39%) | 4.89% |

**Takeaway:** Conversion rates are nearly identical across desktop (4.56%) and mobile (4.80%). Device is **not** the primary bottleneck in this dataset.

---

## 3. By Entry Month (month of user's first `view_item`)

| Entry Month | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall (`view→purchase`) |
|---|---:|---:|---:|---:|---:|
| `2020-11` | 21,440 | 2,685 (12.52%) | 1,249 (46.52%) | 758 (60.69%) | 3.54% |
| `2020-12` | 21,359 | 6,479 (30.33%) | 2,543 (39.25%) | 1,412 (55.52%) | 6.61% |
| `2021-01` | 18,453 | 3,374 (18.28%) | 1,242 (36.81%) | 686 (55.23%) | 3.72% |

**Takeaway:**
- December (`2020-12`) had nearly the same viewer count as November (`21,359` vs. `21,440`) yet **2.4× higher `view→cart` rate (`30.33%` vs. `12.52%`)** and nearly double overall conversion (`6.61%` vs. `3.54%`).
- January (`2021-01`) had the **lowest `cart→checkout` rate (`36.81%`)** and lowest `checkout→purchase` rate (`55.23%`).
- **Caution:** Before attributing the Nov→Dec jump purely to holiday demand, we will inspect the daily trend in Phase 5 to check for any sudden tracking change or data artifact.

---

## 4. By First-User Traffic Source (`traffic_source.source / medium`)

> **Labeling note:** In GA4's `events_*` export, `traffic_source` is the shopper's **first-user acquisition source** (how they originally discovered the site), *not* necessarily the campaign/channel of the session where they bought. Values like `<Other>` and `(data deleted)` come from Google's obfuscation of the public sample.

| First-User Source / Medium | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall |
|---|---:|---:|---:|---:|---:|
| `google / organic` | 20,207 | 3,931 (19.45%) | 1,539 (39.15%) | 871 (56.60%) | 4.31% |
| `(direct) / (none)` | 14,284 | 2,990 (20.93%) | 1,178 (39.40%) | 662 (56.20%) | 4.63% |
| `<Other> / <Other>` | 9,721 | 1,968 (20.24%) | 774 (39.33%) | 417 (53.88%) | 4.29% |
| `<Other> / referral` | 5,814 | 1,197 (20.59%) | 489 (40.85%) | 279 (57.06%) | 4.80% |
| `shop.googlemerchandisestore.com / referral` | 4,189 | 918 (21.91%) | 402 (43.79%) | 241 (59.95%) | 5.75% |
| `google / cpc` | 2,908 | 557 (19.15%) | 223 (40.04%) | 126 (56.50%) | 4.33% |
| `(data deleted) / (data deleted)` | 2,267 | 603 (26.60%) | 287 (47.60%) | 175 (60.98%) | 7.72% |
| `<Other> / organic` | 1,825 | 364 (19.95%) | 138 (37.91%) | 82 (59.42%) | 4.49% |
| `<Other> / (data deleted)` | 36 | 10 (27.78%) | 4 (40.00%) | 3 (75.00%) | 8.33% |
| `(data deleted) / referral` | 1 | 0 (0.00%) | 0 (0.00%) | 0 (0.00%) | 0.00% |

**Takeaway:**
- `google / organic` (33.0% of viewers) and `google / cpc` (paid search) sit slightly below `(direct) / (none)` on `view→cart` (`19.45%` and `19.15%` vs. `20.93%`). That difference is **small and observational** — not proof that search traffic underperforms.
- `shop.googlemerchandisestore.com / referral` converts highest among non-redacted channels (`5.75%`), which looks like a **self-referral** (worth checking cross-domain / referral exclusion settings!).
- `(data deleted) / (data deleted)` converts at `7.72%` — because it's redacted, do **not** treat it as an actionable marketing channel.

---

## 5. By Country (`geo.country` — Top 15 + Other 94)

| Country | `view_item` | `add_to_cart` (rate) | `begin_checkout` (rate) | `purchase` (rate) | Overall |
|---|---:|---:|---:|---:|---:|
| United States | 26,953 | 5,601 (20.78%) | 2,239 (39.98%) | 1,282 (57.26%) | 4.76% |
| India | 5,795 | 1,161 (20.03%) | 459 (39.53%) | 262 (57.08%) | 4.52% |
| Canada | 4,653 | 992 (21.32%) | 406 (40.93%) | 224 (55.17%) | 4.81% |
| United Kingdom | 1,941 | 397 (20.45%) | 152 (38.29%) | 87 (57.24%) | 4.48% |
| France | 1,205 | 234 (19.42%) | 94 (40.17%) | 58 (61.70%) | 4.81% |
| Spain | 1,119 | 232 (20.73%) | 101 (43.53%) | 58 (57.43%) | 5.18% |
| China | 1,049 | 224 (21.35%) | 87 (38.84%) | 47 (54.02%) | 4.48% |
| Taiwan | 1,033 | 208 (20.14%) | 77 (37.02%) | 47 (61.04%) | 4.55% |
| Germany | 1,019 | 193 (18.94%) | 85 (44.04%) | 47 (55.29%) | 4.61% |
| Italy | 878 | 164 (18.68%) | 66 (40.24%) | 30 (45.45%) | 3.42% |
| Singapore | 828 | 162 (19.57%) | 63 (38.89%) | 31 (49.21%) | 3.74% |
| Japan | 794 | 155 (19.52%) | 62 (40.00%) | 41 (66.13%) | 5.16% |
| South Korea | 746 | 158 (21.18%) | 72 (45.57%) | 33 (45.83%) | 4.42% |
| Netherlands | 689 | 129 (18.72%) | 58 (44.96%) | 34 (58.62%) | 4.93% |
| Turkey | 623 | 122 (19.58%) | 52 (42.62%) | 31 (59.62%) | 4.98% |
| Other (94 countries) | 11,927 | 2,406 (20.17%) | 961 (39.94%) | 544 (56.61%) | 4.56% |

**Takeaway:**
- Top 3 countries (US, India, Canada) represent `37,401 / 61,252` (**61.06%**) of product viewers and convert tightly between `4.52%` and `4.81%`.
- Some mid-sized markets show lower checkout completion (Italy `45.45%`, South Korea `45.83%`, Singapore `49.21%`), but sample sizes are small (`63–72` checkouts each) — directional only.
