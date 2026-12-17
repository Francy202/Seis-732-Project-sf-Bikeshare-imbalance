Project: Where Rebalancing Would Have Mattered (San Francisco Bikeshare). My plan is in [docs/p1-plan.md](p1-plan.md) and the model is in [docs/model.png](model.png).

Code I use in this note: [02_ingest.sql](../sql/02_ingest.sql), [03_curate.sql](../sql/03_curate.sql), [04_acceptance.sql](../sql/04_acceptance.sql), [05_serve.sql](../sql/05_serve.sql), [06_serving_check.sql](../sql/06_serving_check.sql), [07_change_test.sql](../sql/07_change_test.sql).

## 1. Establish the input and run ingestion

**Audience and question.** My user is a bikeshare operations analyst who decides where bikes should be moved between stations by truck. My main question is which stations had the biggest net imbalance (departures minus returns), and in which hours, from mid-2017 to April 2018. I also look at how Customer and Subscriber trips differ.

**What this builds.** The trip-level Curated table, and the Serving table the analyst would read. The dashboard on top of Serving is not built yet.

**Changes since P1.** The source and the grain did not change. Two small changes: I moved my second check from a source-level query to a check on the Curated path, because P2 asks for checks on what I built. The rider type check is now check 3.

**Source.** `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips`, all rows. From P0 it has 1,947,417 rows, trips from 2013-08-29 to 2018-04-30, and it was last modified 2026-09-09 UTC. It has no new trips since 2018, so it is basically static.

**Where I build.** Google Cloud project `francy-seis-732`, my own BigQuery dataset `san_francisco_bikeshare` (it has the same name as the public one but is a different dataset), location US. The copy worked, which only happens when the locations match.

