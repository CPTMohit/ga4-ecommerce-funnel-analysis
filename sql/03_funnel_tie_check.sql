-- Phase 3 check: Compare >= (at or after) vs > (strictly after) for timestamp ties.
-- Helps verify whether microsecond timestamp ties change any funnel step count.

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

-- >= version
ge_s1 AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS t1
  FROM funnel_events WHERE event_name = 'view_item' GROUP BY user_pseudo_id
),
ge_s2 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t2
  FROM funnel_events e JOIN ge_s1 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t1
  WHERE e.event_name = 'add_to_cart' GROUP BY e.user_pseudo_id
),
ge_s3 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t3
  FROM funnel_events e JOIN ge_s2 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t2
  WHERE e.event_name = 'begin_checkout' GROUP BY e.user_pseudo_id
),
ge_s4 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t4
  FROM funnel_events e JOIN ge_s3 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp >= s.t3
  WHERE e.event_name = 'purchase' GROUP BY e.user_pseudo_id
),

-- > version (strictly greater timestamp)
gt_s1 AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS t1
  FROM funnel_events WHERE event_name = 'view_item' GROUP BY user_pseudo_id
),
gt_s2 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t2
  FROM funnel_events e JOIN gt_s1 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp > s.t1
  WHERE e.event_name = 'add_to_cart' GROUP BY e.user_pseudo_id
),
gt_s3 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t3
  FROM funnel_events e JOIN gt_s2 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp > s.t2
  WHERE e.event_name = 'begin_checkout' GROUP BY e.user_pseudo_id
),
gt_s4 AS (
  SELECT e.user_pseudo_id, MIN(e.event_timestamp) AS t4
  FROM funnel_events e JOIN gt_s3 s ON e.user_pseudo_id = s.user_pseudo_id AND e.event_timestamp > s.t3
  WHERE e.event_name = 'purchase' GROUP BY e.user_pseudo_id
)

SELECT
  'view_item' AS step_name,
  (SELECT COUNT(*) FROM ge_s1) AS users_ge,
  (SELECT COUNT(*) FROM gt_s1) AS users_gt,
  (SELECT COUNT(*) FROM ge_s1) - (SELECT COUNT(*) FROM gt_s1) AS tie_diff
UNION ALL
SELECT
  'add_to_cart',
  (SELECT COUNT(*) FROM ge_s2),
  (SELECT COUNT(*) FROM gt_s2),
  (SELECT COUNT(*) FROM ge_s2) - (SELECT COUNT(*) FROM gt_s2)
UNION ALL
SELECT
  'begin_checkout',
  (SELECT COUNT(*) FROM ge_s3),
  (SELECT COUNT(*) FROM gt_s3),
  (SELECT COUNT(*) FROM ge_s3) - (SELECT COUNT(*) FROM gt_s3)
UNION ALL
SELECT
  'purchase',
  (SELECT COUNT(*) FROM ge_s4),
  (SELECT COUNT(*) FROM gt_s4),
  (SELECT COUNT(*) FROM ge_s4) - (SELECT COUNT(*) FROM gt_s4);
