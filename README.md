# San-Francisco-bikeshare-imbalance
## Where Rebalancing Would Have Mattered: San Francisco Bikeshare, 2013-2018

An individual data-product project for the 732 course. It builds a dashboard that helps a bikeshare operations analyst see which stations and times of day had the largest imbalance between departures and returns, so rebalancing effort (moving bikes between stations by truck) can be prioritized.

**Current status:** P2 (working ingestion, curation, and acceptance checks) in progress. P0 and P1 are complete and linked below.

## Audience and need

A bikeshare operations analyst who advises where rebalancing should be concentrated. The trip data ends in April 2018, so the product describes historical patterns, not current conditions.

## Questions the product should answer

1. Which stations have the largest net imbalance (departures minus returns), and in which hours of the day?
2. How does trip demand vary by hour of day, weekday, and month?
3. How do Customer and Subscriber trips differ in volume, duration, and time-of-day pattern?

The analysis focuses on trips from June 2017 to April 2018. Earlier trips (2013-2016) are kept in the Curated layer but flagged, because station IDs were reused between the two periods and coordinates exist only from 2017.

## Data source

- BigQuery public dataset `bigquery-public-data.san_francisco_bikeshare`
- Primary table: `bikeshare_trips` (about 1.9M trips, 2013-08-29 to 2018-04-30, with no trips from 2016-09 to 2017-05)
- Source data is not stored in this repository. All queries run against the public dataset or tables built from it in my own BigQuery project.

## Project files

| Milestone | File | What it holds |
|---|---|---|
| P0 | [docs/p0-feasibility.md](docs/p0-feasibility.md) | Feasibility document |
| P0 | [sql/00_feasibility.sql](sql/00_feasibility.sql) | Source profiling queries |
| P0 | [evidence/p0-feasibility-results.md](evidence/p0-feasibility-results.md) | Summarized P0 results |
| P1 | [docs/p1-plan.md](docs/p1-plan.md) | Grain, model, history, and pipeline plan |
| P1 | [docs/model.svg](docs/model.svg) | Model diagram |
| P1 | [sql/01_source_profile.sql](sql/01_source_profile.sql) | Grain test and source evidence |
| P1 | [sql/01_station_name_check.sql](sql/01_station_name_check.sql), [sql/01_station_id_reuse_check.sql](sql/01_station_id_reuse_check.sql) | Station ID reuse checks |
| P2 | [docs/p2-build.md](docs/p2-build.md) | Build explanation, run order, check results, field trace (added when the P2 results are recorded) |
| P2 | [sql/02_ingest.sql](sql/02_ingest.sql) | Source to Raw |
| P2 | [sql/03_curate.sql](sql/03_curate.sql) | Raw to Curated |
| P2 | [sql/04_acceptance.sql](sql/04_acceptance.sql) | Acceptance checks |

## How to run the P2 build

1. Open the BigQuery console in a project you can query from.
2. Run `sql/02_ingest.sql`, then `sql/03_curate.sql`. Each script replaces its table, so reruns do not append.
3. Run each query in `sql/04_acceptance.sql` separately and compare the results with `docs/p2-build.md`.

## Data and safety notes

- Evidence files contain only aggregate counts, ranges, and interpretation, not source rows.
- The source trips include `member_birth_year`, `member_gender`, and `zip_code`. These are left out of the Raw table, and no row-level values are committed.
- No credentials, secrets, or data extracts are committed.
