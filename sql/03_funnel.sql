-- Phase 3: Strict time-ordered marketing funnel across the full date range (2020-11-01 to 2021-01-31).
-- Counts each user_pseudo_id at most once per step.
-- Uses greedy earliest-timestamp matching:
--   step 1: earliest view_item
--   step 2: earliest add_to_cart >= step 1 timestamp
--   step 3: earliest begin_checkout >= step 2 timestamp
--   step 4: earliest purchase >= step 3 timestamp
-- Why greedy works: if ANY valid ordered sequence exists for a user, picking the
-- earliest timestamp at each step is guaranteed to find a valid sequence.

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

step1 AS (
  SELECT
    user_pseudo_id,
    MIN(event_timestamp) AS t1_view
  FROM funnel_events
  WHERE event_name = 'view_item'
  GROUP BY user_pseudo_id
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

counts AS (
  SELECT 1 AS step_order, 'view_item' AS step_name, COUNT(*) AS users FROM step1
  UNION ALL
  SELECT 2, 'add_to_cart', COUNT(*) FROM step2
  UNION ALL
  SELECT 3, 'begin_checkout', COUNT(*) FROM step3
  UNION ALL
  SELECT 4, 'purchase', COUNT(*) FROM step4
),

with_prev AS (
  SELECT
    step_order,
    step_name,
    users,
    FIRST_VALUE(users) OVER (ORDER BY step_order) AS step1_users,
    LAG(users) OVER (ORDER BY step_order) AS prev_step_users
  FROM counts
)

SELECT
  step_order,
  step_name,
  users,
  ROUND(100.0 * users / step1_users, 2) AS pct_of_step1,
  ROUND(100.0 * users / COALESCE(prev_step_users, users), 2) AS pct_of_prev_step,
  COALESCE(prev_step_users, users) - users AS drop_off_users,
  ROUND(
    100.0 * (COALESCE(prev_step_users, users) - users) / COALESCE(prev_step_users, users),
    2
  ) AS drop_off_pct
FROM with_prev
ORDER BY step_order;
