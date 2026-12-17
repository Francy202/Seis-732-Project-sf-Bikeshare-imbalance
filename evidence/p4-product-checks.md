# P4 Product Checks

Aggregate results only. Queries are in `sql/08_product_tables.sql`. Full explanation is in `README.md`.

## Product

Looker Studio dashboard with 3 pages, built on BigQuery tables in project `francy-seis-732`, dataset `san_francisco_bikeshare`. Link: https://datastudio.google.com/reporting/c004787d-18d7-4f82-9544-b352dd9f39cd

| Page | Table it reads |
|---|---|
| 1. Station imbalance | `product_station_totals` |
| 2. One station by hour | `station_imbalance_by_hour` |
| 3. Demand by hour, rider type and weekday | `product_trips_by_hour_rider`, `product_trips_by_month_weekday` |

## Total check

Each product table adds up to the same 963,771 trips as the Curated window. Result: PASS.

## Result on the dashboard

San Francisco Caltrain (Townsend St at 4th St): 22,275 departures, 30,160 returns, net -7,885. It is the biggest imbalance and it fills up. Bancroft Way at College Ave: 6,765 departures, 2,192 returns, net +4,573. It runs low. At Caltrain hour 17: 2,160 departures, 8,679 returns, net -6,519.

## Access

The dashboard is shared as Viewer with john.chandler@gmail.com. No passwords, keys or credentials are in the repository.

## Limits

Only about ten months of trips (2017-06-28 to 2018-04-30). The data counts trips, not people who wanted a bike and found none. The tables are rebuilt by hand, not on a schedule. The monthly table is built and checked, but months are not charted.
