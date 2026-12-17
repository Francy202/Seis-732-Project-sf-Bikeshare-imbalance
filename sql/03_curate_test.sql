-- TEST VERSION of 03_curate.sql: reads raw_bikeshare_trips_test and writes fact_trip_test.
-- Used only by 07_change_test.sql. The real tables are not touched.

-- 03_curate.sql: Raw -> Curated
-- Grain: ONE ROW = ONE COMPLETED BIKE TRIP. Key: trip_id.
-- Every Raw row is kept (no filtering, no deduplication), so Curated rows = Raw rows.
--   Why no dedupe: P0 found 0 null and 0 repeated trip_id values.
--   Why flag instead of delete: 296 trips last over a day, but a long trip is still a trip.
-- Rules and the evidence behind them:
--   rider_type: 2013-2016 rows store the value in c_subscription_type with subscriber_type = 'nan';
--     2017-2018 rows store it in subscriber_type. Only Customer and Subscriber are accepted.
--   time: start_date is typed TIMESTAMP/UTC, but the hourly shape (peaks at hours 8 and 17) shows the
--     values are San Francisco local time, so hour, weekday, and date are extracted with NO conversion.
--   station_key: station IDs are reused (62 of 311 IDs have more than one name in the trips), so the
--     key combines the ID and the name instead of using the ID alone. Station dimension is not built yet.
--   source_period: rider type moves between fields at 2017, so trips are labeled before_2017 / from_2017.

CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.fact_trip_test` AS
SELECT
  trip_id,
  start_date AS start_ts,
  end_date AS end_ts,
  DATE(start_date) AS trip_date,
  EXTRACT(HOUR FROM start_date) AS start_hour,
  EXTRACT(DAYOFWEEK FROM start_date) AS start_day_of_week,   -- 1 = Sunday
  DATE_TRUNC(DATE(start_date), MONTH) AS start_month,
  IF(start_date < TIMESTAMP '2017-01-01', 'before_2017', 'from_2017') AS source_period,
  duration_sec,
  duration_sec > 86400 AS is_over_one_day,
  CASE
    WHEN subscriber_type IN ('Customer', 'Subscriber') THEN subscriber_type
    WHEN c_subscription_type IN ('Customer', 'Subscriber') THEN c_subscription_type
    ELSE 'Unknown'
  END AS rider_type,
  start_station_id,
  start_station_name,
  CONCAT(CAST(start_station_id AS STRING), '|', COALESCE(start_station_name, '(unknown)')) AS start_station_key,
  end_station_id,
  end_station_name,
  CONCAT(CAST(end_station_id AS STRING), '|', COALESCE(end_station_name, '(unknown)')) AS end_station_key,
  bike_number
FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test`;

-- Verify: Curated count should equal the Raw count.
SELECT
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test`) AS raw_rows,
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.fact_trip_test`) AS curated_rows;
