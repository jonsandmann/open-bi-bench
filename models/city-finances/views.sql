-- City Finances: the model's tables as DuckDB views over the public Hugging Face file city_finances.parquet
-- (one row per city x fiscal year x figure, values in USD millions). Mirrors the model's prep: values become whole
-- dollars (round(value x 1,000,000)); Year Position is Latest for the city's newest fiscal year, Prior for that
-- report's comparative column; City is "City, ST"; one City Group per city (Seattle, on both lists, is a Top 50 US city).

CREATE VIEW fact_figure AS
WITH f AS (SELECT * FROM '${DATA}/city_finances.parquet'),
latest AS (SELECT fips_place, max(fiscal_year) AS fy FROM f GROUP BY 1)
SELECT f.row_id,
       f.fips_place AS city_key,
       CAST(f.fiscal_year_end AS DATE) AS fiscal_year_end,
       CASE WHEN f.fiscal_year = l.fy THEN 'Latest' ELSE 'Prior' END AS year_position,
       f.figure_id,
       f.fips_place || '|' || f.fiscal_year AS report_key,
       f.source_label,
       CAST(round(f.value * 1000000) AS DECIMAL(18,0)) AS value_usd,
       f.page,
       f.extraction_method,
       CASE f.checked WHEN 'pass' THEN 1 ELSE 0 END AS hand_checked
FROM f JOIN latest l USING (fips_place);

-- Every city the data covers, plus the attempted cities whose reports are not in the public data (In Data false).
-- City Group: the Washington cities near Bellevue other than Seattle, and the ten "next 20" cities added in the
-- release's run 5, are listed by Census FIPS place code; every other city is one of the 50 largest US cities.
CREATE VIEW city AS
WITH f AS (SELECT * FROM '${DATA}/city_finances.parquet'),
in_data AS (
  SELECT fips_place, any_value(city) AS city, any_value(state) AS state, any_value(population) AS population,
         bool_and(table_sums_ok) AS sums_ok
  FROM f GROUP BY 1),
not_in_data (fips_place, city, state, population) AS (VALUES
  ('3651000', 'New York', 'NY', 8478072),
  ('4260000', 'Philadelphia', 'PA', 1573916),
  ('1836003', 'Indianapolis', 'IN', 900896),
  ('3137000', 'Omaha', 'NE', 489265),
  ('1245000', 'Miami', 'FL', 487014),
  ('5335415', 'Kent', 'WA', 136588),
  ('5322640', 'Everett', 'WA', 113011),
  ('5307380', 'Bothell', 'WA', 51770)),
wa_near_bellevue (fips_place) AS (VALUES
  ('5367000'), ('5370000'), ('5305210'), ('5335415'), ('5322640'), ('5357745'), ('5335940'), ('5357535'), ('5307380')),
next_20 (fips_place) AS (VALUES
  ('2079000'), ('3916000'), ('2255000'), ('0602000'), ('1253000'), ('0675000'), ('0662000'), ('0636770'), ('4817000'),
  ('0669000')),
everyone AS (
  SELECT fips_place, city, state, population, true AS in_data, sums_ok FROM in_data
  UNION ALL
  SELECT fips_place, city, state, population, false, false FROM not_in_data)
SELECT fips_place AS city_key,
       city || ', ' || state AS city,
       state,
       CAST(population AS BIGINT) AS population,
       CASE WHEN fips_place IN (SELECT fips_place FROM wa_near_bellevue) THEN 'Washington near Bellevue'
            WHEN fips_place IN (SELECT fips_place FROM next_20) THEN 'Next 20 US city'
            ELSE 'Top 50 US city' END AS city_group,
       in_data,
       coalesce(sums_ok, false) AS table_sums_ok
FROM everyone;

