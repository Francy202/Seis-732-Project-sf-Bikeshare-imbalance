Where Rebalancing Would Have Mattered: San Francisco Bikeshare

An individual data product project for the 732 course. I took about two million real bike share trips from San Francisco, cleaned them up in BigQuery, and built a dashboard that shows which stations get too full or too empty, and at what time of day.

The problem

In a bike share system, people pick up a bike at one station and drop it off at another. Over time, some stations run out of bikes and others get too full. A company has to drive trucks around to move bikes from the full stations to the empty ones.

My user is a bikeshare operations analyst who helps decide where those trucks should go and when. They need a quick way to see where the biggest problems are.

Questions the product answers

Which stations have the biggest difference between bikes leaving and bikes arriving, and in which hours?
How does the number of trips change by hour of the day, weekday, and month?
How are Customer trips and Subscriber trips different?
The data
Source: the public Google dataset bigquery-public-data.san_francisco_bikeshare.
Main table: bikeshare_trips. One row is one bike trip. It has 1,947,417 trips from 2013-08-29 to 2018-04-30.
I only use trips from 2017-06-28 to 2018-04-30 (963,771 trips). I explain why below.
The source data is not stored in this repository. Everything runs in BigQuery in my project francy-seis-732.
How the pipeline works
public source table  ->  Raw  ->  Curated  ->  Serving  ->  dashboard
bikeshare_trips          raw_      fact_trip   station_imbalance_by_hour
                         bikeshare_            product_* tables
                         trips
Raw is a copy of the source with nothing changed. I left out birth year, gender, and zip code because they are private and I did not need them.
Curated (fact_trip) is one row per trip, cleaned, with helpful columns added (hour, weekday, month, rider type, station key).
Serving (station_imbalance_by_hour) is one row per station per hour of the day. It is the table the user reads.
How I built it, step by step
P0: Choosing the idea and checking the data

I picked the bike share data and decided who the user is. Then I ran small queries to see if the data could answer my questions. I found:

1,947,417 trips, and every trip_id is unique.
Trips stop in April 2018, so the data is historical and static.
Rider type is stored in two different fields depending on the year. For 2013 to 2016 trips, subscriber_type says nan and the real value is in c_subscription_type.
About 13.6% of trips start at a station ID that is not in the station table.
The trip times look like local time. Trips peak at hours 8 and 17, which is when people commute.
A "station status" table exists, but it is only a current snapshot and its IDs do not match anything, so I dropped it.

Files: docs/p0-feasibility.md, sql/00_feasibility.sql, evidence/p0-feasibility-results.md.

P1: Deciding the grain and the model

I decided that one row is one completed bike trip, and I tested it. trip_id has no nulls and no repeats. Then I dug into the station problems and found important things:

The same station ID was used for different stations. 62 of 311 IDs have more than one name. For example, ID 3 was San Jose Civic Center, and later Powell St BART Station. So an ID alone is not safe, and I decided a station is its ID plus its name.
There are no trips from 2016-09 to 2017-05. The data has a nine month gap.
All 2013 to 2016 trips have no coordinates. Only trips from 2017 do.
Joining old trips to the station table by ID gave the wrong station name every time (0 matches out of 761,983 trips).

Because of this, I narrowed my analysis to the 2017 to 2018 trips. I also wrote my plan for the layers, my checks, and a model diagram.

Files: docs/p1-plan.md, docs/model.png (svg), sql/01_source_profile.sql, sql/01_station_name_check.sql, sql/01_station_id_reuse_check.sql.

P2: Building Raw and Curated

I built the first two layers and checked them.

Raw has 1,947,417 rows, the same as the source.
Curated has 1,947,417 rows. It has no filter, join, or deduplication, so no trip is lost.
In Curated I combined the two rider type fields into one, built the station key, added the hour, weekday and month, and marked trips over one day (296 of them) with a flag instead of deleting them.
Check 1: trip_id is still unique and the counts match across source, Raw, and Curated.
Check 2: in the 2017+ window, one station key is always one place (299 keys, 0 with more than one location), and joining back to Raw does not duplicate trips.

Files: sql/02_ingest.sql, sql/03_curate.sql, sql/04_acceptance.sql, and docs/p2-build.md.

P3: The Serving table, rerun, and change test

I built the table the user reads, then tested it.

