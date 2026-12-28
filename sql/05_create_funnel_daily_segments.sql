-- Phase 5b: Build dashboard table `{PROJECT_ID}.{DATASET}.funnel_daily_segments`
-- Grain: one row per (entry_date, device_category, country, first_user_traffic_source).
-- Anchors each user_pseudo_id to their earliest view_item so sums remain exact across
-- any combination of Looker Studio filters (no double-counting).
-- Rebuildable from code (no DML).

CREATE OR REPLACE TABLE `{PROJECT_ID}.{DATASET}.funnel_daily_segments` AS
WITH funnel_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    event_timestamp,
    PARSE_DATE('%Y%m%d', event_date) AS entry_date,
    FORMAT_DATE('%Y-%m', PARSE_DATE('%Y%m%d', event_date)) AS entry_month,
    COALESCE(NULLIF(device.category, ''), '(unknown)') AS device_category,
    COALESCE(NULLIF(geo.country, ''), '(unknown)') AS country,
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
    entry_date,
    entry_month,
    device_category,
    country,
    first_user_traffic_source
  FROM funnel_events
  WHERE event_name = 'view_item'
  QUALIFY ROW_NUMBER() OVER (
    PARTITION BY user_pseudo_id
    ORDER BY event_timestamp, device_category, country, entry_date, first_user_traffic_source
  ) = 1
),
step2 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t2_cart
  FROM funnel_events e
  INNER JOIN step1 s1
    ON e.user_pseudo_id = s1.user_pseudo_id
   AND e.event_timestamp >= s1.t1_view
  WHERE e.event_name = 'add_to_cart'
  GROUP BY e.user_pseudo_id
),
step3 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t3_checkout
  FROM funnel_events e
  INNER JOIN step2 s2
    ON e.user_pseudo_id = s2.user_pseudo_id
   AND e.event_timestamp >= s2.t2_cart
  WHERE e.event_name = 'begin_checkout'
  GROUP BY e.user_pseudo_id
),
step4 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t4_purchase
  FROM funnel_events e
  INNER JOIN step3 s3
    ON e.user_pseudo_id = s3.user_pseudo_id
   AND e.event_timestamp >= s3.t3_checkout
  WHERE e.event_name = 'purchase'
  GROUP BY e.user_pseudo_id
)
SELECT
  s1.entry_date,
  s1.entry_month,
  s1.device_category,
  s1.country,
  s1.first_user_traffic_source,
  COUNT(*) AS view_item_users,
  COUNTIF(s2.t2_cart IS NOT NULL) AS add_to_cart_users,
  COUNTIF(s3.t3_checkout IS NOT NULL) AS begin_checkout_users,
  COUNTIF(s4.t4_purchase IS NOT NULL) AS purchase_users
FROM step1 s1
LEFT JOIN step2 s2 USING (user_pseudo_id)
LEFT JOIN step3 s3 USING (user_pseudo_id)
LEFT JOIN step4 s4 USING (user_pseudo_id)
GROUP BY
  s1.entry_date,
  s1.entry_month,
  s1.device_category,
  s1.country,
  s1.first_user_traffic_source;
