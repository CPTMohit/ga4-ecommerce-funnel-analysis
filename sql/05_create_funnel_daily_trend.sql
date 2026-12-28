-- Phase 5c: Build daily trend table `{PROJECT_ID}.{DATASET}.funnel_daily_trend`
-- Built from funnel_daily_segments (tiny scan, fast, and guaranteed consistent).
-- Powers the Looker Studio trend chart and lets us inspect the Nov->Dec jump day by day.

CREATE OR REPLACE TABLE `{PROJECT_ID}.{DATASET}.funnel_daily_trend` AS
SELECT
  entry_date,
  entry_month,
  SUM(view_item_users) AS view_item_users,
  SUM(add_to_cart_users) AS add_to_cart_users,
  SUM(begin_checkout_users) AS begin_checkout_users,
  SUM(purchase_users) AS purchase_users,
  ROUND(100.0 * SAFE_DIVIDE(SUM(add_to_cart_users), SUM(view_item_users)), 2) AS view_to_cart_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(begin_checkout_users), SUM(add_to_cart_users)), 2) AS cart_to_checkout_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(purchase_users), SUM(begin_checkout_users)), 2) AS checkout_to_purchase_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(purchase_users), SUM(view_item_users)), 2) AS view_to_purchase_pct
FROM `{PROJECT_ID}.{DATASET}.funnel_daily_segments`
GROUP BY entry_date, entry_month
ORDER BY entry_date;
