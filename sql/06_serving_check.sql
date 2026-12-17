-- 06_serving_check.sql: checks on the Serving table. Run each query separately.
-- Serving = francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour
-- Raw     = francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips

-- CHECK A (the important number): the station-hour with the largest absolute net imbalance.
-- The expected counts are recomputed from RAW directly. This query does not use fact_trip, station_key,
-- or the Serving logic: it matches the station by ID and name and the hour by EXTRACT on the raw timestamps.
-- Expected: matches = TRUE (serving departures and returns equal the recounts).
WITH top_row AS (
  SELECT station_key, station_id, station_name, hour_of_day, departures, returns, net_departures
  FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`
  ORDER BY ABS(net_departures) DESC, station_key, hour_of_day
  LIMIT 1
),
exp_dep AS (
  SELECT COUNT(*) AS expected_departures
  FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips` r
  JOIN top_row t
    ON r.start_station_id = t.station_id
   AND r.start_station_name = t.station_name
   AND EXTRACT(HOUR FROM r.start_date) = t.hour_of_day
  WHERE r.start_date >= TIMESTAMP '2017-01-01'
),
exp_ret AS (
  SELECT COUNT(*) AS expected_returns
  FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips` r
  JOIN top_row t
    ON r.end_station_id = t.station_id
   AND r.end_station_name = t.station_name
   AND EXTRACT(HOUR FROM r.end_date) = t.hour_of_day
  WHERE r.start_date >= TIMESTAMP '2017-01-01'
)
SELECT t.station_key, t.hour_of_day,
       t.departures AS serving_departures, d.expected_departures,
       t.returns AS serving_returns, r.expected_returns,
       t.net_departures AS serving_net, d.expected_departures - r.expected_returns AS expected_net,
       t.departures = d.expected_departures AND t.returns = r.expected_returns AS matches
FROM top_row t
CROSS JOIN exp_dep d
CROSS JOIN exp_ret r;

-- CHECK B (supporting): totals across the whole Serving table against a recount from Raw.
-- Expected: serving_departures = serving_returns = expected_window_trips (963,771); serving_net_total = 0.
SELECT
  (SELECT SUM(departures) FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`) AS serving_departures,
  (SELECT SUM(returns) FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`) AS serving_returns,
  (SELECT SUM(net_departures) FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`) AS serving_net_total,
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips`
    WHERE start_date >= TIMESTAMP '2017-01-01') AS expected_window_trips;

-- FINGERPRINT (for the same-input rerun): an order-independent summary of every Serving row.
-- Run it once, rerun 02_ingest.sql, 03_curate.sql, and 05_serve.sql, then run it again. All four values should be equal.
-- (_loaded_at in Raw changes on each run, but Serving does not use it.)
SELECT COUNT(*) AS serving_rows,
       SUM(departures) AS total_departures,
       SUM(returns) AS total_returns,
       BIT_XOR(FARM_FINGERPRINT(CONCAT(station_key, '|', CAST(hour_of_day AS STRING), '|',
                                       CAST(departures AS STRING), '|', CAST(returns AS STRING)))) AS serving_fingerprint
FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`;
