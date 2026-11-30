-- 02_ingest.sql: source -> Raw
-- Assumptions to confirm before running:
--   * Your project is `francy-seis-732` and your own dataset is also named `san_francisco_bikeshare` (separate from the public one, so always use the full project.dataset.table path).
--   * The public dataset's location is US (check the dataset Details tab). The new dataset must
--     be in the SAME location, or the copy will fail. Also set Query settings > Data location to match.
-- Source: bigquery-public-data.san_francisco_bikeshare.bikeshare_trips
--   P0 profile: 1,947,417 rows, trips 2013-08-29 to 2018-04-30, table last modified 2026-09-09 (UTC).
-- Operation: CREATE OR REPLACE rewrites the Raw table each run (no append).

CREATE SCHEMA IF NOT EXISTS `francy-seis-732.san_francisco_bikeshare`
OPTIONS (location = 'US');

-- Raw keeps every source row and the source's own values, with no cleaning.
-- Dropped on purpose: member_birth_year, member_gender, zip_code (sensitive, not needed for the
-- question) and the two GEOGRAPHY columns (derivable from the latitude/longitude columns).
-- Added: _loaded_at (when this table was built) and _source (where it came from).
CREATE OR REPLACE TABLE `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips` AS
SELECT
  trip_id,
  duration_sec,
  start_date,
  start_station_id,
  start_station_name,
  start_station_latitude,
  start_station_longitude,
  end_date,
  end_station_id,
  end_station_name,
  end_station_latitude,
  end_station_longitude,
  bike_number,
  subscriber_type,
  c_subscription_type,
  bike_share_for_all_trip,
  CURRENT_TIMESTAMP() AS _loaded_at,
  'bigquery-public-data.san_francisco_bikeshare.bikeshare_trips' AS _source
FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`;

-- Verify: Raw row count should equal the source row count (1,947,417 in P0).
SELECT
  (SELECT COUNT(*) FROM `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`) AS source_rows,
  (SELECT COUNT(*) FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips`) AS raw_rows,
  (SELECT MAX(_loaded_at) FROM `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips`) AS loaded_at;
