-- P1 source evidence: does one station_id always mean one physical station?
-- Context: H1 compared coordinates and reported "same location", but H2 shows the same ID
-- with names like "San Jose Civic Center" and "Powell St BART Station". H1 probably ignored
-- old rows with NULL coordinates. These queries test that.
-- Check validator bytes first. All aggregates; station names are not sensitive.

-- H3. Are coordinates and names missing in some years? (explains the H1 result)
SELECT EXTRACT(YEAR FROM start_date) AS yr,
       COUNT(*) AS trips,
       COUNTIF(start_station_latitude IS NULL) AS null_start_lat,
       COUNTIF(start_station_name IS NULL) AS null_start_name
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
GROUP BY yr
ORDER BY yr;

-- H4. Monthly trip counts: is there a gap between 2016 and mid-2017?
SELECT DATE_TRUNC(DATE(start_date), MONTH) AS month, COUNT(*) AS trips
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
GROUP BY month
ORDER BY month;

-- H5. Which IDs have more than one name? (one row; check whether 70 and 73 are included)
SELECT STRING_AGG(CAST(start_station_id AS STRING), ', ' ORDER BY start_station_id) AS ids_with_multiple_names
FROM (
  SELECT start_station_id
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY start_station_id
  HAVING COUNT(DISTINCT start_station_name) > 1
);

-- H6. Do the same IDs appear before and after 2017, and do their names change?
-- "old" = trips before 2017-01-01, "new" = trips from 2017-01-01 onward (a label for this check).
SELECT COUNT(*) AS station_ids,
       COUNTIF(in_old AND in_new) AS ids_in_both_periods,
       COUNTIF(in_old AND in_new AND names > 1) AS both_periods_multi_name,
       COUNTIF(names > 1 AND NOT (in_old AND in_new)) AS multi_name_within_one_period
FROM (
  SELECT start_station_id,
         LOGICAL_OR(start_date < TIMESTAMP '2017-01-01') AS in_old,
         LOGICAL_OR(start_date >= TIMESTAMP '2017-01-01') AS in_new,
         COUNT(DISTINCT start_station_name) AS names
  FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`
  GROUP BY start_station_id
);

-- H7. When trips join station_info by ID, does the trip's station name agree with the info name?
-- A low share in older years would mean joining by ID alone attaches the wrong station.
SELECT EXTRACT(YEAR FROM t.start_date) AS yr,
       COUNT(*) AS trips_matched_by_id,
       COUNTIF(t.start_station_name = si.name) AS same_name
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips` t
JOIN `bigquery-public-data.san_francisco_bikeshare.bikeshare_station_info` si
  ON CAST(t.start_station_id AS STRING) = si.station_id
GROUP BY yr
ORDER BY yr;
