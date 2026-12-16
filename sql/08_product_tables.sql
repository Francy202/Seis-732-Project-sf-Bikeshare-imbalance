-- 1. Station totals over all hours (ranking page). Built from the Serving table.
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.product_station_totals` AS
SELECT
  station_key,
  ANY_VALUE(station_id) AS station_id,
  ANY_VALUE(station_name) AS station_name,
  SUM(departures) AS departures,
  SUM(returns) AS returns,
  SUM(net_departures) AS net_departures,
  ABS(SUM(net_departures)) AS abs_net_departures,
  CURRENT_TIMESTAMP() AS built_at
FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`
GROUP BY station_key;

-- 2. Trips by hour of day and rider type (demand and Customer vs Subscriber pages). Built from Curated.
-- avg_duration_min leaves out the 296 trips over one day (is_over_one_day), which are flagged in Curated.
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.product_trips_by_hour_rider` AS
SELECT
  rider_type,
  start_hour AS hour_of_day,
  COUNT(*) AS trips,
  ROUND(AVG(IF(is_over_one_day, NULL, duration_sec)) / 60, 1) AS avg_duration_min,
  CURRENT_TIMESTAMP() AS built_at
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`
WHERE source_period = 'from_2017'
GROUP BY rider_type, start_hour;

-- 3. Trips by month and weekday (demand over time). Built from Curated.
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.product_trips_by_month_weekday` AS
SELECT
  start_month,
  EXTRACT(DAYOFWEEK FROM trip_date) AS day_of_week_number,   -- 1 = Sunday
  FORMAT_DATE('%a', trip_date) AS weekday,
  COUNT(*) AS trips,
  CURRENT_TIMESTAMP() AS built_at
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`
WHERE source_period = 'from_2017'
GROUP BY start_month, day_of_week_number, weekday;
