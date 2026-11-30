-- 04_acceptance.sql: executable checks. Run each query separately (select it, then Run).

-- CHECK 1 (grain): trip_id still identifies one Curated row, and no trip was added or dropped.
-- Expected: source_rows = raw_rows = curated_rows (1,947,417 in P0); null_trip_ids = 0; repeated_trip_id_groups = 0.
SELECT
  (SELECT COUNT(*) FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`) AS source_rows,
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips`) AS raw_rows,
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`) AS curated_rows,
  (SELECT COUNTIF(trip_id IS NULL) FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`) AS null_trip_ids,
  (SELECT COUNTIF(n > 1)
     FROM (SELECT trip_id, COUNT(*) AS n FROM `francy-seis-732.san_francisco_bikeshare.fact_trip` GROUP BY trip_id)) AS repeated_trip_id_groups;

-- CHECK 2 (meaning of a row for Question 3): the combined rider_type matches an independent count from the source.
-- Expected: matches = TRUE for both rows. The source counts use the two source fields directly,
-- not the CASE rule in 03_curate.sql.
WITH src AS (
  SELECT 'Customer' AS rider_type,
         COUNTIF('Customer' IN (subscriber_type, c_subscription_type)) AS source_count
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  UNION ALL
  SELECT 'Subscriber',
         COUNTIF('Subscriber' IN (subscriber_type, c_subscription_type))
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
),
cur AS (
  SELECT rider_type, COUNT(*) AS curated_count
  FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`
  GROUP BY rider_type
)
SELECT s.rider_type, s.source_count, c.curated_count, s.source_count = c.curated_count AS matches
FROM src s
LEFT JOIN cur c USING (rider_type);

-- CHECK 2b: no trip is left with an unusable rider type. Expected: unknown_rider_type = 0.
SELECT COUNTIF(rider_type NOT IN ('Customer', 'Subscriber')) AS unknown_rider_type
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`;

-- INFO (not pass/fail): why station_key combines ID and name.
-- Expected: station_keys is greater than station_ids, because some IDs were reused for different stations.
SELECT COUNT(DISTINCT start_station_id) AS station_ids,
       COUNT(DISTINCT start_station_key) AS station_keys
FROM `francy-seis-732.san_francisco_bikeshare.fact_trip`;
