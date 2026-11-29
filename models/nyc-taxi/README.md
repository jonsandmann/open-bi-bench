# NYC yellow taxi trips

Every yellow cab trip in New York City from January 2024 to January 2025, as the city's Taxi and Limousine
Commission (TLC) publishes it: when and where each trip started and ended, how far it went, how many passengers, and
what was paid (fare, tip, tolls, taxes and surcharges, total) and how.

## The data

Thirteen monthly Parquet files (`yellow_tripdata_2024-01` to `2025-01`) and TLC's taxi zone lookup
(`taxi_zone_lookup.csv`, 265 zones), byte-identical to TLC's downloads of 25 Nov 2026. The files are combined and kept
by pickup time from 1 January 2024 to the end of 31 January 2025: 44,644,891 trips (a file holds a few stray trips from
neighbouring months; they land in their own month, and none from outside the window are loaded). Missing rate codes
become 99 (Unknown); missing congestion, airport and CBD congestion fees become 0 (the CBD fee starts in January
2025). Money, miles and minutes are decimals with four places.

Downloaded from Hugging Face `jonsandmann/nyc-taxi` at revision `8754684790ac707d190a74aedb2ee5a9886d7600`; every file is checked by sha256 (`data/sources/nyc-taxi.json`).

## Tables

| Table (view) | Key | What it holds | Columns |
|---|---|---|---|
| `date` | date | Calendar, one row per day from 1 January 2023 to 31 December 2026 (whole years around the loaded trips, so year-to-date and prior-year questions see complete years). Weeks start on Monday. | `date`, `year`, `quarter`, `quarter_number`, `year_quarter`, `year_quarter_number`, `month`, `month_short`, `month_number`, `year_month`, `year_month_number`, `day_of_month`, `day_of_week`, `day_of_week_number`, `week_start`, `is_weekend`, `through_last_trip_date` |
| `dropoff_zone` | dropoff_location_id | Taxi zone where the meter was disengaged (dropoff). Role-playing copy of the TLC zone lookup (265 zones), loaded from the shared TaxiZoneLookup query. | `dropoff_location_id`, `dropoff_borough`, `dropoff_zone_name`, `dropoff_service_zone` |
| `payment_type` | payment_type_id | How the passenger paid, per the TLC data dictionary, with a coarser Payment Group for reporting. | `payment_type_id`, `payment_type`, `payment_group` |
| `pickup_zone` | pickup_location_id | Taxi zone where the meter was engaged (pickup). Role-playing copy of the TLC zone lookup (265 zones), loaded from the shared TaxiZoneLookup query. | `pickup_location_id`, `pickup_borough`, `pickup_zone_name`, `pickup_service_zone` |
| `rate_code` | rate_code_id | Final rate code in effect at the end of the trip, per the TLC data dictionary. | `rate_code_id`, `rate_code`, `fare_basis` |
| `time_of_day` | hour | Hour-of-day dimension (24 rows) with day parts that match how taxi demand moves through the day. | `hour`, `hour_label`, `day_part`, `day_part_number` |
| `trips` | none | Fact table: one row per yellow taxi trip reported by a TPEP provider to the NYC Taxi & Limousine Commission. Grain: trip. Analysis goes through the metrics below and the conformed dimensions. | `pickup_date`, `pickup_hour`, `pickup_location_id`, `dropoff_location_id`, `vendor_id`, `rate_code_id`, `payment_type_id`, `passenger_count`, `trip_miles`, `trip_minutes`, `fare_amount`, `extra_amount`, `mta_tax`, `tip_amount`, `tolls_amount`, `improvement_surcharge`, `total_amount`, `congestion_surcharge`, `airport_fee`, `cbd_congestion_fee` |
| `vendor` | vendor_id | TPEP provider (technology vendor) that supplied the trip record, per the TLC data dictionary. | `vendor_id`, `vendor` |

