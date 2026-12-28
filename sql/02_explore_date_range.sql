-- Phase 2a: Date range, number of daily tables, total rows, and user identifier counts.

SELECT
  MIN(event_date) AS min_event_date,
  MAX(event_date) AS max_event_date,
  COUNT(DISTINCT event_date) AS distinct_days,
  COUNT(*) AS total_event_rows,
  COUNT(DISTINCT user_pseudo_id) AS distinct_user_pseudo_ids,
  COUNTIF(user_pseudo_id IS NULL OR user_pseudo_id = '') AS null_or_empty_pseudo_id,
  COUNTIF(user_id IS NOT NULL) AS non_null_user_id_rows,
  COUNT(DISTINCT user_id) AS distinct_non_null_user_ids
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`;
