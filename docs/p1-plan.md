# P1 Plan: Grain, Model, History and Pipeline

Project: Where Rebalancing Would Have Mattered (San Francisco Bikeshare)
Model diagram: [model.svg](model.svg) | Profiling code: [sql/01_source_profile.sql](../sql/01_source_profile.sql)
## 1. Establish the question and check the source

**Audience and need (from P0).** A bikeshare operations analyst who advises where rebalancing (moving bikes between stations by truck) should be focused.

**Primary question.** Which stations had the largest net imbalance (departures minus returns), and in which hours of the day, from July 2017 to April 2018?
**Supporting question.** How do Customer and Subscriber trips differ? The same model answers it.

**Material changes from P0.**
- The analysis window is narrowed to trips from 2017-06-28 to 2018-04-30 (963,771 trips). Reasons are in the source evidence below.
- Station IDs are not stable: the same ID refers to different stations over time, so the model keys stations by ID plus name.
- Coordinates exist only from 2017. P0 said trips carry coordinates for all years; that was wrong for 2013-2016.

**Source objects.**
- `bigquery-public-data.san_francisco_bikeshare.bikeshare_trips` (primary): one row per trip, 1,947,417 rows, 386.5 MB, trips from 2013-08-29 to 2018-04-30. Candidate identifier: `trip_id`.
- `bigquery-public-data.san_francisco_bikeshare.bikeshare_station_info` (optional context, 472 stations): used only for 2017-2018 trips, if at all.

**Grain test.** Proposed grain: one row per trip, identified by `trip_id`. Query 1 in `sql/01_source_profile.sql` tests it.

| Measure | Expected | Observed |
|---|---|---|
| Source rows | 1,947,417 | 1,947,417 |
| Rows with null `trip_id` | 0 | 0 |
| Groups with repeated `trip_id` | 0 | 0 |

Conclusion: `trip_id` supports one row per trip. Uniqueness does not prove the station fields are reliable, which the next table shows.

**Source evidence that shaped the model** (queries H1-H2 are in `sql/01_station_name_check.sql` and H3-H7 are in `sql/01_station_id_reuse_check.sql`).

| Finding | Evidence | Effect |
|---|---|---|
| No trips between 2016-09 and 2017-05 | Monthly counts: last old month is 2016-08, next is 2017-06 (2,689 trips, starts 2017-06-28) | 2016 has only 8 months; the two periods are not a continuous series |
| Coordinates missing for all 2013-2016 trips | 100% of 983,646 trips have null start latitude; 0% null in 2017-2018 | Maps and location views only possible for 2017-2018 |
| Station IDs are reused | 62 of 311 IDs have more than one name; all 61 IDs present in both periods have more than one name; for example, ID 3 is San Jose Civic Center (2013-2016) and Powell St BART Station (2017-2018) | Station ID alone cannot identify a station |
| Joining to station_info by ID is wrong for older trips | Name agreement: 0 of 761,983 matched trips in 2013-2016; 93.6% (2017) and 95.3% (2018) | Do not join old trips to station_info by ID |
| Rider type moves between fields | 2013-2016 uses `c_subscription_type` (`subscriber_type` = `nan`); 2017-2018 uses `subscriber_type` | One combined `rider_type` is needed |
| P0 top net-flow stations are affected | 9 of the 10 IDs with the largest net flow in P0 Query 12 are among the 62 IDs with multiple names | Those P0 numbers mix different stations and are not used |

## 2. Define the model and predict a history consequence

**Business process.** A completed bike trip.
**Fact table type.** Transaction fact.
**Grain.** One row represents one completed bike trip, identified by `trip_id`.

**One consequential modeling choice.** One trip touches two stations. I use one fact row per trip with the station dimension playing two roles (start station and end station). The alternative is a movement fact with two rows per trip (one departure, one return). The movement fact makes net flow a simple sum, but it counts each trip twice and the row count no longer equals the trip count. With the trip grain, departures and returns come from grouping by the start station key and the end station key, and trips are counted once.

**Diagram.** See [model.svg](model.svg): `fact_trip` with `dim_station` (start and end roles), `dim_date`, and `dim_rider_type`.

