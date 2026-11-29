-- Building permits: the model's tables as DuckDB views over the Hugging Face files.
-- Fact: permits_slim.parquet (one row per permit; dates outside 2022-2026 already blanked, housing_units already
-- de-duplicated for Austin and including Los Angeles mixed-use apartments).
-- Rule the golds rest on: Boston, New Orleans and Montgomery County, MD publish no usable housing-unit count, so their
-- housing_units_contribution is null (the model blanks it the same way; the file holds 0 for Boston and New Orleans
-- and a 1-per-house placeholder for Montgomery County).

CREATE VIEW fact_permit AS
SELECT permit_key, jurisdiction, category_key, work_class, use_class, status,
       applied_date, issued_date, final_date,
       units_added,
       CASE WHEN jurisdiction IN ('Boston, MA', 'New Orleans, LA', 'Montgomery County, MD') THEN NULL
            ELSE housing_units END AS housing_units_contribution,
       CAST(round(valuation_usable, 4) AS DECIMAL(19, 4)) AS valuation_usable,
       days_apply_to_issue
FROM '${DATA}/permits_slim.parquet';

CREATE VIEW issue_date AS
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
FROM generate_series(DATE '2022-01-01', DATE '2026-12-31', INTERVAL 1 DAY) AS t(d);

CREATE VIEW apply_date AS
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
FROM generate_series(DATE '2022-01-01', DATE '2026-12-31', INTERVAL 1 DAY) AS t(d);

CREATE VIEW final_date AS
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
FROM generate_series(DATE '2022-01-01', DATE '2026-12-31', INTERVAL 1 DAY) AS t(d);

CREATE VIEW jurisdiction AS
SELECT * FROM (VALUES
    ('Seattle, WA', 780995, true, 'Public Domain (data.seattle.gov)'),
    ('New York, NY', 8478072, true, 'NYC Open Data Terms of Use'),
    ('Chicago, IL', 2721308, true, 'City of Chicago Data Portal Terms of Use'),
    ('San Francisco, CA', 827526, true, 'ODC PDDL'),
    ('Los Angeles, CA', 3878704, true, 'City of Los Angeles open data (attribute LADBS)'),
    ('Austin, TX', 993588, true, 'Public Domain U.S. Government'),
    ('Boston, MA', 673458, false, 'ODC PDDL'),
    ('New Orleans, LA', 362701, false, 'CC0 1.0'),
    ('Montgomery County, MD', 1082273, false, 'Public Domain')
) AS t(jurisdiction, population, units_published, licence);

CREATE VIEW category AS
SELECT * FROM (VALUES
    ('new_residential', 'New residential', 'new', 1),
    ('new_nonresidential', 'New non-residential', 'new', 2),
    ('addition', 'Addition', 'addition', 3),
    ('alteration_residential', 'Alteration, residential', 'alteration', 4),
    ('alteration_nonresidential', 'Alteration, non-residential', 'alteration', 5),
    ('roof_exterior', 'Roof / exterior', 'alteration', 6),
    ('demolition', 'Demolition', 'demolition', 7),
    ('electrical', 'Electrical', 'trade', 8),
    ('plumbing_gas', 'Plumbing / gas', 'trade', 9),
    ('mechanical_hvac', 'Mechanical / HVAC', 'trade', 10),
    ('fire_protection', 'Fire protection', 'trade', 11),
    ('solar_ev', 'Solar / EV', 'trade', 12),
    ('site_accessory', 'Site / accessory', 'other', 13),
    ('temporary_admin_other', 'Temporary / admin / other', 'other', 14)
) AS t(category_key, category, work_class, category_sort);

CREATE VIEW work_class AS
SELECT * FROM (VALUES ('new', 1), ('addition', 2), ('alteration', 3), ('demolition', 4), ('trade', 5), ('other', 6))
    AS t(work_class, work_class_sort);

CREATE VIEW use_class AS
SELECT * FROM (VALUES
    ('residential', 'Residential'),
    ('nonresidential', 'Non-residential'),
    ('mixed', 'Mixed'),
    ('residential_or_mixed', 'Residential or mixed'),
    ('unknown', 'Unknown')
) AS t(use_class, use_class_label);

CREATE VIEW status AS
SELECT * FROM (VALUES
    ('applied', 'Applied'),
    ('issued', 'Issued'),
    ('final', 'Final'),
    ('expired_suspended', 'Expired / suspended'),
    ('withdrawn_cancelled', 'Withdrawn / cancelled'),
    ('other', 'Other'),
    ('unknown', 'Unknown')
) AS t(status, status_label);
