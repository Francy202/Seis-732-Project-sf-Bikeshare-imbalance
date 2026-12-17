-- 07_change_test.sql: change one number in a TEST COPY of the input and trace it to Serving.
-- Run each numbered step separately, in order. The real tables are never changed.
-- Test objects: raw_bikeshare_trips_test -> fact_trip_test (03_curate_test.sql) -> station_imbalance_by_hour_test (05_serve_test.sql)
-- Number changed: the start time of one trip, moved one hour earlier. Serving groups departures by that hour,
-- so one departure should move from hour H to hour H-1 at one station and nothing else should change.
-- Dataset prefix used below: `francy-seis-732.san_francisco_bikeshare`

-- STEP 0. Make the test copy of the input (Raw), then run 03_curate_test.sql and then 05_serve_test.sql
-- to build the baseline test chain from the unchanged copy.
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test` AS
SELECT * FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips`;

-- STEP 1. Choose the trip: the busiest-imbalance station-hour in the REAL Serving table that has departures,
-- and the lowest trip_id among its trips from Sept 2017 to March 2018. Record the trip_id.
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.change_test_target` AS
WITH top_row AS (
  SELECT station_key, hour_of_day
  FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`
  WHERE departures > 0 AND hour_of_day BETWEEN 1 AND 23
  ORDER BY ABS(net_departures) DESC, station_key, hour_of_day
  LIMIT 1
)
SELECT f.trip_id, f.start_station_key, f.start_hour, f.start_ts
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip` f
JOIN top_row t
  ON f.start_station_key = t.station_key AND f.start_hour = t.hour_of_day
WHERE f.source_period = 'from_2017'
  AND f.trip_date BETWEEN DATE '2017-09-01' AND DATE '2018-03-31'
ORDER BY f.trip_id
LIMIT 1;

SELECT * FROM `francy-seis-732.san_francisco_bikeshare.change_test_target`;

-- STEP 2. TRACE QUERY. Run it now (BEFORE), after the update and reruns (AFTER), and after the restore (RESTORED).
SELECT 'raw start_date' AS item, CAST(r.start_date AS STRING) AS value
FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test` r
JOIN `francy-seis-732.san_francisco_bikeshare.change_test_target` t USING (trip_id)
UNION ALL
SELECT 'curated start_hour', CAST(f.start_hour AS STRING)
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip_test` f
JOIN `francy-seis-732.san_francisco_bikeshare.change_test_target` t USING (trip_id)
UNION ALL
SELECT CONCAT('serving departures at hour ', CAST(s.hour_of_day AS STRING)), CAST(s.departures AS STRING)
FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour_test` s
JOIN `francy-seis-732.san_francisco_bikeshare.change_test_target` t
  ON s.station_key = t.start_station_key AND s.hour_of_day IN (t.start_hour, t.start_hour - 1)
ORDER BY item;

-- STEP 3. DIFF QUERIES: how do the test layers differ from the real ones?
-- Expected before the update and after the restore: 0 and 0 differences.
-- Expected after the update: 1 differing Curated row and 2 differing Serving rows (hour H and hour H-1).
SELECT COUNT(*) AS curated_rows_that_differ
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip` f
JOIN `francy-seis-732.san_francisco_bikeshare.fact_trip_test` g USING (trip_id)
WHERE TO_JSON_STRING(f) != TO_JSON_STRING(g);

SELECT COALESCE(a.station_key, b.station_key) AS station_key,
       COALESCE(a.hour_of_day, b.hour_of_day) AS hour_of_day,
       a.departures AS real_departures, b.departures AS test_departures,
       a.net_departures AS real_net, b.net_departures AS test_net
FROM `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour` a
FULL OUTER JOIN `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour_test` b
  ON a.station_key = b.station_key AND a.hour_of_day = b.hour_of_day
WHERE a.departures IS DISTINCT FROM b.departures
   OR a.returns IS DISTINCT FROM b.returns
ORDER BY station_key, hour_of_day;

-- STEP 4. UPDATE the test copy: move the chosen trip one hour earlier.
-- Then rerun, in order: 03_curate_test.sql, then 05_serve_test.sql. Then run Step 2 and Step 3 again.
UPDATE `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test`
SET start_date = TIMESTAMP_SUB(start_date, INTERVAL 1 HOUR)
WHERE trip_id = (SELECT trip_id FROM `francy-seis-732.san_francisco_bikeshare.change_test_target`);

-- STEP 5. RESTORE the original value in the test copy.
-- Then rerun 03_curate_test.sql and 05_serve_test.sql, run Step 2 and Step 3 again, and confirm 0 and 0 differences.
UPDATE `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips_test`
SET start_date = TIMESTAMP_ADD(start_date, INTERVAL 1 HOUR)
WHERE trip_id = (SELECT trip_id FROM `francy-seis-732.san_francisco_bikeshare.change_test_target`);
