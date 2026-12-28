-- Phase 3 helper: Find 3 real user_pseudo_id examples for manual hand-checking:
--   1. full_converter: reached all 4 steps in order (small total event count so timeline is easy to read)
--   2. checkout_dropoff: reached view_item -> add_to_cart -> begin_checkout, did NOT purchase
--   3. out_of_order_or_skipped: had purchase or add_to_cart WITHOUT completing the ordered funnel

WITH funnel_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    event_timestamp
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
    AND user_pseudo_id IS NOT NULL
),

per_user_raw AS (
  SELECT
    user_pseudo_id,
    COUNT(*) AS total_funnel_events,
    COUNTIF(event_name = 'view_item') AS raw_view,
    COUNTIF(event_name = 'add_to_cart') AS raw_cart,
    COUNTIF(event_name = 'begin_checkout') AS raw_checkout,
    COUNTIF(event_name = 'purchase') AS raw_purchase
  FROM funnel_events
  GROUP BY user_pseudo_id
),

step1 AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS t1
  FROM funnel_events WHERE event_name = 'view_item' GROUP BY user_pseudo_id
),
step2 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t2
  FROM funnel_events e JOIN step1 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t1
  WHERE e.event_name = 'add_to_cart' GROUP BY e.user_pseudo_id
),
step3 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t3
  FROM funnel_events e JOIN step2 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t2
  WHERE e.event_name = 'begin_checkout' GROUP BY e.user_pseudo_id
),
step4 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t4
  FROM funnel_events e JOIN step3 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t3
  WHERE e.event_name = 'purchase' GROUP BY e.user_pseudo_id
),

classified AS (
  SELECT
    r.user_pseudo_id,
    r.total_funnel_events,
    r.raw_view,
    r.raw_cart,
    r.raw_checkout,
    r.raw_purchase,
    s1.t1 IS NOT NULL AS ord_view,
    s2.t2 IS NOT NULL AS ord_cart,
    s3.t3 IS NOT NULL AS ord_checkout,
    s4.t4 IS NOT NULL AS ord_purchase
  FROM per_user_raw r
  LEFT JOIN step1 s1 USING (user_pseudo_id)
  LEFT JOIN step2 s2 USING (user_pseudo_id)
  LEFT JOIN step3 s3 USING (user_pseudo_id)
  LEFT JOIN step4 s4 USING (user_pseudo_id)
)

(
  SELECT '1_full_converter' AS example_type, *
  FROM classified
  WHERE ord_purchase AND total_funnel_events BETWEEN 4 AND 8
  ORDER BY user_pseudo_id
  LIMIT 1
)
UNION ALL
(
  SELECT '2_checkout_dropoff' AS example_type, *
  FROM classified
  WHERE ord_checkout AND NOT ord_purchase AND total_funnel_events BETWEEN 3 AND 7
  ORDER BY user_pseudo_id
  LIMIT 1
)
UNION ALL
(
  SELECT '3_out_of_order_purchase' AS example_type, *
  FROM classified
  WHERE raw_view > 0 AND raw_cart > 0 AND raw_checkout > 0 AND raw_purchase > 0
    AND NOT ord_purchase
    AND total_funnel_events BETWEEN 4 AND 12
  ORDER BY user_pseudo_id
  LIMIT 1
);
