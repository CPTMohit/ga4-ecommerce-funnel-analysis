-- Phase 1 check: lightweight test query against the GA4 public ecommerce dataset.
-- Reads only one day (events_20210131) to keep bytes scanned very small.

SELECT
  '2021-01-31' AS table_date,
  COUNT(*) AS event_rows,
  COUNT(DISTINCT user_pseudo_id) AS distinct_users
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_20210131`;