Relationships (many to one): `trips.pickup_date` to `date.date`; `trips.pickup_hour` to `time_of_day.hour`; `trips.pickup_location_id` to `pickup_zone.pickup_location_id`; `trips.dropoff_location_id` to `dropoff_zone.dropoff_location_id`; `trips.vendor_id` to `vendor.vendor_id`; `trips.rate_code_id` to `rate_code.rate_code_id`; `trips.payment_type_id` to `payment_type.payment_type_id`.

The vendor, payment type and rate code lists come from TLC's data dictionary (March 2025) and are written
into `views.sql`, as are the hours of the day with their day parts and the daily calendar (2023 to 2026). The two zone
tables are the same lookup read twice, once for pickups and once for drop-offs. The trips view reads about 750 MB of
Parquet; whole-table questions take a few seconds.

## Metrics

Each is plain SQL over the tables above (`table.column`), in OSI's portable SQL.

| Metric | SQL | What it means |
|---|---|---|
| `trips` | `NULLIF(COUNT(*), 0)` | Number of trips. The base count every other trip metric builds on. |
| `passengers` | `SUM(trips.passenger_count)` | Passengers reported by the driver. Trips with no passenger count (mostly Flex Fare) add nothing. |
| `avg_passengers_per_trip` | `SUM(trips.passenger_count) / NULLIF(COUNT(*) FILTER (WHERE trips.passenger_count IS NOT NULL), 0)` | Average passengers per trip, over trips that report a passenger count. |
| `trips_per_day` | `NULLIF(COUNT(*), 0) / NULLIF(COUNT(DISTINCT trips.pickup_date), 0)` | Average trips per calendar day that has trips in the rows asked about. |
| `total_miles` | `SUM(trips.trip_miles)` | Total metered distance in miles. |
| `avg_miles_per_trip` | `SUM(trips.trip_miles) / NULLIF(COUNT(*), 0)` | Average metered distance per trip, in miles. |
| `trip_hours` | `SUM(trips.trip_minutes) / 60` | Total time with the meter engaged, in hours. |
| `avg_trip_minutes` | `SUM(trips.trip_minutes) / NULLIF(COUNT(*), 0)` | Average time with the meter engaged per trip, in minutes. |
| `avg_speed_mph` | `(SUM(trips.trip_miles) FILTER (WHERE trips.trip_miles >= 0.1 AND trips.trip_miles <= 200 AND trips.trip_minutes >= 1 AND trips.trip_minutes <= 300) * 60) / NULLIF(SUM(trips.trip_minutes) FILTER (WHERE trips.trip_miles >= 0.1 AND trips.trip_miles <= 200 AND trips.trip_minutes >= 1 AND trips.trip_minutes <= 300), 0)` | Distance-weighted average speed in miles per hour, over plausible trips only (0.1 to 200 miles, 1 to 300 minutes) so meter errors do not distort it. |
| `fare_revenue` | `SUM(trips.fare_amount)` | Time-and-distance fare calculated by the meter, before extras, taxes, tolls and tips. |
| `tips` | `SUM(trips.tip_amount)` | Tips recorded on the trip. Only card tips are recorded; cash tips are not in the data. |
| `tolls` | `SUM(trips.tolls_amount)` | Bridge and tunnel tolls paid on the trip. |
| `taxes_and_surcharges` | `COALESCE(SUM(trips.extra_amount), 0) + COALESCE(SUM(trips.mta_tax), 0) + COALESCE(SUM(trips.improvement_surcharge), 0) + SUM(trips.congestion_surcharge) + SUM(trips.airport_fee) + SUM(trips.cbd_congestion_fee)` | Extras, MTA tax, improvement surcharge, NYS congestion surcharge, airport fee and the MTA congestion relief zone (CBD) fee. |
| `cbd_congestion_fees` | `SUM(trips.cbd_congestion_fee)` | MTA congestion relief zone (CBD) fees, charged from 5 January 2025. |
| `total_revenue` | `SUM(trips.total_amount)` | Total charged to passengers: fare, extras, taxes, surcharges, tolls and recorded tips. Excludes cash tips. Refunds and voids appear as negative amounts. |
| `avg_fare_per_trip` | `SUM(trips.fare_amount) / NULLIF(COUNT(*), 0)` | Average metered fare per trip. |
| `avg_revenue_per_trip` | `SUM(trips.total_amount) / NULLIF(COUNT(*), 0)` | Average total charged per trip. |
| `fare_per_mile` | `SUM(trips.fare_amount) / NULLIF(SUM(trips.trip_miles), 0)` | Metered fare per metered mile. |
| `card_trips` | `NULLIF(COUNT(*) FILTER (WHERE trips.payment_type_id = 1), 0)` | Trips paid by credit card, the only payment type with recorded tips. |
| `card_payment_pct` | `NULLIF(COUNT(*) FILTER (WHERE trips.payment_type_id = 1), 0) / NULLIF(COUNT(*), 0)` | Share of trips paid by credit card. |
| `card_tips` | `SUM(trips.tip_amount) FILTER (WHERE trips.payment_type_id = 1)` | Tips on credit card trips. |
| `card_tip_rate_pct` | `SUM(trips.tip_amount) FILTER (WHERE trips.payment_type_id = 1) / NULLIF(SUM(trips.fare_amount) FILTER (WHERE trips.payment_type_id = 1), 0)` | Card tips as a share of the metered fare on card trips: the usual way to read tipping, since cash tips are not recorded. |
| `avg_tip_per_card_trip` | `SUM(trips.tip_amount) FILTER (WHERE trips.payment_type_id = 1) / NULLIF(COUNT(*) FILTER (WHERE trips.payment_type_id = 1), 0)` | Average tip per credit card trip. |
| `airport_pickups` | `NULLIF(COUNT(*) FILTER (WHERE trips.pickup_location_id IN (1, 132, 138)), 0)` | Trips picked up at JFK, LaGuardia or Newark airport (taxi zones 132, 138 and 1). |
| `airport_pickup_pct` | `NULLIF(COUNT(*) FILTER (WHERE trips.pickup_location_id IN (1, 132, 138)), 0) / NULLIF(COUNT(*), 0)` | Share of trips picked up at an airport. |
| `cbd_zone_trips` | `NULLIF(COUNT(*) FILTER (WHERE trips.cbd_congestion_fee > 0), 0)` | Trips charged the Manhattan congestion relief zone (CBD) fee. |
| `cbd_zone_trip_pct` | `NULLIF(COUNT(*) FILTER (WHERE trips.cbd_congestion_fee > 0), 0) / NULLIF(COUNT(*), 0)` | Share of trips charged the congestion relief zone (CBD) fee. |

