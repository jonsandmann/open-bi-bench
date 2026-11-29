-- Price Paid (HM Land Registry, one monthly update file) as DuckDB views.
-- The file has no header; the columns keep Land Registry's positions (Column1..Column16). The address columns
-- (postcode, PAON, SAON, street, locality: Column4 and Column8..Column11) are not in the published file.

CREATE VIEW fact_sale AS
SELECT
  Column1 AS transaction_id,
  CAST(left(Column3, 10) AS DATE) AS transfer_date,
  CAST(Column2 AS BIGINT) AS price_gbp,
  Column5 AS property_type_code,
  Column7 AS duration_code,
  CASE WHEN Column6 = 'Y' THEN 'New build' ELSE 'Established' END AS build,
  CASE WHEN Column15 = 'A' THEN 'Standard' ELSE 'Additional' END AS category,
  CASE Column16 WHEN 'A' THEN 'Added' WHEN 'C' THEN 'Changed' WHEN 'D' THEN 'Deleted' ELSE 'Other' END AS record_status,
  (Column15 = 'A' AND Column16 <> 'D') AS is_standard_sale,
  Column13 || '|' || Column12 AS location_key
FROM read_parquet('${DATA}/price_paid_monthly.parquet');

CREATE VIEW location AS
SELECT DISTINCT ON (Column13 || '|' || Column12)
  Column13 || '|' || Column12 AS location_key,
  Column12 AS town,
  Column13 AS district,
  Column14 AS county
FROM read_parquet('${DATA}/price_paid_monthly.parquet')
ORDER BY 1;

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
  strftime(d, '%Y-%m') AS year_month,
  year(d) * 100 + month(d) AS year_month_sort,
  CAST(date_trunc('month', d) AS DATE) AS month_start
FROM (SELECT CAST(range AS DATE) AS d FROM range(DATE '1995-01-01', DATE '2027-01-01', INTERVAL 1 DAY));

CREATE VIEW property_type AS
SELECT * FROM (VALUES ('D', 'Detached', 1), ('S', 'Semi-detached', 2), ('T', 'Terraced', 3),
                      ('F', 'Flat or maisonette', 4), ('O', 'Other', 5))
  t(property_type_code, property_type, property_type_sort);

CREATE VIEW duration AS
SELECT * FROM (VALUES ('F', 'Freehold', 1), ('L', 'Leasehold', 2), ('U', 'Unknown', 3))
  t(duration_code, duration, duration_sort);

CREATE VIEW build AS
SELECT * FROM (VALUES ('New build', 1), ('Established', 2)) t(build, build_sort);

CREATE VIEW category AS
SELECT * FROM (VALUES ('Standard', 'A', 1), ('Additional', 'B', 2)) t(category, category_code, category_sort);

CREATE VIEW record_status AS
SELECT * FROM (VALUES ('Added', 1), ('Changed', 2), ('Deleted', 3), ('Other', 4)) t(record_status, record_status_sort);
