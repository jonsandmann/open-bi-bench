-- NASA FIRMS active fires, Portugal, 2024 and 2025, as DuckDB views over the one public file.
-- The rules are the model's Power Query steps: Source comes from the product file (both VIIRS files say VIIRS),
-- VIIRS l/n/h and MODIS 0-100 confidence go on one Low/Nominal/High scale, numbers are fixed four-place decimals,
-- dates are the UTC acquisition date.

CREATE VIEW date AS
SELECT date,
       year(date) AS year,
       'Q' || quarter(date) AS quarter,
       quarter(date) AS quarter_number,
       year(date) || ' Q' || quarter(date) AS year_quarter,
       year(date) * 10 + quarter(date) AS year_quarter_number,
       strftime(date, '%B') AS month,
       strftime(date, '%b') AS month_short,
       month(date) AS month_number,
       strftime(date, '%Y-%m') AS year_month,
       year(date) * 100 + month(date) AS year_month_sort,
       CAST(date_trunc('month', date) AS DATE) AS month_start
FROM (SELECT CAST(d AS DATE) AS date FROM range(DATE '2024-01-01', DATE '2026-01-01', INTERVAL 1 DAY) t(d));

CREATE VIEW fact_detection AS
SELECT
    Source || '|' || acq_date || '|' || acq_time || '|' || latitude || '|' || longitude AS detection_key,
    CAST(acq_date AS DATE) AS acq_date,
    lpad(acq_time, 4, '0') AS acq_time,
    Source AS source,
    satellite,
    Country AS country,
    CAST(nullif(trim(latitude), '') AS DECIMAL(19, 4)) AS latitude,
    CAST(nullif(trim(longitude), '') AS DECIMAL(19, 4)) AS longitude,
    CAST(nullif(trim(frp), '') AS DECIMAL(19, 4)) AS frp,
    confidence,
    CASE WHEN instrument = 'VIIRS' THEN
             CASE confidence WHEN 'h' THEN 'High' WHEN 'n' THEN 'Nominal' WHEN 'l' THEN 'Low' END
         WHEN nullif(trim(confidence), '') IS NULL THEN NULL
         WHEN CAST(confidence AS DOUBLE) >= 80 THEN 'High'
         WHEN CAST(confidence AS DOUBLE) >= 30 THEN 'Nominal'
         ELSE 'Low' END AS confidence_band,
    CASE daynight WHEN 'D' THEN 'Day' WHEN 'N' THEN 'Night' END AS day_night,
    type AS type_code,
    CAST(nullif(trim(brightness), '') AS DECIMAL(19, 4)) AS brightness
FROM read_parquet('${DATA}/detections.parquet');

CREATE VIEW source AS
SELECT * FROM (VALUES ('VIIRS NOAA-20', 'VIIRS', '375 m', 1),
                      ('VIIRS S-NPP', 'VIIRS', '375 m', 2),
                      ('MODIS', 'MODIS', '1 km', 3)) t(source, instrument, pixel, source_sort);

CREATE VIEW satellite AS
SELECT * FROM (VALUES ('N20', 'NOAA-20', 'VIIRS NOAA-20', 1),
                      ('N', 'Suomi NPP', 'VIIRS S-NPP', 2),
                      ('Terra', 'Terra', 'MODIS', 3),
                      ('Aqua', 'Aqua', 'MODIS', 4)) t(satellite, satellite_name, source, satellite_sort);

CREATE VIEW country AS
SELECT DISTINCT Country AS country FROM read_parquet('${DATA}/detections.parquet');

CREATE VIEW confidence_band AS
SELECT * FROM (VALUES ('Low', 1), ('Nominal', 2), ('High', 3)) t(confidence_band, band_sort);

CREATE VIEW day_night AS
SELECT * FROM (VALUES ('Day'), ('Night')) t(day_night);

CREATE VIEW hotspot_type AS
SELECT * FROM (VALUES ('0', 'Presumed vegetation fire'), ('1', 'Active volcano'),
                      ('2', 'Other static land source'), ('3', 'Offshore')) t(type_code, hotspot_type);