-- The 43 figures the reader takes from each report, in statement order (the model's static table).
CREATE VIEW figure AS
SELECT * FROM (VALUES
  ('rev_total', 'Total revenues', 'Revenues', 'Total', 1),
  ('rev_charges_for_services', 'Charges for services', 'Revenues', 'Program revenues', 2),
  ('rev_operating_grants', 'Operating grants and contributions', 'Revenues', 'Program revenues', 3),
  ('rev_capital_grants', 'Capital grants and contributions', 'Revenues', 'Program revenues', 4),
  ('rev_property_tax', 'Property tax', 'Revenues', 'General revenues: taxes', 5),
  ('rev_sales_tax', 'Sales tax', 'Revenues', 'General revenues: taxes', 6),
  ('rev_utility_tax', 'Utility tax', 'Revenues', 'General revenues: taxes', 7),
  ('rev_excise_tax', 'Excise tax', 'Revenues', 'General revenues: taxes', 8),
  ('rev_business_tax', 'Business tax', 'Revenues', 'General revenues: taxes', 9),
  ('rev_other_tax', 'Other taxes', 'Revenues', 'General revenues: taxes', 10),
  ('rev_investment_earnings', 'Investment earnings', 'Revenues', 'General revenues: other', 11),
  ('rev_miscellaneous', 'Miscellaneous revenue', 'Revenues', 'General revenues: other', 12),
  ('rev_other', 'Other revenue line (label in Source Label)', 'Revenues', 'Unplaced line', 13),
  ('rev_governmental_total', 'Governmental activities revenues', 'Revenues', 'By activity type', 14),
  ('rev_business_type_total', 'Business-type activities revenues', 'Revenues', 'By activity type', 15),
  ('exp_total', 'Total expenses', 'Expenses', 'Total', 16),
  ('exp_general_government', 'General government', 'Expenses', 'Governmental functions', 17),
  ('exp_judicial', 'Judicial', 'Expenses', 'Governmental functions', 18),
  ('exp_public_safety', 'Public safety', 'Expenses', 'Governmental functions', 19),
  ('exp_transportation', 'Transportation and public works', 'Expenses', 'Governmental functions', 20),
  ('exp_social_services', 'Health and social services', 'Expenses', 'Governmental functions', 21),
  ('exp_natural_economic_environment', 'Economic and community development', 'Expenses', 'Governmental functions', 22),
  ('exp_culture_recreation', 'Culture and recreation', 'Expenses', 'Governmental functions', 23),
  ('exp_physical_environment', 'Physical environment', 'Expenses', 'Governmental functions', 24),
  ('exp_utilities', 'Utilities', 'Expenses', 'Governmental functions', 25),
  ('exp_interest_on_debt', 'Interest on long-term debt', 'Expenses', 'Governmental functions', 26),
  ('exp_water_sewer', 'Water and sewer', 'Expenses', 'Business-type functions', 27),
  ('exp_surface_water', 'Surface and storm water', 'Expenses', 'Business-type functions', 28),
  ('exp_solid_waste', 'Solid waste', 'Expenses', 'Business-type functions', 29),
  ('exp_other', 'Other expense line (label in Source Label)', 'Expenses', 'Unplaced line', 30),
  ('exp_governmental_total', 'Governmental activities expenses', 'Expenses', 'By activity type', 31),
  ('exp_business_type_total', 'Business-type activities expenses', 'Expenses', 'By activity type', 32),
  ('np_total', 'Total net position', 'Net position', 'Total', 33),
  ('np_net_investment_in_capital_assets', 'Net investment in capital assets', 'Net position', 'Components', 34),
  ('np_restricted', 'Restricted', 'Net position', 'Components', 35),
  ('np_unrestricted', 'Unrestricted', 'Net position', 'Components', 36),
  ('np_other', 'Other net position line', 'Net position', 'Unplaced line', 37),
  ('np_governmental', 'Governmental activities net position', 'Net position', 'By activity type', 38),
  ('np_business_type', 'Business-type activities net position', 'Net position', 'By activity type', 39),
  ('total_assets', 'Total assets', 'Net position', 'Balance', 40),
  ('total_liabilities', 'Total liabilities', 'Net position', 'Balance', 41),
  ('net_pension_liability', 'Net pension liability', 'Basic statements', 'Liability', 42),
  ('general_fund_balance', 'General fund balance', 'Basic statements', 'Fund balance', 43)
) AS t(figure_id, figure_label, statement, section, figure_order);

-- One row per city and fiscal year: the report PDF the figures came from.
CREATE VIEW report AS
SELECT fips_place || '|' || fiscal_year AS report_key,
       CAST(min(fiscal_year_end) AS DATE) AS report_fiscal_year_end,
       min(source_pdf_url) AS source_pdf
FROM '${DATA}/city_finances.parquet'
GROUP BY fips_place, fiscal_year;

CREATE VIEW year_position AS
SELECT * FROM (VALUES ('Latest'), ('Prior')) AS t(year_position);

-- Fiscal-year-end calendar, one row per day from 1 January 2023 to 31 December 2025. Year is the fiscal year (the
-- calendar year the fiscal year ends in).
CREATE VIEW fiscal_year_end AS
WITH d AS (SELECT CAST(x AS DATE) AS date FROM range(DATE '2023-01-01', DATE '2026-01-01', INTERVAL 1 DAY) t(x))
SELECT date,
       CAST(year(date) AS BIGINT) AS year,
       'Q' || quarter(date) AS quarter,
       CAST(quarter(date) AS BIGINT) AS quarter_number,
       year(date) || ' Q' || quarter(date) AS year_quarter,
       CAST(year(date) * 10 + quarter(date) AS BIGINT) AS year_quarter_number,
       strftime(date, '%B') AS month,
       strftime(date, '%b') AS month_short,
       CAST(month(date) AS BIGINT) AS month_number,
       strftime(date, '%Y-%m') AS year_month,
       CAST(year(date) * 100 + month(date) AS BIGINT) AS year_month_sort,
       CAST(date_trunc('month', date) AS DATE) AS month_start
FROM d;