**Keys.**
- `trip_id` is a degenerate key in the fact.
- `station_id` is the source identifier. The warehouse key is `station_key` = `station_id | station_name`, because an ID alone can name different stations.
- Station name and coordinates come from the trip rows (coordinates 2017+), not from a join to `station_info` by ID.

**Question trace.** Net imbalance by station and hour: `fact_trip` rows in the 2017+ window; measure = trip count; departures group by `start_station_key` and `start_hour`; returns group by `end_station_key` (hour of the start time, with the return hour as an optional extension); dimensions = `dim_station`, `dim_date`; filter = `source_period = 'from_2017'`; net = departures minus returns.

**Changing attribute and treatment.** What a station ID refers to (the name and place) changes over time. Treatment: each (ID, name) is its own station and names are never overwritten with the latest value (not Type 1). The trip carries the name that applied when it happened, so no date-range join is needed. Names for one ID do not overlap in time in the rows I checked (H2). Date roles: `start_date` for departures and `end_date` for returns. Both are San Francisco local time labeled UTC (commuter peaks at hours 8 and 17), so no time zone conversion is applied.

**Alternative considered.** Key by (ID, source period). It is simpler, but it merges stations that changed within one period, such as ID 21 (Franklin at Maple, then Sequoia Hospital in 2015).

**Predicted effect on the question.** Grouping by ID alone merges different stations, so imbalance for IDs such as 70 and 73 would describe a mix of stations. Behavior to test by P3: compute net imbalance for IDs 70 and 73 grouped by ID versus by `station_key`, and show how the ranking changes.

## 3. Plan the build and its checks

| Layer | Object | Role |
|---|---|---|
| Raw | `francy-seis-732.san_francisco_bikeshare.raw_bikeshare_trips` | Source rows copied as-is, without birth year, gender, zip code, and geography columns |
| Curated | `francy-seis-732.san_francisco_bikeshare.fact_trip` | One row per trip; combined `rider_type`; `station_key`; hour, weekday, month; `source_period`; long-trip flag |
| Serving (P3) | `station_imbalance_by_hour` | Departures, returns, and net by station key and hour, for `from_2017` |

**Run order.** `sql/02_ingest.sql`, then `sql/03_curate.sql`, then `sql/04_acceptance.sql`, then the P3 serving step.

**Field path.** `start_station_id` + `start_station_name` in the source, then Raw (unchanged), then `start_station_key` in Curated (ID and name joined), then departures by key and hour in Serving, then the imbalance view.

**Planned checks.**

| Risk | Check | Expected | Where |
|---|---|---|---|
| Repeated or lost trips change the counts (grain) | `trip_id` unique and counts equal across source, Raw, Curated | 1,947,417 in each; 0 null; 0 repeated | `sql/04_acceptance.sql`, check 1 |
| A station key merges different places (meaning of the result) | Within `from_2017`, one `station_key` maps to one rounded location | 0 keys with more than one location (a small number from GPS jitter would be explained) | `sql/01_source_profile.sql` Query 4, planned (not yet run) |

I also check rider type against an independent source count (`04_acceptance.sql`, check 2).

**Access choice.** Station IDs and names are public and low risk. `member_birth_year`, `member_gender`, and `zip_code` are excluded from Raw and will not reach the output. Intended user: the operations analyst. Steward: me, as owner of the Raw and Curated tables; the source belongs to the dataset provider [TODO: name from the dataset page].

**Largest limitation.** The analysis window has only 10 full months (July 2017 to April 2018) and there are no trips for the nine months before it, so there is no full seasonal cycle and the result is historical.

**First P2 build step.** Run `sql/02_ingest.sql` to build Raw and confirm the row count matches the source.

## 4. Diagnose and revise the plan

**Peer feedback.** [Write what actually happened. If your partner raised no specific changes, say so.]

**Change memo.**
- What feedback changed my plan: [fill in from your partner or instructor.] My own source checks also changed the plan: the station-ID reuse evidence led to the composite station key and the 2017-2018 window.
- What I did not adopt and why: I kept one row per trip instead of a two-row movement fact, to count each trip once.
- Main remaining uncertainty: why IDs were reused when the system changed in 2017 (I suspect the relaunch, but the data does not show it). Also whether the 5-6% of 2017-2018 trips whose names differ from `station_info` are renames or errors.
