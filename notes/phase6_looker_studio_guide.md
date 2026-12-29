# Phase 6: Looker Studio Dashboard Guide

Data source: `ga4-funnel-sandbox-519118.ga4_funnel.funnel_daily_segments`  
Why this table: Every user is anchored to one `(entry_date, device_category, country, first_user_traffic_source)` row, so **every filter dynamically updates the KPIs, funnel, and trend with zero double-counting**.

---

## Step 1: Create a Free Report & Connect BigQuery
1. Open https://lookerstudio.google.com and sign in with the same Google account that owns `ga4-funnel-sandbox-519118`. *(Free — no billing required.)*
2. Click **Create** → **Report**.
3. In the **Add data to report** panel, search for and click **BigQuery**.
4. Click **Authorize** if prompted.
5. Select **MY PROJECTS** → `ga4-funnel-sandbox-519118` → Dataset: `ga4_funnel` → Table: `funnel_daily_segments`.
6. Click **Add** (bottom right) → **Add to Report**.
7. Delete the default table Looker Studio drops on the canvas (select it → press `Delete`).

---

## Step 2: Add 4 Calculated Fields (Exact Weighted Rates)
Go to **Resource** → **Manage added data sources** → click **Edit** next to `funnel_daily_segments` → click **Add a field** → **Add calculated field** for each:

| Field Name | Formula | Display Type |
|---|---|---|
| `View to Cart %` | `SUM(add_to_cart_users) / SUM(view_item_users)` | Number → **Percent** (2 decimals) |
| `Cart to Checkout %` | `SUM(begin_checkout_users) / SUM(add_to_cart_users)` | Number → **Percent** (2 decimals) |
| `Checkout to Purchase %` | `SUM(purchase_users) / SUM(begin_checkout_users)` | Number → **Percent** (2 decimals) |
| `Overall Conversion %` | `SUM(purchase_users) / SUM(view_item_users)` | Number → **Percent** (2 decimals) |

Click **Save** after each field, then **Done** → **Close**.

> **Interview tip:** Always compute rates as `SUM(numerator) / SUM(denominator)` — never `AVG()` of daily percentages.

---

## Step 3: Add Title & 4 Interactive Filters (Top Row)
1. **Title:** Click **Insert → Text**, type: `GA4 Ecommerce Marketing Funnel (Nov 2020 – Jan 2021)`.
2. **Date filter:** Click **Add a control → Date range control**, place top-right.
   - Set **Default date range** to **Fixed**: `Nov 1, 2020` to `Jan 31, 2021`.
3. **Device filter:** Click **Add a control → Drop-down list**, set Control field = `device_category`.
4. **Country filter:** Click **Add a control → Drop-down list**, set Control field = `country`.
5. **First-User Traffic Source filter:** Click **Add a control → Drop-down list**, set Control field = `first_user_traffic_source`.
   - Under **Style** (or add a small label above it), label it clearly: **`First-User Traffic Source`**.

---

## Step 4: Add KPI Scorecards (Row 2)
Click **Add a chart → Scorecard** four times across Row 2:
1. `view_item_users` (display name: `View Item Users`) — unfiltered check: **61,252**
2. `add_to_cart_users` (display name: `Add to Cart Users`) — unfiltered check: **12,538**
3. `begin_checkout_users` (display name: `Begin Checkout Users`) — unfiltered check: **5,034**
4. `purchase_users` (display name: `Purchase Users`) — unfiltered check: **2,856**
5. *(Optional 5th scorecard)* `Overall Conversion %` — unfiltered check: **4.66%**

---

## Step 5: Add the Filterable Funnel Chart (Row 3, Left)
Looker Studio does not include a native 4-column funnel chart, so use a **Column chart** (or **Bar chart**) with no dimension:
1. Click **Add a chart → Column chart**.
2. In the **Setup** tab:
   - Remove any field from **Dimension** (click the `×` so it is empty — Looker Studio will display each metric as its own bar!).
   - Under **Metric**, add these 4 metrics in exact order:
     1. `view_item_users`
     2. `add_to_cart_users`
     3. `begin_checkout_users`
     4. `purchase_users`
3. In the **Style** tab:
   - Check **Show data labels**.
   - Check **Compact numbers** = **OFF** (so exact counts show).
   - Set **Chart title** to `Ordered User Funnel (Counted Once per Step)`.

*(Tip: Beside or below it, add 3 small **Scorecard** charts for `View to Cart %` (**20.47%**), `Cart to Checkout %` (**40.15%**), and `Checkout to Purchase %` (**56.73%**).)*

---

## Step 6: Add the Daily Trend Chart (Row 4)
1. Click **Add a chart → Time series chart**.
2. In the **Setup** tab:
   - **Dimension**: `entry_date` (type: Date).
   - **Metric 1**: `View to Cart %`.
   - **Metric 2**: `Overall Conversion %`.
3. In the **Style** tab:
   - Set **Title** to `Daily Funnel Conversion Trend`.
   - Turn on **Show points** so individual days stand out.
4. Click **Insert → Text** and place a small note near Nov 25:
   `Tracking note: Before 2020-11-25, 85.79% of checkout users had no add_to_cart event recorded.`

---

## Step 7: Screenshot Check (Unfiltered Verification)
Before taking your screenshot, verify all filters are cleared and date range is `Nov 1, 2020 – Jan 31, 2021`:
- `View Item Users` = **61,252**
- `Add to Cart Users` = **12,538** (**20.47%**)
- `Begin Checkout Users` = **5,034** (**40.15%**)
- `Purchase Users` = **2,856** (**56.73%** / **4.66%** overall)

Share a screenshot of your dashboard in chat to pass Phase 6!
