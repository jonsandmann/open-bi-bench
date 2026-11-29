-- CMS Hospital Quality: the six tables of the model as DuckDB views over the two CMS files (catalog release
-- 2026-11-12). Every CMS field is text in the files. "Not Available" / "Not Applicable" in a number field becomes
-- NULL, never zero (TRY_CAST); an empty text field is NULL.

CREATE VIEW fact_measure_result AS
SELECT
    "Facility ID"                                   AS facility_id,
    "Measure ID"                                    AS measure_id,
    strptime("Start Date", '%m/%d/%Y')::DATE        AS start_date,
    strptime("End Date", '%m/%d/%Y')::DATE          AS end_date,
    CAST("Catalog Released" AS DATE)                AS release_date,
    TRY_CAST("Score" AS DECIMAL(18, 4))             AS score,
    TRY_CAST("Denominator" AS BIGINT)               AS denominator,
    TRY_CAST("Lower Estimate" AS DECIMAL(18, 4))    AS lower_estimate,
    TRY_CAST("Higher Estimate" AS DECIMAL(18, 4))   AS higher_estimate,
    "Compared to National"                          AS compared_to_national,
    NULLIF("Footnote", '')                          AS footnote
FROM read_parquet('${DATA}/complications-and-deaths.parquet');

CREATE VIEW fact_overall_rating AS
SELECT
    "Facility ID"                                               AS facility_id,
    CAST("Catalog Released" AS DATE)                            AS release_date,
    TRY_CAST("Hospital overall rating" AS BIGINT)               AS overall_rating,
    TRY_CAST("Count of Facility MORT Measures" AS BIGINT)       AS mortality_measures_count,
    TRY_CAST("Count of MORT Measures Better" AS BIGINT)         AS mortality_better_count,
    TRY_CAST("Count of MORT Measures No Different" AS BIGINT)   AS mortality_no_different_count,
    TRY_CAST("Count of MORT Measures Worse" AS BIGINT)          AS mortality_worse_count,
    TRY_CAST("Count of Facility Safety Measures" AS BIGINT)     AS safety_measures_count,
    TRY_CAST("Count of Safety Measures Better" AS BIGINT)       AS safety_better_count,
    TRY_CAST("Count of Safety Measures No Different" AS BIGINT) AS safety_no_different_count,
    TRY_CAST("Count of Safety Measures Worse" AS BIGINT)        AS safety_worse_count,
    TRY_CAST("Count of Facility READM Measures" AS BIGINT)      AS readmission_measures_count,
    TRY_CAST("Count of READM Measures Better" AS BIGINT)        AS readmission_better_count,
    TRY_CAST("Count of READM Measures No Different" AS BIGINT)  AS readmission_no_different_count,
    TRY_CAST("Count of READM Measures Worse" AS BIGINT)         AS readmission_worse_count
FROM read_parquet('${DATA}/general-information.parquet');

CREATE VIEW hospital AS
SELECT
    g."Facility ID"                                         AS facility_id,
    g."Facility Name"                                       AS facility_name,
    g."Hospital Type"                                       AS hospital_type,
    g."Hospital Ownership"                                  AS hospital_ownership,
    g."Emergency Services"                                  AS emergency_services,
    NULLIF(g."Meets criteria for birthing friendly designation", '') AS birthing_friendly,
    g."Address"                                             AS address,
    g."City/Town"                                           AS city,
    g."ZIP Code"                                            AS zip_code,
    g."County/Parish"                                       AS county,
    g."Telephone Number"                                    AS telephone,
    g."State"                                               AS state_code,
    COALESCE(s.state_name, g."State")                       AS state_name
