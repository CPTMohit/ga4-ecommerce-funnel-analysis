-- Phase 4: Strict time-ordered funnel segmented by:
--   1. device (device.category at user's first view_item)
--   2. country (geo.country at user's first view_item)
--   3. entry_month (YYYY-MM of user's first view_item)
--   4. first_user_traffic_source (traffic_source.source / medium — GA4 first-user acquisition source)
--
-- Anchoring every user to their earliest view_item ensures every user_pseudo_id
-- belongs to EXACTLY ONE bucket per dimension, so each segment totals back to Phase 3:
--   view_item = 61,252 | add_to_cart = 12,538 | begin_checkout = 5,034 | purchase = 2,856

WITH funnel_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    event_timestamp,
    event_date,
    COALESCE(NULLIF(device.category, ''), '(unknown)') AS device_category,
    COALESCE(NULLIF(geo.country, ''), '(unknown)') AS country,
    FORMAT_DATE('%Y-%m', PARSE_DATE('%Y%m%d', event_date)) AS entry_month,
    CONCAT(
      COALESCE(NULLIF(traffic_source.source, ''), '(not set)'),
      ' / ',
      COALESCE(NULLIF(traffic_source.medium, ''), '(not set)')
    ) AS first_user_traffic_source
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
    AND user_pseudo_id IS NOT NULL
),

step1 AS (
  SELECT
    user_pseudo_id,
    event_timestamp AS t1_view,
    device_category,
    country,
    entry_month,
    first_user_traffic_source
  FROM funnel_events
  WHERE event_name = 'view_item'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY user_pseudo_id
    ORDER BY event_timestamp, device_category, country, entry_month, first_user_traffic_source
  ) = 1
),

step2 AS (
  SELECT
    e.user_pseudo_id,
    MIN(e.event_timestamp) AS t2_cart
  FROM funnel_events e
  INNER JOIN step1 s1
    ON e.user_pseudo_id = s1.user_pseudo_id
   AND e.event_timestamp >= s1.t1_view
  WHERE e.event_name = 'add_to_cart'
  GROUP BY e.user_pseudo_id
),

step3 AS (
  SELECT
    e.user_pseudo_id,
    MIN(e.event_timestamp) AS t3_checkout
  FROM funnel_events e
  INNER JOIN step2 s2
    ON e.user_pseudo_id = s2.user_pseudo_id
   AND e.event_timestamp >= s2.t2_cart
  WHERE e.event_name = 'begin_checkout'
  GROUP BY e.user_pseudo_id
),

step4 AS (
  SELECT
    e.user_pseudo_id,
    MIN(e.event_timestamp) AS t4_purchase
  FROM funnel_events e
  INNER JOIN step3 s3
    ON e.user_pseudo_id = s3.user_pseudo_id
   AND e.event_timestamp >= s3.t3_checkout
  WHERE e.event_name = 'purchase'
  GROUP BY e.user_pseudo_id
),

user_funnel AS (
  SELECT
    s1.user_pseudo_id,
    s1.device_category,
    s1.country,
    s1.entry_month,
    s1.first_user_traffic_source,
    1 AS reached_view,
    IF(s2.t2_cart IS NOT NULL, 1, 0) AS reached_cart,
    IF(s3.t3_checkout IS NOT NULL, 1, 0) AS reached_checkout,
    IF(s4.t4_purchase IS NOT NULL, 1, 0) AS reached_purchase
  FROM step1 s1
  LEFT JOIN step2 s2 USING (user_pseudo_id)
  LEFT JOIN step3 s3 USING (user_pseudo_id)
  LEFT JOIN step4 s4 USING (user_pseudo_id)
),

unpivoted AS (
  SELECT 'device' AS segment_type, device_category AS segment_value,
         reached_view, reached_cart, reached_checkout, reached_purchase
  FROM user_funnel
  UNION ALL
  SELECT 'country', country,
         reached_view, reached_cart, reached_checkout, reached_purchase
  FROM user_funnel
  UNION ALL
  SELECT 'entry_month', entry_month,
         reached_view, reached_cart, reached_checkout, reached_purchase
  FROM user_funnel
  UNION ALL
  SELECT 'first_user_traffic_source', first_user_traffic_source,
         reached_view, reached_cart, reached_checkout, reached_purchase
  FROM user_funnel
)

SELECT
  segment_type,
  segment_value,
  SUM(reached_view) AS view_item_users,
  SUM(reached_cart) AS add_to_cart_users,
  SUM(reached_checkout) AS begin_checkout_users,
  SUM(reached_purchase) AS purchase_users,
  ROUND(100.0 * SAFE_DIVIDE(SUM(reached_cart), SUM(reached_view)), 2) AS view_to_cart_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(reached_checkout), SUM(reached_cart)), 2) AS cart_to_checkout_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(reached_purchase), SUM(reached_checkout)), 2) AS checkout_to_purchase_pct,
  ROUND(100.0 * SAFE_DIVIDE(SUM(reached_purchase), SUM(reached_view)), 2) AS view_to_purchase_pct
FROM unpivoted
GROUP BY segment_type, segment_value
ORDER BY segment_type, view_item_users DESC;
