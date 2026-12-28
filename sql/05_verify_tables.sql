-- Phase 5 check: Reconcile all 3 summary tables against each other.

SELECT
  'funnel_overall' AS table_name,
  MAX(IF(step_name = 'view_item', users, NULL)) AS view_item_users,
  MAX(IF(step_name = 'add_to_cart', users, NULL)) AS add_to_cart_users,
  MAX(IF(step_name = 'begin_checkout', users, NULL)) AS begin_checkout_users,
  MAX(IF(step_name = 'purchase', users, NULL)) AS purchase_users,
  COUNT(*) AS row_count
FROM `{PROJECT_ID}.{DATASET}.funnel_overall`
UNION ALL
SELECT
  'funnel_daily_segments',
  SUM(view_item_users),
  SUM(add_to_cart_users),
  SUM(begin_checkout_users),
  SUM(purchase_users),
  COUNT(*)
FROM `{PROJECT_ID}.{DATASET}.funnel_daily_segments`
UNION ALL
SELECT
  'funnel_daily_trend',
  SUM(view_item_users),
  SUM(add_to_cart_users),
  SUM(begin_checkout_users),
  SUM(purchase_users),
  COUNT(*)
FROM `{PROJECT_ID}.{DATASET}.funnel_daily_trend`;
