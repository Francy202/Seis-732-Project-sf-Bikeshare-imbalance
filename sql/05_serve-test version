-- TEST VERSION of 05_serve.sql: reads fact_trip_test and writes station_imbalance_by_hour_test.
-- Used only by 07_change_test.sql. The real tables are not touched.

-- 05_serve.sql: Curated -> Serving
-- Serving table: station_imbalance_by_hour_test
-- User: the bikeshare operations analyst deciding which stations and hours need rebalancing.
-- One row = one station (station_key = station ID | station name) in one hour of the day (0-23, local time),
--   summed over all trips in the analysis window (source_period = 'from_2017': trips starting 2017-06-28 to 2018-04-30).
-- departures     = Curated rows whose start_station_key is the station and whose start_hour is the hour.
-- returns        = Curated rows whose end_station_key is the station and whose hour of end_ts is the hour.
-- net_departures = departures - returns (positive: more bikes left than arrived in that hour).
-- Station-hours with no departures and no returns have no row (their values are zero).
-- Operation: CREATE OR REPLACE rewrites the table each run (no append).

CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour_test` AS
WITH window_trips AS (
  SELECT *
  FROM `francy-seis-732.san_francisco_bikeshare.fact_trip_test`
  WHERE source_period = 'from_2017'
),
dep AS (
  SELECT start_station_key AS station_key,
         ANY_VALUE(start_station_id) AS station_id,
         ANY_VALUE(start_station_name) AS station_name,
         start_hour AS hour_of_day,
         COUNT(*) AS departures
  FROM window_trips
  GROUP BY start_station_key, start_hour
),
ret AS (
  SELECT end_station_key AS station_key,
         ANY_VALUE(end_station_id) AS station_id,
         ANY_VALUE(end_station_name) AS station_name,
         EXTRACT(HOUR FROM end_ts) AS hour_of_day,
         COUNT(*) AS returns
  FROM window_trips
  GROUP BY end_station_key, hour_of_day
)
SELECT
  COALESCE(d.station_key, r.station_key) AS station_key,
  COALESCE(d.station_id, r.station_id) AS station_id,
  COALESCE(d.station_name, r.station_name) AS station_name,
  COALESCE(d.hour_of_day, r.hour_of_day) AS hour_of_day,
  IFNULL(d.departures, 0) AS departures,
  IFNULL(r.returns, 0) AS returns,
  IFNULL(d.departures, 0) - IFNULL(r.returns, 0) AS net_departures
FROM dep d
FULL OUTER JOIN ret r
  ON d.station_key = r.station_key AND d.hour_of_day = r.hour_of_day;

-- Verify: total departures and total returns should both equal the window trip count (963,771); net total = 0.
SELECT COUNT(*) AS serving_rows,
       SUM(departures) AS total_departures,
       SUM(returns) AS total_returns,
       SUM(net_departures) AS total_net
FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour_test`;