Serving table: 6,855 rows. Total departures and total returns are both 963,771, and the net is 0.
Checking one number: I recounted the top station-hour from Raw without using my other tables. The numbers matched exactly.
Rerun: I ran the pipeline again with the same input. The Serving table gave the same result (same row count, totals, and fingerprint).
Change test: In a test copy, I moved one trip one hour earlier and followed the change through Curated and Serving. Exactly one Curated row and two Serving rows changed. Then I put the value back and everything matched the original.

Files: sql/05_serve.sql, sql/06_serving_check.sql, sql/07_change_test.sql with sql/03_curate_test.sql and sql/05_serve_test.sql. The results are in docs/p3-serving.md.

P4: The dashboard and access

I added three small tables for the dashboard (station totals, trips by hour and rider type, and trips by month and weekday) and checked that each one adds up to 963,771 trips. Then I built the dashboard on top of them.

Files: sql/08_product_tables.sql.

Final results
Biggest imbalance: the San Francisco Caltrain station (Townsend St at 4th St) at 5 in the evening. It has 2,160 departures and 8,679 returns, so the net is -6,519. About 8,700 bikes arrive and only about 2,200 leave, so this station fills up. A truck should take bikes away from it.
Busy hours: trips peak at 8 in the morning (240,965) and 5 in the evening (239,800), across all years. This looks like commuting.
Rider types: across all trips, 1,635,446 were Subscribers and 311,971 were Customers.
Why the station key matters: 62 of 311 station IDs have more than one name. Together they cover 1,221,911 trips, which is 62.7% of all trips. If I had used the ID alone, different stations would have been mixed together for those trips.
The dashboard

https://datastudio.google.com/reporting/c004787d-18d7-4f82-9544-b352dd9f39cd

Page	Table it reads
Where to send trucks (station ranking)	product_station_totals
One station, hour by hour	station_imbalance_by_hour
Demand by hour, weekday and rider type: product_trips_by_hour_rider (hour and rider type) and product_trips_by_month_weekday (weekday)

All tables are in project francy-seis-732, dataset san_francisco_bikeshare.

How to read the numbers:

Every page covers trips from 2017-06-28 to 2018-04-30. Times are San Francisco local time.
net_departures is departures minus returns. A negative number means more bikes arrive than leave, so the station fills up.

Trace one result. The Caltrain number above comes from station_imbalance_by_hour, built by sql/05_serve.sql from fact_trip. I checked it with sql/06_serving_check.sql. The full trace is in docs/p2-build.md.

Last updated and how to refresh. The source has no new trips after 2018-04-30, so it does not change. I loaded Raw on 2026-12-02. Each product table has a built_at column. To refresh, run 02_ingest.sql, 03_curate.sql, 05_serve.sql, and 08_product_tables.sql in that order. Each one replaces its table.

Access I shared

Account	Access	What I shared
john.chandler@gmail.com	Owner	[fill in what you did]
john@datainsightsllc.com	Analyst	[fill in what you did]
john@cadenceanalytics.org	End user	[fill in what you did]

No passwords, keys, or credentials are in this repository.

Limits
The data is old, so the dashboard shows the past and not today.
I only have about ten months of usable trips, so there is no full year.
The dashboard charts demand by hour and by weekday. The monthly table (product_trips_by_month_weekday) is built and checked, but I did not chart months.
The numbers count trips. They show where bikes moved, but not where someone wanted a bike and could not find one.
I did not build separate station, date, and rider type tables. Those are columns inside fact_trip, and my model diagram shows what they would look like as separate tables.
How to run it
Open the BigQuery console in a project you can query from.
Run sql/02_ingest.sql, then sql/03_curate.sql.
Run each query in sql/04_acceptance.sql one at a time and compare with docs/p2-build.md.
Run sql/05_serve.sql, then the queries in sql/06_serving_check.sql.
Run sql/08_product_tables.sql. The last query should show 963,771 four times.
The change test in sql/07_change_test.sql only uses tables that end in _test. Run it one step at a time, as described in the build note.
Repository layout
README.md
.gitignore
docs/       p0-feasibility.md, p1-plan.md, p2-build.md, p3-serving.md, model.png, model.svg
evidence/   p0-feasibility-results.md
sql/        00 to 08 (feasibility, source profile, ingest, curate, checks, serve, change test, product tables)
## Data and safety notes

- The evidence files only have counts, ranges, and my explanations. They do not have source rows.
- The source trips include birth year, gender, and zip code. I left them out of the Raw table, and no row-level values are in this repository.
- No credentials, secrets, or data extracts are committed.
