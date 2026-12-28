-- Phase 5 diagnostic: Check whether "begin_checkout without add_to_cart" users
-- were concentrated before 2020-11-25 (possible add_to_cart tracking change).

WITH funnel_events AS (
  SELECT
    user_pseudo_id,
    event_name,
    event_timestamp,
    PARSE_DATE('%Y%m%d', event_date) AS event_dt
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
    AND user_pseudo_id IS NOT NULL
),
user_summary AS (
  SELECT
    user_pseudo_id,
    MIN(IF(event_name = 'begin_checkout', event_dt, NULL)) AS first_checkout_date,
    COUNTIF(event_name = 'begin_checkout') AS chk_cnt,
    COUNTIF(event_name = 'add_to_cart') AS cart_cnt,
    COUNTIF(event_name = 'purchase') AS pur_cnt
  FROM funnel_events
  GROUP BY user_pseudo_id
  HAVING chk_cnt > 0
)
SELECT
  CASE
    WHEN first_checkout_date <= DATE '2020-11-24' THEN '2020-11-01 to 2020-11-24'
    WHEN first_checkout_date <= DATE '2020-12-20' THEN '2020-11-25 to 2020-12-20'
    ELSE '2020-12-21 to 2021-01-31'
  END AS period,
  COUNT(*) AS users_with_checkout,
  COUNTIF(cart_cnt = 0) AS checkout_users_no_cart,
  ROUND(100.0 * COUNTIF(cart_cnt = 0) / COUNT(*), 2) AS pct_missing_cart,
  COUNTIF(pur_cnt > 0) AS checkout_users_who_purchased
FROM user_summary
GROUP BY period
ORDER BY period;
