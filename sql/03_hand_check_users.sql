-- Phase 3 hand-check: Exact chronological funnel events for 3 real users
-- chosen by sql/03_find_hand_check_candidates.sql.

SELECT
  CASE user_pseudo_id
    WHEN '1111007.3250339243' THEN '1_full_converter'
    WHEN '1015216.5764188090' THEN '2_checkout_dropoff'
    WHEN '1549372.9570751941' THEN '3_out_of_order_purchase'
  END AS example_type,
  user_pseudo_id,
  event_date,
  TIMESTAMP_MICROS(event_timestamp) AS event_ts_utc,
  event_timestamp,
  event_bundle_sequence_id,
  event_name
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND user_pseudo_id IN (
    '1111007.3250339243',
    '1015216.5764188090',
    '1549372.9570751941'
  )
  AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
ORDER BY example_type, event_timestamp, event_bundle_sequence_id, event_name;
