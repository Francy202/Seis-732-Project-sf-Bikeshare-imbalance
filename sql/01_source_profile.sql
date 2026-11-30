-- 01_source_profile.sql: P1 source evidence. Run each query separately.
-- More evidence (H1-H7) is in sql/01_station_id_reuse_check.sql. P0 profiling is in sql/00_feasibility.sql.

-- Query 1. Grain test: one row per trip_id?
-- Expected: source_rows = 1,947,417; rows_with_null_id = 0; repeated_id_groups = 0.
WITH grain_groups AS (
  SELECT trip_id, COUNT(*) AS rows_per_id
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY trip_id
)
SELECT
  COALESCE(SUM(rows_per_id), 0) AS source_rows,
  COALESCE(SUM(IF(trip_id IS NULL, rows_per_id, 0)), 0) AS rows_with_null_id,
  COUNTIF(trip_id IS NOT NULL AND rows_per_id > 1) AS repeated_id_groups
FROM grain_groups;

-- Query 2. Monthly trips: is there a gap? (observed: none from 2016-09 to 2017-05)
SELECT DATE_TRUNC(DATE(start_date), MONTH) AS month, COUNT(*) AS trips
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
GROUP BY month
ORDER BY month;

-- Query 3. Station IDs with more than one name, and IDs present before and after 2017.
-- Observed: 311 IDs, 62 with more than one name, 61 in both periods (all 61 with more than one name).
SELECT COUNT(*) AS station_ids,
       COUNTIF(names > 1) AS ids_with_multiple_names,
       COUNTIF(in_old AND in_new) AS ids_in_both_periods
FROM (
  SELECT start_station_id,
         COUNT(DISTINCT start_station_name) AS names,
         LOGICAL_OR(start_date < TIMESTAMP '2017-01-01') AS in_old,
         LOGICAL_OR(start_date >= TIMESTAMP '2017-01-01') AS in_new
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY start_station_id
);

-- Query 4 (PLANNED CHECK, not yet run). Within 2017+ trips, does one station key map to one place?
-- Coordinates are rounded to 3 decimals (about 100 m). Expected: keys_with_more_than_one_location = 0.
SELECT COUNT(*) AS station_keys,
       COUNTIF(locations > 1) AS keys_with_more_than_one_location
FROM (
  SELECT CONCAT(CAST(start_station_id AS STRING), '|', start_station_name) AS station_key,
         COUNT(DISTINCT CONCAT(CAST(ROUND(start_station_latitude, 3) AS STRING), ',',
                               CAST(ROUND(start_station_longitude, 3) AS STRING))) AS locations
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  WHERE start_date >= TIMESTAMP '2017-01-01'
  GROUP BY station_key
);
