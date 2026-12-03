# San-Francisco-bikeshare-imbalance
## Where Rebalancing Would Have Mattered: San Francisco Bikeshare, 2013-2018

An individual data-product project for the 732 course. It builds a dashboard that helps a bikeshare operations analyst see which stations and times of day had the largest imbalance between departures and returns, so rebalancing effort (moving bikes between stations by truck) can be prioritized.

Current status: P3 (Serving output, rerun, and change test) in progress. P0, P1, and P2 are complete and linked below.

Audience and need

A bikeshare operations analyst who advises where rebalancing should be concentrated. The trip data ends in April 2018, so the product describes historical patterns, not current conditions.

Questions the product should answer
Which stations have the largest net imbalance (departures minus returns), and in which hours of the day?
How does trip demand vary by hour of day, weekday, and month?
How do Customer and Subscriber trips differ in volume, duration, and time-of-day pattern?

The analysis focuses on trips from June 2017 to April 2018. Earlier trips (2013-2016) are kept in the Curated layer but flagged, because station IDs were reused between the two periods and coordinates exist only from 2017.

Data source
BigQuery public dataset bigquery-public-data.san_francisco_bikeshare
Primary table: bikeshare_trips (about 1.9M trips, 2013-08-29 to 2018-04-30, with no trips from 2016-09 to 2017-05)
Source data is not stored in this repository. All queries run against the public dataset or tables built from it in my own BigQuery project.
Project files
Milestone	File	What it holds
P0	docs/p0-feasibility.md	Feasibility document
P0	sql/00_feasibility.sql	Source profiling queries
P0	evidence/p0-feasibility-results.md	Summarized P0 results
P1	docs/p1-plan.md	Grain, model, history, and pipeline plan
P1	docs/model.svg	Model diagram
P1	sql/01_source_profile.sql	Grain test and source evidence
P1	sql/01_station_name_check.sql, sql/01_station_id_reuse_check.sql	Station ID reuse checks
P2, P3	docs/p2-build.md	One build note: run order, check results, field trace, Serving output, rerun, and change test
P2	sql/02_ingest.sql	Source to Raw
P2	sql/03_curate.sql	Raw to Curated
P2	sql/04_acceptance.sql	Acceptance checks
P3	sql/05_serve.sql	Curated to Serving (station_imbalance_by_hour)
P3	sql/06_serving_check.sql	Serving check and rerun fingerprint
P3	sql/07_change_test.sql, sql/03_curate_test.sql, sql/05_serve_test.sql	Change one value in a test copy and trace it to Serving
How to run the build
Open the BigQuery console in a project you can query from.
Run sql/02_ingest.sql, then sql/03_curate.sql. Each script replaces its table, so reruns do not append.
Run each query in sql/04_acceptance.sql separately and compare the results with docs/p2-build.md.
Run sql/05_serve.sql, then the queries in sql/06_serving_check.sql. The change test in sql/07_change_test.sql uses only _test tables and is run step by step as described in the build note.
Data and safety notes
Evidence files contain only aggregate counts, ranges, and interpretation, not source rows.
The source trips include member_birth_year, member_gender, and zip_code. These are left out of the Raw table, and no row-level values are committed.
No credentials, secrets, or data extracts are committed.
