-- City spending: the model's tables as DuckDB views over the Hugging Face file payments.parquet
-- (jonsandmann/city-vendor-payments: eight cities' open checkbooks, 3,558,279 payment lines).
-- Rules carried over from the original model's prep:
-- - amount is cast to decimal(18,2), so sums are exact to the cent;
-- - a line is vendor spending (vendor_spend = 1) when its function is not benefits_debt_nondept, it has a payee, and
--   the payee is not on the pass-through list below (banks, trusts, pension and health plans, payroll, treasurers,
--   other governments);
-- - department is the published department, trimmed, or (blank);
-- - payees whose names the publisher's data named a possible individual are redacted in the public file: they all
--   share the one payee REDACTED_POSSIBLE_INDIVIDUAL (211,631 lines).
-- Atlanta is not in the public file (no stated licence), so the city table lists the eight cities the file holds.

CREATE VIEW vendor AS
WITH names AS (SELECT DISTINCT vendor_norm FROM '${DATA}/payments.parquet' WHERE vendor_norm IS NOT NULL),
keyed AS (
    SELECT CAST(row_number() OVER (ORDER BY vendor_norm) AS BIGINT) AS vendor_key, vendor_norm AS vendor,
           regexp_matches(vendor_norm, '\bBANK\b|BANCORP|\bTRUST\b|PENSION|RETIREMENT|ANNUITY|BLUE CROSS|BLUE SHIELD|KAISER|DELTA DENTAL|PAYROLL|TREASURER|BOARD OF EDUCATION|PUBLIC PWR AUTH|INTERNAL REVENUE|CREDIT UNION|\bFCU\b|INSURANCE|HEALTH PLAN|AETNA|CIGNA|UNITEDHEALTH|HUMANA|DEFERRED COMP|STATE OF |COUNTY OF |COUNTY TREASURER|DEPARTMENT OF FINANCE') AS pass_through
    FROM names
    UNION ALL SELECT 0, '(no payee)', false
),
paid AS (
    SELECT p.vendor_norm, count(DISTINCT p.city_slug) AS cities
    FROM '${DATA}/payments.parquet' p JOIN keyed k ON k.vendor = p.vendor_norm
    WHERE p.function <> 'benefits_debt_nondept' AND NOT k.pass_through
    GROUP BY 1
)
SELECT k.vendor_key, k.vendor, k.pass_through, CAST(coalesce(paid.cities, 0) AS BIGINT) AS cities_paid
FROM keyed k LEFT JOIN paid ON paid.vendor_norm = k.vendor AND k.vendor_key <> 0;

CREATE VIEW department AS
SELECT CAST(row_number() OVER (ORDER BY city_slug, d) AS BIGINT) AS department_key, d AS department,
       city_slug AS department_city
FROM (SELECT DISTINCT city_slug, coalesce(nullif(trim(department_raw), ''), '(blank)') AS d
      FROM '${DATA}/payments.parquet');

CREATE VIEW fact_payment AS
SELECT p.city_slug AS city,
       CAST(p.fiscal_year AS BIGINT) AS fiscal_year,
       p.payment_date,
       CAST(p.amount AS DECIMAL(18, 2)) AS amount,
       coalesce(v.vendor_key, 0) AS vendor_key,
       d.department_key,
       p.function,
       CASE WHEN p.function <> 'benefits_debt_nondept' AND p.vendor_norm IS NOT NULL
                 AND NOT coalesce(v.pass_through, false) THEN 1 ELSE 0 END AS vendor_spend
FROM '${DATA}/payments.parquet' p
LEFT JOIN vendor v ON v.vendor = p.vendor_norm AND v.vendor_key <> 0
JOIN department d ON d.department_city = p.city_slug
                 AND d.department = coalesce(nullif(trim(p.department_raw), ''), '(blank)');

CREATE VIEW city AS
SELECT * FROM (VALUES
    ('chicago', 'Chicago, IL', 'IL', '12-31', '2024, 2025', 2721308, 'Department blank on ~58% of dollars (19-23% unmapped); 2024 has 4,172 undated year-only aggregate rows'),
    ('los-angeles', 'Los Angeles, CA', 'CA', '06-30', '2025, 2026', 3878704, 'Invoice distribution lines; LAX pays from its own system and is almost absent'),
    ('san-francisco', 'San Francisco, CA', 'CA', '06-30', '2025, 2026', 827526, 'Voucher totals with no date; PUC (water, sewer and power) is one department'),
    ('austin', 'Austin, TX', 'TX', '09-30', '2025, 2026', 993588, 'Accounting lines without a line number repeat (11,578 identical rows, real)'),
    ('dallas', 'Dallas, TX', 'TX', '09-30', '2026', 1326087, 'One fiscal year only'),
    ('kansas-city', 'Kansas City, MO', 'MO', '12-31', '2024, 2025', 516032, 'Calendar years; voided and reissued payments (about -$180M a year of negatives)'),
    ('cincinnati', 'Cincinnati, OH', 'OH', '06-30', '2025, 2026', 314915, ''),
    ('boston', 'Boston, MA', 'MA', '06-30', '2025, 2026', 673458, 'Published CSV files (Boston''s datastore API holds FY2025 twice; not used)')
) AS t(city, city_name, state, fiscal_year_end, fiscal_years_loaded, population, source_note);

CREATE VIEW fiscal_year AS
SELECT * FROM (VALUES (2024, 'FY2024'), (2025, 'FY2025'), (2026, 'FY2026')) AS t(fiscal_year, fiscal_year_label);

CREATE VIEW function AS
SELECT * FROM (VALUES
    ('general_government', 'General government', 'exp_general_government'),
    ('judicial', 'Judicial', 'exp_judicial'),
    ('public_safety', 'Public safety', 'exp_public_safety'),
    ('transportation', 'Transportation', 'exp_transportation'),
    ('health_human_services', 'Health and human services', 'exp_social_services'),
    ('housing_community_dev', 'Housing and community development', 'exp_social_services or exp_natural_economic_environment'),
    ('economic_development', 'Economic development', 'exp_natural_economic_environment'),
    ('culture_recreation', 'Culture and recreation', 'exp_culture_recreation'),
    ('environment', 'Environment', 'exp_physical_environment'),
    ('education', 'Education', 'exp_other (Boston schools)'),
    ('water_sewer', 'Water and sewer', 'exp_water_sewer + exp_surface_water'),
    ('solid_waste', 'Solid waste', 'exp_solid_waste'),
    ('electric_utility', 'Electric utility', 'exp_utilities'),
    ('airports', 'Airports', 'exp_other (airport)'),
    ('ports_harbor', 'Ports and harbor', 'exp_other (harbor)'),
    ('benefits_debt_nondept', 'Benefits, debt and non-departmental', 'none (spread across functions; interest only)'),
    ('unmapped', 'Unmapped', 'none')
) AS t(function, function_label, acfr_line);

CREATE VIEW date AS
SELECT CAST(d AS DATE) AS date,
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
FROM generate_series(DATE '2023-01-01', DATE '2026-12-31', INTERVAL 1 DAY) AS t(d);
