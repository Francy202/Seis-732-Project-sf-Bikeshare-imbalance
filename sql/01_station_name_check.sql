-- P1 history check: station IDs with more than one name in bikeshare_trips
-- NOTE: the H1 "same location" result is misleading. All 2013-2016 trips have NULL coordinates (see H3 in 01_station_id_reuse_check.sql),
-- so H1 only compared 2017+ rows. H2 (names by date) is the reliable evidence here.
-- First result: 62 of 311 start_station_id values have more than one start_station_name.
-- Check validator bytes first. Station names and coordinates are not sensitive.

-- H1. Are the extra names renames (same place) or different places?
-- Coordinates are rounded to 3 decimals (about 100 m) to ignore GPS jitter.
WITH per_id AS (
  SELECT start_station_id,
         COUNT(DISTINCT start_station_name) AS names,
         COUNT(DISTINCT CONCAT(CAST(ROUND(start_station_latitude, 3) AS STRING), ',',
                               CAST(ROUND(start_station_longitude, 3) AS STRING))) AS locations
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY start_station_id
)
SELECT COUNT(*) AS station_ids,
       COUNTIF(names > 1) AS ids_multi_name,
       COUNTIF(names > 1 AND locations = 1) AS multi_name_same_location,
       COUNTIF(names > 1 AND locations > 1) AS multi_name_multi_location,
       COUNTIF(names = 1 AND locations > 1) AS one_name_multi_location
FROM per_id;

-- H2. When did each name appear? (rows for the affected IDs only, first 40)
SELECT start_station_id, start_station_name,
       COUNT(*) AS trips,
       MIN(start_date) AS first_trip,
       MAX(start_date) AS last_trip
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
WHERE start_station_id IN (
  SELECT start_station_id
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY start_station_id
  HAVING COUNT(DISTINCT start_station_name) > 1
)
GROUP BY start_station_id, start_station_name
ORDER BY start_station_id, first_trip
LIMIT 40;
