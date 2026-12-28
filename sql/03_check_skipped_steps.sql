-- Phase 3 diagnostic: Why did begin_checkout drop from 9,715 raw users to 5,034 ordered users?
-- Classifies all users who had at least one begin_checkout event.

WITH funnel_events AS (
  SELECT user_pseudo_id, event_name, event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
    AND user_pseudo_id IS NOT NULL
),
flags AS (
  SELECT
    user_pseudo_id,
    MIN(IF(event_name = 'view_item', event_timestamp, NULL)) AS min_view,
    MIN(IF(event_name = 'add_to_cart', event_timestamp, NULL)) AS min_cart,
    MAX(IF(event_name = 'begin_checkout', event_timestamp, NULL)) AS max_checkout
  FROM funnel_events
  GROUP BY user_pseudo_id
  HAVING COUNTIF(event_name = 'begin_checkout') > 0
)
SELECT
  CASE
    WHEN min_view IS NULL THEN 'no_view_item_at_all'
    WHEN min_cart IS NULL THEN 'has_view_no_add_to_cart'
    WHEN min_cart < min_view AND max_checkout >= min_cart THEN 'cart_before_view'
    WHEN max_checkout < min_cart THEN 'checkout_before_cart'
    ELSE 'has_view_cart_and_checkout'
  END AS checkout_user_group,
  COUNT(*) AS users
FROM flags
GROUP BY checkout_user_group
ORDER BY users DESC;