FROM read_parquet('${DATA}/general-information.parquet') g
LEFT JOIN (VALUES
    ('AK', 'Alaska'), ('AL', 'Alabama'), ('AR', 'Arkansas'), ('AS', 'American Samoa'), ('AZ', 'Arizona'),
    ('CA', 'California'), ('CO', 'Colorado'), ('CT', 'Connecticut'), ('DC', 'District of Columbia'),
    ('DE', 'Delaware'), ('FL', 'Florida'), ('GA', 'Georgia'), ('GU', 'Guam'), ('HI', 'Hawaii'), ('IA', 'Iowa'),
    ('ID', 'Idaho'), ('IL', 'Illinois'), ('IN', 'Indiana'), ('KS', 'Kansas'), ('KY', 'Kentucky'),
    ('LA', 'Louisiana'), ('MA', 'Massachusetts'), ('MD', 'Maryland'), ('ME', 'Maine'), ('MI', 'Michigan'),
    ('MN', 'Minnesota'), ('MO', 'Missouri'), ('MP', 'Northern Mariana Islands'), ('MS', 'Mississippi'),
    ('MT', 'Montana'), ('NC', 'North Carolina'), ('ND', 'North Dakota'), ('NE', 'Nebraska'),
    ('NH', 'New Hampshire'), ('NJ', 'New Jersey'), ('NM', 'New Mexico'), ('NV', 'Nevada'), ('NY', 'New York'),
    ('OH', 'Ohio'), ('OK', 'Oklahoma'), ('OR', 'Oregon'), ('PA', 'Pennsylvania'), ('PR', 'Puerto Rico'),
    ('RI', 'Rhode Island'), ('SC', 'South Carolina'), ('SD', 'South Dakota'), ('TN', 'Tennessee'),
    ('TX', 'Texas'), ('UT', 'Utah'), ('VA', 'Virginia'), ('VI', 'U.S. Virgin Islands'), ('VT', 'Vermont'),
    ('WA', 'Washington'), ('WI', 'Wisconsin'), ('WV', 'West Virginia'), ('WY', 'Wyoming')
) AS s(state_code, state_name) ON s.state_code = g."State";

CREATE VIEW quality_measure AS
WITH pairs AS (
    SELECT "Measure ID" AS measure_id, min("Measure Name") AS measure_name
    FROM read_parquet('${DATA}/complications-and-deaths.parquet')
    GROUP BY 1
), fam AS (
    SELECT measure_id, measure_name,
        CASE WHEN measure_id LIKE 'MORT%' OR measure_id = 'Hybrid_HWM' THEN 'Mortality'
             WHEN measure_id LIKE 'PSI%' THEN 'Patient safety'
             ELSE 'Surgical complication' END AS family
    FROM pairs
)
SELECT measure_id, measure_name, family,
    CASE family WHEN 'Mortality' THEN 1 WHEN 'Surgical complication' THEN 2 ELSE 3 END AS family_sort,
    row_number() OVER (ORDER BY CASE family WHEN 'Mortality' THEN 1 WHEN 'Surgical complication' THEN 2 ELSE 3 END,
                                measure_id COLLATE "binary") AS measure_sort
FROM fam;

-- Both calendars run 1 Jan 2022 (the year of the earliest performance window) to 31 Dec 2026 (the year of the
-- pinned release). The original model ends them on 31 Dec of the year it is refreshed in.
CREATE VIEW performance_date AS
SELECT
    d::DATE                                             AS date,
    year(d)                                             AS year,
    'Q' || quarter(d)                                   AS quarter,
    quarter(d)                                          AS quarter_number,
    year(d) || ' Q' || quarter(d)                       AS year_quarter,
    year(d) * 10 + quarter(d)                           AS year_quarter_number,
    monthname(d)                                        AS month,
    strftime(d, '%b')                                   AS month_short,
    month(d)                                            AS month_number,
    strftime(d, '%Y-%m')                                AS year_month,
    year(d) * 100 + month(d)                            AS year_month_sort,
    date_trunc('month', d)::DATE                        AS month_start
FROM generate_series(DATE '2022-01-01', DATE '2026-12-31', INTERVAL 1 DAY) AS t(d);

CREATE VIEW release_date AS
SELECT * FROM performance_date;