## What OSI can't express here

OSI metrics are plain aggregates over the rows a query asks about. These measures of the original model
compare a period with another one (year to date, the year before) or read the whole table whatever the question asks,
which an OSI metric cannot do, so they are left out. A question that needs one is answered in SQL directly (the
tasks' gold SQL shows how: two filtered sums over the two date spans).

- **Last Trip Date** (the last pickup date in the whole table): reads every row whatever the question filters. The `date.through_last_trip_date` column holds the same cutoff as a plain yes/no per day.
- **Trips YTD** and **Total Revenue YTD** (1 January to the selected date): need a running total over dates.
- **Trips PY**, **Trips PY YTD**, **Total Revenue PY**, **Total Revenue PY YTD** and **Avg Fare per Trip PY** (the same dates a year earlier, stopping at the last loaded pickup): OSI has no way to shift the dates a metric is evaluated over.
- **Trips YoY**, **Trips YoY %**, **Trips YTD YoY %**, **Total Revenue YoY**, **Total Revenue YoY %**, **Total Revenue YTD YoY %** and **Avg Fare per Trip YoY %**: built on the prior-year and year-to-date measures above.
- Small differences kept in the metrics: a count over no rows is written `NULLIF(COUNT(...), 0)`, so it gives blank rather than 0, as the original model does.

## Data licence

NYC Open Data: no restrictions on use (NYC Administrative Code 23-502(d)); the City asks that you name the source (NYC Taxi and Limousine Commission, TLC Trip Record Data) and its version. Subject to the NYC.gov terms of use, which disclaim any warranty of accuracy. (https://nycadmincode.readthedocs.io/t23/c05/index.html)
