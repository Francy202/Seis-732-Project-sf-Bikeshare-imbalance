# P3 Serving Results

Aggregate results only. Queries are in `sql/05_serve.sql`, `sql/06_serving_check.sql` and `sql/07_change_test.sql`. Full explanation is in `docs/p3-serving.md`.

## Serving table

`station_imbalance_by_hour` has one row per station key and hour of day (0 to 23). It has 6,855 rows. The window is 2017-06-28 to 2018-04-30 (963,771 trips).

## Balance check

Total departures are 963,771 and total returns are 963,771. They must be equal because every trip has one start and one end. Result: PASS.

## Trace check (Caltrain, hour 17)

Station 30, San Francisco Caltrain (Townsend St at 4th St), hour 17: 2,160 departures, 8,679 returns, net -6,519. The Serving row matches a recount from Curated (`fact_trip`). Result: PASS.

## Rerun check

The table fingerprint was identical after rerunning the build: -7662833158209547130. Result: PASS. The build is repeatable.

## Change test

Run on separate test tables (names end in `_test`), not on the real tables. The input was changed, the Serving numbers changed, then the input was restored and the original numbers came back. Result: PASS.
