-- NYC yellow taxi trips: the model's eight tables as DuckDB views over TLC's monthly Parquet files and zone lookup.

-- One row per trip. The 13 monthly files (January 2024 to January 2025) are combined and then kept by pickup time,
-- 1 Jan 2024 00:00 up to (not including) 1 Feb 2025, so the few stray trips a file holds from a neighbouring month land
-- in their own month and none from outside the window are loaded. Missing rate codes become 99 (Unknown, per TLC's
-- data dictionary); missing congestion, airport and CBD fees become 0 (the CBD fee starts in January 2025). Money,
-- miles and minutes are fixed decimals with four places.
CREATE VIEW trips AS
SELECT
    CAST(tpep_pickup_datetime AS DATE) AS pickup_date,
    CAST(hour(tpep_pickup_datetime) AS BIGINT) AS pickup_hour,
    CAST(pulocationid AS BIGINT) AS pickup_location_id,
    CAST(dolocationid AS BIGINT) AS dropoff_location_id,
    CAST(vendorid AS BIGINT) AS vendor_id,
    CAST(coalesce(ratecodeid, 99) AS BIGINT) AS rate_code_id,
    CAST(payment_type AS BIGINT) AS payment_type_id,
    CAST(passenger_count AS BIGINT) AS passenger_count,
    CAST(round(trip_distance, 4) AS DECIMAL(18, 4)) AS trip_miles,
    CAST(round(epoch(tpep_dropoff_datetime - tpep_pickup_datetime) / 60, 2) AS DECIMAL(18, 4)) AS trip_minutes,
    CAST(round(fare_amount, 4) AS DECIMAL(18, 4)) AS fare_amount,
    CAST(round(extra, 4) AS DECIMAL(18, 4)) AS extra_amount,
    CAST(round(mta_tax, 4) AS DECIMAL(18, 4)) AS mta_tax,
    CAST(round(tip_amount, 4) AS DECIMAL(18, 4)) AS tip_amount,
    CAST(round(tolls_amount, 4) AS DECIMAL(18, 4)) AS tolls_amount,
    CAST(round(improvement_surcharge, 4) AS DECIMAL(18, 4)) AS improvement_surcharge,
    CAST(round(total_amount, 4) AS DECIMAL(18, 4)) AS total_amount,
    CAST(round(coalesce(congestion_surcharge, 0), 4) AS DECIMAL(18, 4)) AS congestion_surcharge,
    CAST(round(coalesce(airport_fee, 0), 4) AS DECIMAL(18, 4)) AS airport_fee,
    CAST(round(coalesce(cbd_congestion_fee, 0), 4) AS DECIMAL(18, 4)) AS cbd_congestion_fee
FROM read_parquet('${DATA}/yellow_tripdata_*.parquet', union_by_name = true)
WHERE tpep_pickup_datetime >= TIMESTAMP '2024-01-01' AND tpep_pickup_datetime < TIMESTAMP '2025-02-01';

-- TLC's 265 taxi zones, once as the pickup zone and once as the drop-off zone.
CREATE VIEW pickup_zone AS
SELECT CAST(LocationID AS BIGINT) AS pickup_location_id, Borough AS pickup_borough, Zone AS pickup_zone_name,
       service_zone AS pickup_service_zone
FROM read_csv('${DATA}/taxi_zone_lookup.csv', header = true, all_varchar = true);

CREATE VIEW dropoff_zone AS
SELECT CAST(LocationID AS BIGINT) AS dropoff_location_id, Borough AS dropoff_borough, Zone AS dropoff_zone_name,
       service_zone AS dropoff_service_zone
FROM read_csv('${DATA}/taxi_zone_lookup.csv', header = true, all_varchar = true);

-- Codes from the TLC yellow taxi data dictionary (March 2025).
CREATE VIEW vendor AS
SELECT * FROM (VALUES (1, 'Creative Mobile Technologies'), (2, 'Curb Mobility'), (6, 'Myle Technologies'), (7, 'Helix'))
    AS t(vendor_id, vendor);

CREATE VIEW payment_type AS
SELECT * FROM (VALUES
    (0, 'Flex Fare', 'Flex Fare'), (1, 'Credit Card', 'Card'), (2, 'Cash', 'Cash'), (3, 'No Charge', 'Not Collected'),
    (4, 'Dispute', 'Not Collected'), (5, 'Unknown', 'Unknown'), (6, 'Voided', 'Not Collected')
) AS t(payment_type_id, payment_type, payment_group);

CREATE VIEW rate_code AS
SELECT * FROM (VALUES
    (1, 'Standard', 'Metered'), (2, 'JFK', 'Flat or negotiated'), (3, 'Newark', 'Flat or negotiated'),
    (4, 'Nassau or Westchester', 'Metered'), (5, 'Negotiated', 'Flat or negotiated'),
    (6, 'Group Ride', 'Flat or negotiated'), (99, 'Unknown', 'Unknown')
) AS t(rate_code_id, rate_code, fare_basis);

-- The pickup hour, 0 to 23, with its part of the day: 0-5 Overnight, 6-9 Morning Rush, 10-15 Midday,
-- 16-19 Evening Rush, 20-23 Night.
CREATE VIEW time_of_day AS
SELECT hour, lpad(CAST(hour AS VARCHAR), 2, '0') || ':00' AS hour_label,
       ['Overnight', 'Morning Rush', 'Midday', 'Evening Rush', 'Night'][day_part_number] AS day_part,
       day_part_number
FROM (SELECT hour, CASE WHEN hour < 6 THEN 1 WHEN hour < 10 THEN 2 WHEN hour < 16 THEN 3 WHEN hour < 20 THEN 4 ELSE 5 END
             AS day_part_number
      FROM (SELECT CAST(unnest(range(24)) AS BIGINT) AS hour));

-- One row per day, 1 January 2023 to 31 December 2026 (whole years around the loaded trips). Weeks start on Monday.
-- through_last_trip_date is true up to the last pickup date in trips (31 January 2025).
CREATE VIEW date AS
SELECT
    d AS date,
    year(d) AS year,
    'Q' || quarter(d) AS quarter,
    quarter(d) AS quarter_number,
    year(d) || ' Q' || quarter(d) AS year_quarter,
    year(d) * 10 + quarter(d) AS year_quarter_number,
    strftime(d, '%B') AS month,
    strftime(d, '%b') AS month_short,
    month(d) AS month_number,
    strftime(d, '%b %Y') AS year_month,
    year(d) * 100 + month(d) AS year_month_number,
    day(d) AS day_of_month,
    strftime(d, '%A') AS day_of_week,
    isodow(d) AS day_of_week_number,
    CAST(d - CAST(isodow(d) - 1 AS INTEGER) AS DATE) AS week_start,
    isodow(d) >= 6 AS is_weekend,
    d <= (SELECT max(pickup_date) FROM trips) AS through_last_trip_date
FROM (SELECT CAST(unnest(generate_series(DATE '2023-01-01', DATE '2026-12-31', INTERVAL 1 DAY)) AS DATE) AS d);
