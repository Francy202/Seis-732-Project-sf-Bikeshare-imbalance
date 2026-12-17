# P2 Acceptance Results

Aggregate results only. Queries are in `sql/04_acceptance.sql`. Full explanation is in `docs/p2-build.md`. Run in BigQuery project `francy-seis-732`, dataset `san_francisco_bikeshare`.

## Check 1: row counts and trip_id

| Layer | Rows |
|---|---|
| Source (bikeshare_trips) | 1,947,417 |
| Raw (raw_bikeshare_trips) | 1,947,417 |
| Curated (fact_trip) | 1,947,417 |

There are 0 null trip_id and 0 repeated trip_id. Result: PASS. One Curated row is one trip, and no trip was lost or repeated.

## Check 2: station key and join back to Raw (2017 and later)

Curated rows: 963,771. Rows after joining back to Raw by trip_id: 963,771. There are 299 station keys in this window. Result: PASS. The join does not duplicate trips.

## Check 3: rider type (supporting)

| Rider type | Curated count | Count from source fields |
|---|---|---|
| Subscriber | 1,635,446 | 1,635,446 |
| Customer | 311,971 | 311,971 |

The two counts add up to 1,947,417.

## Station ID reuse

62 of 311 start station IDs have more than one name. They cover 1,221,911 trips (62.7%). This is why the station key is the ID plus the name.
