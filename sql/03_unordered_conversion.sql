-- Phase 3 supplement: Unordered view-to-purchase conversion vs. strict ordered funnel.
-- Counts all distinct purchasers and computes view-to-purchase conversion using
-- ONLY users who had view_item in both the numerator and denominator (ignoring step order).
-- Also compares directly against the strict ordered funnel (same greedy >= rule as 03_funnel.sql).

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

per_user_flags AS (
  SELECT
    user_pseudo_id,
    COUNTIF(event_name = 'view_item') > 0 AS has_view,
    COUNTIF(event_name = 'purchase') > 0 AS has_purchase
  FROM funnel_events
  GROUP BY user_pseudo_id
),

step1 AS (
  SELECT user_pseudo_id, MIN(event_timestamp) AS t1_view
  FROM funnel_events
  WHERE event_name = 'view_item'
  GROUP BY user_pseudo_id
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
),

summary AS (
  SELECT
    COUNTIF(f.has_view) AS view_item_users,
    COUNTIF(f.has_purchase) AS total_purchase_users,
    COUNTIF(f.has_view AND f.has_purchase) AS viewed_and_purchased_users,
    COUNTIF(NOT f.has_view AND f.has_purchase) AS purchased_without_view_users,
    COUNTIF(s4.t4_purchase IS NOT NULL) AS strict_ordered_purchase_users
  FROM per_user_flags f
  LEFT JOIN step4 s4 USING (user_pseudo_id)
)

SELECT
  view_item_users,
  total_purchase_users,
  viewed_and_purchased_users,
  purchased_without_view_users,
  strict_ordered_purchase_users,
  viewed_and_purchased_users - strict_ordered_purchase_users AS viewed_and_purchased_not_strict_users,
  total_purchase_users - strict_ordered_purchase_users AS total_minus_strict_users,
  ROUND(100.0 * SAFE_DIVIDE(viewed_and_purchased_users, view_item_users), 2) AS unordered_view_to_purchase_pct,
  ROUND(100.0 * SAFE_DIVIDE(strict_ordered_purchase_users, view_item_users), 2) AS strict_view_to_purchase_pct
FROM summary;
