P2 Build: Source to Raw to Curated

Project: Where Rebalancing Would Have Mattered (San Francisco Bikeshare). Plan: docs/p1-plan.md, model: docs/model.png. Code: 02_ingest.sql, 03_curate.sql, 04_acceptance.sql.

1. Establish the input and run ingestion

Audience and question (from P1). A bikeshare operations analyst deciding where rebalancing effort should go. Primary question: which stations had the largest net imbalance (departures minus returns), and in which hours, from mid-2017 to April 2018? Supporting question: how do Customer and Subscriber trips differ?

What this path builds. The trip-level Curated fact table that the imbalance and rider-type views will read. The Serving output (station_imbalance_by_hour) is planned for P3.

Changes since P1. The source and grain did not change. Two small changes: (1) the second planned check moved from a source-level query (P1 Query 4) to a check on the Curated path (check 2 below), because the assignment asks for checks of the implemented path; (2) the rider-type check, called check 2 in the P1 plan, is now check 3 and is supporting evidence.

Source and subset. bigquery-public-data.san_francisco_bikeshare.bikeshare_trips, all rows (no date bound). P0 profile: 1,947,417 rows, trips from 2013-08-29 to 2018-04-30, table last modified 2026-09-09 UTC. The trip data has not received new trips since 2018, so the source is effectively static.

Build location. Google Cloud project francy-seis-732, BigQuery dataset san_francisco_bikeshare (my own dataset, separate from the public one), processing location US [confirm in the dataset Details tab]. The dataset is created with location = 'US' in the ingest script, and the copy from the public dataset succeeded, which requires the locations to match.

Source to Raw. sql/02_ingest.sql runs CREATE OR REPLACE TABLE ... AS SELECT from the public table into raw_bikeshare_trips. Raw keeps every source row and the source's own values, unchanged. It leaves out member_birth_year, member_gender, zip_code (sensitive and not needed) and the two geography columns, and adds _loaded_at and _source.

Result. Run on 2026-12-02 (_loaded_at = 02:29:05 UTC). One Raw row is one bike trip as recorded in the source.

Source rows	Raw rows
1,947,417	1,947,417

Reproducibility limit. If Google updates the public table, counts could differ from these. The table's last-modified date (2026-09-09) and row count are recorded above.

2. Build Curated at the intended grain

One Curated row (fact_trip) is one completed bike trip, identified by trip_id. Built by sql/03_curate.sql.

Rule	Why it supports the question	Evidence
rider_type combines subscriber_type and c_subscription_type into Customer or Subscriber	Customer vs. Subscriber needs one field for all years	2013-2016 rows (983,646 trips, 50.5%) have nan in subscriber_type and the value in c_subscription_type; 2017-2018 rows use subscriber_type
Hour, weekday, month, and date come from start_date with no time zone conversion	Imbalance by hour needs the local hour	Trips peak at hours 8 and 17 (240,965 and 239,800), so the values are local time labeled UTC
station_key = station ID + name	One station ID can refer to different stations	62 of 311 IDs have more than one name; names agree with station_info for 0 of 761,983 matched trips in 2013-2016
No join to station_info	Joining older trips by ID attaches the wrong station	Same evidence as above
source_period = before_2017 / from_2017	The analysis window is from 2017	No trips from 2016-09 to 2017-05; coordinates exist only from 2017; the window has 963,771 trips
No deduplication	Source has no repeated trips	P0 and P1: 0 null and 0 repeated trip_id
Trips over a day are flagged (is_over_one_day), not removed	A long trip is still a trip; the flag lets later steps exclude it	296 trips exceed one day

Coordinates stay in Raw and are not copied to Curated; check 2 joins back to Raw to use them.

Row count. Raw 1,947,417 and Curated 1,947,417. They are equal because Curated has no filter, no join, and no deduplication.

Field trace.

Source field start_station_id + start_station_name, Raw field with the same names, Curated rule start_station_key = CONCAT(CAST(start_station_id AS STRING), '|', COALESCE(start_station_name, '(unknown)')). Observed: 299 start station keys in the 2017+ window; across all years, 311 start station IDs. Planned output: departures per station key and hour in station_imbalance_by_hour (P3, not built).
Source fields subscriber_type + c_subscription_type, Curated rider_type. Observed: Subscriber 1,635,446 and Customer 311,971. Planned output: the Customer vs. Subscriber view (not built).
3. Run and interpret two acceptance checks

All checks are in sql/04_acceptance.sql.

Risk and affected result	Check code	Expected result and why	Observed result	Interpretation or action
Repeated or lost trips would change every trip count (grain)	Check 1	Source, Raw, and Curated counts equal 1,947,417; 0 null and 0 repeated trip_id. No step filters, joins, or deduplicates, so every trip should appear once	1,947,417 in each; 0 null; 0 repeated	The grain holds and trip counts are safe to use
One station key could stand for more than one place, or the join back to Raw could duplicate trips (meaning of the station result)	Check 2	In the 2017+ window, Curated rows equal rows after joining to Raw by trip_id (963,771); 0 station keys with more than one location (rounded to about 100 m). trip_id is unique and coordinates are fixed per station	963,771 and 963,771; 299 keys; 0 keys with more than one location	Within the window each key is one place and the join neither duplicates nor drops trips. The check cannot cover 2013-2016 because those trips have no coordinates, which is why the analysis uses the 2017+ window

Supporting check 3 (rider type). An independent count from the source fields matches the Curated rider_type counts: Subscriber 1,635,446 and 1,635,446; Customer 311,971 and 311,971. The two counts add up to 1,947,417, the Curated row count, so no trip has an unusable rider type.

Optional case (what ID alone would do). 62 of 311 start-station IDs split into more than one station key, covering 1,221,911 trips (62.7%). Keying by ID alone would have treated differently named stations as one for 62.7% of trips. Some are relocations or renames inside one period and others are IDs reused across the 2016-2017 break (for example, ID 3 is San Jose Civic Center, then Powell St BART Station). Names that differ do not always mean different places; I verified places only for 2017+ (check 2). I kept the ID plus name key.

No check failed, so no correction was needed.

4. Reproducibility and next step
Step	File	Needs to exist first	Effect	What to inspect
1. Raw	02_ingest.sql	Access to the public dataset; project francy-seis-732	Creates the dataset if missing; replaces raw_bikeshare_trips	source_rows = raw_rows = 1,947,417
2. Curated	03_curate.sql	Raw table	Replaces fact_trip	raw_rows = curated_rows = 1,947,417
3. Checks	04_acceptance.sql	Raw and Curated	Read-only	Compare with the section 3 results; run each query separately

Both build steps replace their table, so rerunning does not append, and _loaded_at changes on each run. The results above are saved in this note before any rerun.

Main limitation. Only trips from mid-2017 have coordinates, and there are no trips for nine months before that, so the audience result covers about ten months and no full seasonal cycle. Curated keeps the earlier trips but marks them with source_period.

Next P3 step. Build the Serving table station_imbalance_by_hour for the 2017+ window, then do the rerun and changed-input demonstrations and compare imbalance by ID versus by station_key for IDs such as 70 and 73.
