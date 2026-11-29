-- EIA electricity retail sales: the model's four tables as DuckDB views over EIA's sales_revenue.xlsx.
-- Needs DuckDB's excel extension (INSTALL downloads it once; after that it loads offline).
INSTALL excel;
LOAD excel;

-- Sheet Monthly-States only (the other sheets are territories, year-to-date and US totals, which would double-count).
-- Rows 1-3 are banners and units; the notes row at the bottom has text in the Year column and is dropped.
-- Each sector is four columns (revenue in thousand dollars, sales in MWh, customers, price); the price column is not
-- loaded (price is recomputed from the sums) and neither is TOTAL (the sum of the four sectors).
CREATE VIEW fact_retail_sales AS
WITH sheet AS (
    SELECT * FROM read_xlsx('${DATA}/sales_revenue.xlsx', sheet = 'Monthly-States', header = false,
                            all_varchar = true, range = 'A4:X20000')
    WHERE regexp_matches(A, '^[0-9]+$')
),
stacked AS (
    SELECT A, B, C, D, 'Residential' AS sector, E AS rev, F AS mwh, G AS cust FROM sheet
    UNION ALL SELECT A, B, C, D, 'Commercial', I, J, K FROM sheet
    UNION ALL SELECT A, B, C, D, 'Industrial', M, N, O FROM sheet
    UNION ALL SELECT A, B, C, D, 'Transportation', Q, R, S FROM sheet
)
SELECT
    make_date(CAST(A AS INTEGER), CAST(B AS INTEGER), 1) AS date,
    C AS state_code,
    sector,
    D AS data_status,
    CAST(CAST(rev AS DECIMAL(38, 10)) * 1000 AS DECIMAL(38, 4)) AS revenue_amount_usd,
    CAST(CAST(mwh AS DECIMAL(38, 10)) * 1000 AS DECIMAL(38, 4)) AS sales_amount_kwh,
    CAST(CAST(cust AS DOUBLE) AS BIGINT) AS customer_count
FROM stacked;

-- One row per day, 1 January 2010 (the file's first month) to 31 December 2026 (the snapshot's year).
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
FROM (SELECT CAST(unnest(generate_series(DATE '2010-01-01', DATE '2026-12-31', INTERVAL 1 DAY)) AS DATE) AS d);

CREATE VIEW sector AS
SELECT * FROM (VALUES ('Residential', 1), ('Commercial', 2), ('Industrial', 3), ('Transportation', 4))
    AS t(sector, sector_sort);

-- The 50 states and DC with US Census Bureau regions and divisions (a static list; DC is South / South Atlantic).
CREATE VIEW state AS
SELECT * FROM (VALUES
    ('AK', 'Alaska', 'West', 'Pacific'),
    ('AL', 'Alabama', 'South', 'East South Central'),
    ('AR', 'Arkansas', 'South', 'West South Central'),
    ('AZ', 'Arizona', 'West', 'Mountain'),
    ('CA', 'California', 'West', 'Pacific'),
    ('CO', 'Colorado', 'West', 'Mountain'),
    ('CT', 'Connecticut', 'Northeast', 'New England'),
    ('DC', 'District of Columbia', 'South', 'South Atlantic'),
    ('DE', 'Delaware', 'South', 'South Atlantic'),
    ('FL', 'Florida', 'South', 'South Atlantic'),
    ('GA', 'Georgia', 'South', 'South Atlantic'),
    ('HI', 'Hawaii', 'West', 'Pacific'),
    ('IA', 'Iowa', 'Midwest', 'West North Central'),
    ('ID', 'Idaho', 'West', 'Mountain'),
    ('IL', 'Illinois', 'Midwest', 'East North Central'),
    ('IN', 'Indiana', 'Midwest', 'East North Central'),
    ('KS', 'Kansas', 'Midwest', 'West North Central'),
    ('KY', 'Kentucky', 'South', 'East South Central'),
    ('LA', 'Louisiana', 'South', 'West South Central'),
    ('MA', 'Massachusetts', 'Northeast', 'New England'),
    ('MD', 'Maryland', 'South', 'South Atlantic'),
    ('ME', 'Maine', 'Northeast', 'New England'),
    ('MI', 'Michigan', 'Midwest', 'East North Central'),
    ('MN', 'Minnesota', 'Midwest', 'West North Central'),
    ('MO', 'Missouri', 'Midwest', 'West North Central'),
    ('MS', 'Mississippi', 'South', 'East South Central'),
    ('MT', 'Montana', 'West', 'Mountain'),
    ('NC', 'North Carolina', 'South', 'South Atlantic'),
    ('ND', 'North Dakota', 'Midwest', 'West North Central'),
    ('NE', 'Nebraska', 'Midwest', 'West North Central'),
    ('NH', 'New Hampshire', 'Northeast', 'New England'),
    ('NJ', 'New Jersey', 'Northeast', 'Middle Atlantic'),
    ('NM', 'New Mexico', 'West', 'Mountain'),
    ('NV', 'Nevada', 'West', 'Mountain'),
    ('NY', 'New York', 'Northeast', 'Middle Atlantic'),
    ('OH', 'Ohio', 'Midwest', 'East North Central'),
    ('OK', 'Oklahoma', 'South', 'West South Central'),
    ('OR', 'Oregon', 'West', 'Pacific'),
    ('PA', 'Pennsylvania', 'Northeast', 'Middle Atlantic'),
    ('RI', 'Rhode Island', 'Northeast', 'New England'),
    ('SC', 'South Carolina', 'South', 'South Atlantic'),
    ('SD', 'South Dakota', 'Midwest', 'West North Central'),
    ('TN', 'Tennessee', 'South', 'East South Central'),
    ('TX', 'Texas', 'South', 'West South Central'),
    ('UT', 'Utah', 'West', 'Mountain'),
    ('VA', 'Virginia', 'South', 'South Atlantic'),
    ('VT', 'Vermont', 'Northeast', 'New England'),
    ('WA', 'Washington', 'West', 'Pacific'),
    ('WI', 'Wisconsin', 'Midwest', 'East North Central'),
    ('WV', 'West Virginia', 'South', 'South Atlantic'),
    ('WY', 'Wyoming', 'West', 'Mountain')
) AS t(state_code, state_name, census_region, census_division);