**Source to Raw.** [02_ingest.sql](../sql/02_ingest.sql) uses `CREATE OR REPLACE TABLE ... AS SELECT` to copy the public table into `raw_bikeshare_trips`. Raw keeps every row with the source values unchanged. I left out `member_birth_year`, `member_gender`, `zip_code` (sensitive, and I don't need them) and the two geography columns. I added `_loaded_at` and `_source`.

**Result.** I ran it on 2026-12-02 (`_loaded_at` 02:29:05 UTC). One Raw row is one bike trip as it was recorded in the source.

| Source rows | Raw rows |
|---|---|
| 1,947,417 | 1,947,417 |

**Limit on reproducing.** If Google changes the public table, my counts could differ. I wrote down the last-modified date and the row count above.

## 2. Build Curated at the intended grain

One Curated row (`fact_trip`) is one completed bike trip, identified by `trip_id`. It is built by [03_curate.sql](../sql/03_curate.sql).

| Rule | Why I need it | Evidence |
|---|---|---|
| `rider_type` combines `subscriber_type` and `c_subscription_type` into Customer or Subscriber | The Customer vs Subscriber question needs one field for all years | 2013-2016 trips (983,646, about 50.5%) have `nan` in `subscriber_type` and the real value in `c_subscription_type`. 2017-2018 uses `subscriber_type` |
| Hour, weekday, month and date come from `start_date` with no time zone change | Imbalance by hour needs the local hour | Trips peak at hours 8 and 17 (about 240,000 each), so the times are local time even though they are labeled UTC |
| `station_key` is station ID plus station name | The same station ID is used for different stations | 62 of 311 IDs have more than one name. For 2013-2016 trips joined by ID, the station_info name matched 0 of 761,983 times |
| No join to `station_info` | Joining older trips by ID gives the wrong station | Same evidence as above |
| `source_period` is `before_2017` or `from_2017` | My analysis window starts in 2017 | No trips from 2016-09 to 2017-05, coordinates only exist from 2017, and the window has 963,771 trips |
| No deduplication | The source has no repeated trips | 0 null and 0 repeated `trip_id` in P0 and P1 |
| Trips over a day are flagged (`is_over_one_day`), not removed | A long trip is still a trip. The flag lets me exclude them later | 296 trips are longer than one day |

Coordinates stay in Raw. Check 2 joins back to Raw when it needs them.

**Row count.** Raw has 1,947,417 rows and Curated has 1,947,417 rows. They are equal because Curated has no filter, no join and no deduplication.

**Field trace.**
- `start_station_id` and `start_station_name` in the source, the same fields in Raw, and in Curated `start_station_key = CONCAT(CAST(start_station_id AS STRING), '|', COALESCE(start_station_name, '(unknown)'))`. Observed: 299 start station keys in the 2017+ window and 311 start station IDs across all years. This feeds the departures column in Serving (section 5).
- `subscriber_type` and `c_subscription_type` in the source become `rider_type` in Curated. Observed: Subscriber 1,635,446 and Customer 311,971. This will feed a Customer vs Subscriber view (planned, not built).

## 3. Run and interpret two acceptance checks

All checks are in [04_acceptance.sql](../sql/04_acceptance.sql).

| Risk and affected result | Check code | Expected result and why | Observed result | Interpretation or action |
|---|---|---|---|---|
| Repeated or lost trips would change every trip count (grain) | Check 1 | Source, Raw and Curated all have 1,947,417 rows, with 0 null and 0 repeated `trip_id`. Nothing filters, joins or dedupes, so each trip should appear once | 1,947,417 in each. 0 null. 0 repeated | The grain holds, so trip counts are safe to use |
| One station key might be more than one place, or the join back to Raw might duplicate trips (meaning of the station result) | Check 2 | In the 2017+ window, Curated rows equal the rows after joining to Raw by `trip_id` (963,771), and 0 station keys have more than one location (rounded to about 100 m) | 963,771 and 963,771. 299 keys. 0 keys with more than one location | Inside the window each key is one place and the join does not duplicate or drop trips. It cannot cover 2013-2016 because those trips have no coordinates, which is one reason I use the 2017+ window |

**Check 3 (rider type, extra).** I counted Customer and Subscriber straight from the two source fields and compared with Curated. Subscriber was 1,635,446 in both and Customer was 311,971 in both. They add up to 1,947,417, so no trip has an unusable rider type.

**Extra case (what ID alone would do).** 62 of 311 start station IDs split into more than one station key, covering 1,221,911 trips (62.7%). If I had used the ID alone, different station names would be merged for 62.7% of trips. Some of these are renames or moves inside one period and some are IDs reused across the 2016-2017 gap. For example ID 3 is San Jose Civic Center, then Powell St BART Station. A different name does not always mean a different place, and I only checked places for 2017+ (check 2). I kept ID plus name as the key.

No check failed, so I did not have to fix anything.

## 4. Reproducibility and next step

| Step | File | Needs to exist first | What it does to objects | What I look at |
|---|---|---|---|---|
| 1. Raw | [02_ingest.sql](../sql/02_ingest.sql) | Access to the public dataset, project `francy-seis-732` | Creates the dataset if it is missing and replaces `raw_bikeshare_trips` | `source_rows` and `raw_rows` both 1,947,417 |
| 2. Curated | [03_curate.sql](../sql/03_curate.sql) | Raw table | Replaces `fact_trip` | `raw_rows` and `curated_rows` both 1,947,417 |
| 3. Checks | [04_acceptance.sql](../sql/04_acceptance.sql) | Raw and Curated | Only reads | Compare with section 3, one query at a time |
| 4. Serving | [05_serve.sql](../sql/05_serve.sql) | Curated table | Replaces `station_imbalance_by_hour` | Rows and totals in section 5 |
| 5. Serving check | [06_serving_check.sql](../sql/06_serving_check.sql) | Raw and Serving | Only reads | Checks A and B in section 6, and the fingerprint in section 7 |
| Test only | [07_change_test.sql](../sql/07_change_test.sql) with [03_curate_test.sql](../sql/03_curate_test.sql) and [05_serve_test.sql](../sql/05_serve_test.sql) | Raw, Curated and Serving | Only creates and changes tables ending in `_test` | Section 7 |

Steps 1, 2 and 4 replace their table every time, so running them again does not add rows, and `_loaded_at` changes each run. I saved my results in this note before rerunning anything.

**Main limitation.** Only trips from mid-2017 have coordinates, and there are no trips for the nine months before that, so my result covers about ten months and no full year. Curated keeps the older trips but marks them with `source_period`.

**Still to do.** The dashboard that reads the Serving table is not built.

## 5. Serving output

**Table.** `francy-seis-732.san_francisco_bikeshare.station_imbalance_by_hour`, built by [05_serve.sql](../sql/05_serve.sql).

**Who uses it.** The bikeshare operations analyst. They sort it by `net_departures` to see which stations and hours need rebalancing.

**One row** is one station (`station_key`) in one hour of the day (0 to 23, local time), added up over the trips in my window (`source_period = 'from_2017'`, trips from 2017-06-28 to 2018-04-30). If a station had no trips in an hour, there is no row for it.

| Serving column | Curated field or rule it uses |
|---|---|
| `station_key`, `station_id`, `station_name` | `start_station_key` (for departures) or `end_station_key` (for returns). The key is the station ID, `|`, and the station name |
| `hour_of_day` | `start_hour` for departures and `EXTRACT(HOUR FROM end_ts)` for returns |
| `departures` | Count of Curated rows where `source_period = 'from_2017'`, grouped by `start_station_key` and `start_hour` |
| `returns` | Count of Curated rows where `source_period = 'from_2017'`, grouped by `end_station_key` and the hour of `end_ts` |
| `net_departures` | `departures - returns`. Positive means more bikes left than came in that hour |

**Result (run 2026-12-03).** 6,855 Serving rows, total departures 963,771, total returns 963,771 and total net 0. Both totals equal the 963,771 trips in the window, so each window trip is counted once as a departure and once as a return.

A trip that starts in the window counts as a return at its end station even if it ends after midnight, because the window is set by the start time.

## 6. Check one number

**The number.** The station-hour with the biggest net imbalance, because that is what the analyst would act on. It is `30|San Francisco Caltrain (Townsend St at 4th St)` at hour 17. Check A in [06_serving_check.sql](../sql/06_serving_check.sql) recounts it straight from Raw. It does not use `fact_trip`, `station_key` or the Serving logic. It matches on station ID and name and uses `EXTRACT(HOUR ...)` on the raw times.

| Number | Expected (recount from Raw) | Observed (Serving) | Result |
|---|---|---|---|
| Departures, station 30, hour 17 | 2,160 | 2,160 | Match |
| Returns, station 30, hour 17 | 8,679 | 8,679 | Match |
| Net, station 30, hour 17 | -6,519 | -6,519 | Match |

**What this checks.** That grouping by station key and hour, and the window filter, did not lose or double count any trips. The Serving numbers equal a separate count from the Raw rows.

**Check B.** Total departures and total returns in Serving are each 963,771, which equals the window trip count I counted from Raw, and the net total is 0.

**What it means.** The top imbalance is negative. About 8,700 bikes arrive at this Caltrain station at hour 17 and only about 2,200 leave, so the analyst would look at taking bikes away from it in the evening peak. The numbers matched, so I did not need to fix anything.

## 7. Rerun and change test

**Same-input rerun.** I ran the fingerprint query in [06_serving_check.sql](../sql/06_serving_check.sql), then reran `02_ingest.sql`, `03_curate.sql` and `05_serve.sql` with the same input, then ran the fingerprint again. `_loaded_at` in Raw changes every run, but Serving does not use it.

| | Rows | Total departures | Total returns | Fingerprint |
|---|---|---|---|---|
| Before rerun | 6,855 | 963,771 | 963,771 | -7662833158209547130 |
| After rerun | 6,855 | 963,771 | 963,771 | -7662833158209547130 |

The rows and values match, so the same input gives the same Serving result.

**Change test.** Code: [07_change_test.sql](../sql/07_change_test.sql), with [03_curate_test.sql](../sql/03_curate_test.sql) and [05_serve_test.sql](../sql/05_serve_test.sql), which only use `_test` tables. I copied Raw to `raw_bikeshare_trips_test` and pointed the downstream SQL at the copy. The query in Step 1 picked trip `201709011703302749`, a departure from `30|San Francisco Caltrain (Townsend St at 4th St)` at 2017-09-01 17:03:30, which is in the busiest imbalance station-hour. I used UPDATE to move that trip's start time one hour earlier in the test copy. Then I reran `03_curate_test.sql` and `05_serve_test.sql`, since those read the changed table, and compared the layers. After that I used UPDATE to put the time back and reran the same two steps. My real tables were not touched.

| Layer | Before | After update and reruns | After restore and reruns |
|---|---|---|---|
| Raw test `start_date` | 2017-09-01 17:03:30 | 2017-09-01 16:03:30 | 2017-09-01 17:03:30 |
| Curated test `start_hour` | 17 | 16 | 17 |
| Serving departures, station 30, hour 16 | 531 | 532 | 531 |
| Serving departures, station 30, hour 17 | 2,160 | 2,159 | 2,160 |
| Serving net, hour 16 | -5,331 | -5,330 | -5,331 |
| Serving net, hour 17 | -6,519 | -6,520 | -6,519 |
| Curated rows that differ from the real table | 0 | 1 | 0 |
| Serving rows that differ from the real table | 0 | 2 | 0 |

**What changed.** The changed start time moved the trip's `start_hour` from 17 to 16 in Curated. In Serving, one departure moved from hour 17 to hour 16 at that station, so departures went up by 1 at hour 16 and down by 1 at hour 17, and net changed the same way. Returns did not change because I did not touch the end time. Only 1 Curated row and 2 Serving rows were different from the real tables, which is what I expected. After the restore and reruns, every value was back to the original and the comparison showed no differing rows.

## AI and tool note

I used Claude to help write the SQL, design the checks and draft this note. I ran every query in BigQuery myself and the numbers in this note come from my results. [Edit this so it says what you actually did and checked.]
