-- Phase 2c: Nested fields check (event_params, device, geo, traffic_source, items).
-- Scoped to a 14-day sample (2021-01-18 to 2021-01-31) because scanning nested
-- event_params + items across all days exceeded the 1 GB dry-run cap (~1.98 GB).

SELECT
  event_name,
  COUNT(*) AS event_count,
  COUNTIF(
    EXISTS (
      SELECT 1 FROM UNNEST(event_params) ep
      WHERE ep.key = 'ga_session_id' AND ep.value.int_value IS NOT NULL
    )
  ) AS has_ga_session_id,
  COUNTIF(ARRAY_LENGTH(items) > 0) AS has_items,
  COUNTIF(device.category IS NOT NULL AND device.category != '') AS has_device_category,
  COUNTIF(geo.country IS NOT NULL AND geo.country != '') AS has_geo_country,
  COUNTIF(traffic_source.source IS NOT NULL AND traffic_source.source != '') AS has_first_user_source,
  COUNTIF(traffic_source.medium IS NOT NULL AND traffic_source.medium != '') AS has_first_user_medium
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20210118' AND '20210131'
  AND event_name IN ('view_item', 'add_to_cart', 'begin_checkout', 'purchase')
GROUP BY event_name
ORDER BY event_count DESC;
