-- Restaurant inspections: the twelve tables of the model as DuckDB views over the Hugging Face files
-- (jonsandmann/restaurant-inspections). Built the way the model's Power Query builds them: an inspection with no
-- establishment id points to '<jurisdiction>:(unknown)', dates lose their time of day, critical violations are banded
-- 0/1/2/3+, a visit within 60 days of an earlier visit to the same place is a follow-up, and the jurisdiction,
-- category, type, band, flag and visit-kind tables are the model's own fixed lists.

CREATE VIEW fact_inspection AS
WITH i AS (
    SELECT insp_id, coalesce(est_id, source || ':(unknown)') AS establishment_key, source,
           CAST(date AS DATE) AS d, type_norm, result_raw, tier, n_violations, n_critical, norm_score,
           native_score, native_grade
    FROM read_parquet('${DATA}/inspections.parquet')
),
visits AS (
    SELECT establishment_key, d, lag(d) OVER (PARTITION BY establishment_key ORDER BY d) AS prev_d
    FROM (SELECT DISTINCT establishment_key, d FROM i)
)
SELECT i.insp_id AS inspection_key,
       i.establishment_key,
       i.source AS jurisdiction_key,
       i.d AS inspection_date,
       i.type_norm AS inspection_type_key,
       i.source || '|' || coalesce(i.result_raw, '') || '|' || coalesce(CAST(CAST(i.tier AS BIGINT) AS VARCHAR), '') AS outcome_key,
       CAST(least(coalesce(i.n_critical, 0), 3) AS BIGINT) AS critical_band_key,
       CAST(CASE WHEN v.prev_d IS NOT NULL AND (i.d - v.prev_d) <= 60 THEN 2 ELSE 1 END AS BIGINT) AS visit_kind_key,
       CAST(i.d - v.prev_d AS BIGINT) AS days_since_previous_visit,
       i.n_violations AS violation_count,
       i.n_critical AS critical_count,
       CAST(round(i.norm_score, 4) AS DECIMAL(19, 4)) AS burden_score,
       CAST(round(i.native_score, 4) AS DECIMAL(19, 4)) AS native_score,
       i.native_grade
FROM i LEFT JOIN visits v ON v.establishment_key = i.establishment_key AND v.d = i.d;

CREATE VIEW fact_violation AS
SELECT insp_id AS inspection_key,
       category AS category_key,
       CASE WHEN critical THEN 'Critical' ELSE 'Not critical' END AS critical_flag,
       critical_basis,
       source || '|' || coalesce(code, '') AS violation_code_key,
       CAST(round(points, 4) AS DECIMAL(19, 4)) AS points
FROM read_parquet('${DATA}/violations.parquet');

CREATE VIEW establishment AS
WITH raw AS (
    SELECT *, row_number() OVER (PARTITION BY est_id ORDER BY file_row_number) AS r
    FROM read_parquet('${DATA}/establishments.parquet', file_row_number = true)
    WHERE est_id IS NOT NULL
),
known AS (SELECT * EXCLUDE (r, file_row_number) FROM raw WHERE r = 1),
inspected AS (
    SELECT DISTINCT coalesce(est_id, source || ':(unknown)') AS est_id, source
    FROM read_parquet('${DATA}/inspections.parquet')
),
all_est AS (
    SELECT est_id, source_est_id, source, name, name_norm, address, city, state, zip, lat, lon, facility_type, cuisine
    FROM known
    UNION ALL
    SELECT est_id, NULL, source, '(no establishment id published)', NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL
    FROM inspected WHERE est_id NOT IN (SELECT est_id FROM known)
),
chains(n, prefix, chain) AS (VALUES
    (1, 'STARBUCKS', 'Starbucks'), (2, 'MCDONALD', 'McDonald''s'), (3, 'SUBWAY', 'Subway'), (4, 'DUNKIN', 'Dunkin'''),
    (5, 'CHIPOTLE', 'Chipotle'), (6, 'BURGER KING', 'Burger King'), (7, '7 ELEVEN', '7-Eleven'),
    (8, 'TACO BELL', 'Taco Bell'), (9, 'WENDY', 'Wendy''s'), (10, 'DOMINO', 'Domino''s'), (11, 'PANERA', 'Panera'),
    (12, 'POPEYES', 'Popeyes'), (13, 'CHICK FIL A', 'Chick-fil-A'), (14, 'KFC', 'KFC'), (15, 'PIZZA HUT', 'Pizza Hut'),
    (16, 'PANDA EXPRESS', 'Panda Express'), (17, 'JERSEY MIKE', 'Jersey Mike''s'), (18, 'TIM HORTONS', 'Tim Hortons')
),
with_chain AS (
    SELECT a.*,
           (SELECT c.chain FROM chains c
            WHERE starts_with(a.name_norm, c.prefix)
               OR starts_with(replace(a.name_norm, ' ', ''), replace(c.prefix, ' ', ''))
            ORDER BY c.n LIMIT 1) AS chain_name
    FROM all_est a
)
SELECT est_id AS establishment_key,
       source_est_id AS publisher_id,
       source AS jurisdiction_key,
       name,
       name_norm AS name_normalized,
       address, city, state, zip,
       CAST(round(lat, 4) AS DECIMAL(19, 4)) AS latitude,
       CAST(round(lon, 4) AS DECIMAL(19, 4)) AS longitude,
       facility_type, cuisine,
       coalesce(chain_name, '(not a chain)') AS chain,
       chain_name IS NOT NULL AS is_chain,
       CASE WHEN chain_name IS NULL THEN 'Independent / other' ELSE 'Chain' END AS chain_or_independent
FROM with_chain;

CREATE VIEW outcome AS
WITH k AS (
    SELECT DISTINCT source, result_raw, tier FROM read_parquet('${DATA}/inspections.parquet')
)
SELECT source || '|' || coalesce(result_raw, '') || '|' || coalesce(CAST(CAST(tier AS BIGINT) AS VARCHAR), '') AS outcome_key,
       coalesce(result_raw, '(none published)') AS published_result,
       CAST(tier AS BIGINT) AS tier,
       CASE CAST(tier AS BIGINT) WHEN 1 THEN '1 Passed' WHEN 2 THEN '2 Passed with conditions or critical findings'
            WHEN 3 THEN '3 Failed, closed or C grade' ELSE 'Not rated' END AS tier_name,
       coalesce(CAST(tier AS BIGINT), 4) AS tier_sort,
       coalesce((source = 'nyc' AND result_raw IS NOT NULL
                 AND (starts_with(result_raw, 'Establishment Closed') OR starts_with(result_raw, 'Establishment re-closed')))
             OR (source = 'boston' AND result_raw IN ('HE_Closure', 'HE_VolClos', 'HE_TSOP'))
             OR (source IN ('toronto', 'montgomery') AND result_raw = 'Closed')
             OR (source = 'marin' AND CAST(tier AS BIGINT) = 3), false) AS closed
FROM k;

CREATE VIEW violation_code AS
SELECT source || '|' || coalesce(code, '') AS violation_code_key,
       source AS code_jurisdiction,
       coalesce(code, '(no code)') AS code,
       left(first(description ORDER BY file_row_number) FILTER (WHERE description IS NOT NULL), 300) AS code_description
FROM read_parquet('${DATA}/violations.parquet', file_row_number = true)
GROUP BY source, code;

CREATE VIEW jurisdiction AS
SELECT * FROM (VALUES
    ('nyc', 'New York City', 'United States', 'NYC DOHMH, Restaurant Inspection Results (43nn-pn8j)', 'Points, lower is better: 0-13 A, 14-27 B, 28+ C; the letter is posted only after a graded inspection', 'No published fail. Tier 3 = a C grade, 28+ points on an ungraded initial inspection, or a closure by DOHMH', 'Published Critical flag (the narrowest definition of the ten)', true, true, DATE '2023-01-01', 'NYC Open Data terms, no restrictions'),
    ('chicago', 'Chicago', 'United States', 'Chicago CDPH, Food Inspections (4ijn-s7e5)', 'Pass / Pass w/ Conditions / Fail on the FDA form', 'Fail: violations to correct, re-inspection ordered', 'FDA form items 1-29 (risk factors and public-health interventions)', true, true, DATE '2023-01-01', 'City of Chicago Data Terms of Use'),
    ('king_county', 'King County, WA (Seattle)', 'United States', 'Public Health - Seattle & King County (r878-4sxa)', 'Red (critical) and blue points; Satisfactory / Unsatisfactory', 'Unsatisfactory: any red critical item; re-inspection ordered', 'Published red violation type', true, true, DATE '2023-01-01', 'Public domain'),
    ('austin', 'Austin / Travis County, TX', 'United States', 'Austin Public Health (ecmv-9xxi)', '100-point deduction score: 90+ green, 70-89 yellow, under 70 red', 'Score under 70', 'No violations published', false, true, DATE '2023-11-01', 'Public domain'),
    ('montgomery', 'Montgomery County, MD', 'United States', 'Montgomery County HHS, Food Inspection Data from July 2024 (dkrp-gr48)', 'Pass / Fail / Closed on a 16-item compliance form', 'Fail or Closed', 'Derived: the category is an FDA risk factor (no flag published)', true, true, DATE '2024-06-01', 'Public domain'),
    ('delaware', 'Delaware (state)', 'United States', 'Delaware Division of Public Health (384s-wygj)', 'None published; violations cited by FDA Food Code section', 'No verdict published', 'Derived: the category is an FDA risk factor (no flag published)', true, false, DATE '2024-11-01', 'Public domain'),
    ('marin', 'Marin County, CA', 'United States', 'Marin County EHS (73zb-z5me)', 'Placard: Green pass / Yellow conditional pass / Red closed', 'Red placard: closed', 'Published major violation flag', true, true, DATE '2023-01-01', 'Open Database License (ODbL), attribution and share-alike'),
    ('ny_state', 'New York State (outside NYC, district offices)', 'United States', 'NYSDOH, Food Service Establishment Inspections (2hcc-shji)', 'None published; counts of critical and non-critical violations', 'No verdict published', 'Published critical violation flag', true, false, DATE '2023-01-01', 'OPEN-NY Terms of Use'),
    ('boston', 'Boston', 'United States', 'Boston ISD, Food Establishment Inspections', 'Pass / Fail (HE_ codes); violation levels core, priority foundation, priority', 'Fail (HE_Fail and its variants), a hearing, a permit suspension or a closure; in the published file every listed violation comes with a fail', 'Published levels ** and *** (priority foundation and priority)', true, true, DATE '2023-01-01', 'Open Data Commons PDDL (public domain)'),
    ('toronto', 'Toronto, ON', 'Canada', 'Toronto Public Health, DineSafe', 'Pass / Conditional Pass / Closed; infractions Minor / Significant / Crucial', 'Closed. Toronto''s re-inspection-ordered verdict is Conditional Pass (tier 2)', 'Published Crucial and Significant (wider than NYC''s Critical)', true, true, DATE '2023-11-01', 'Open Government Licence - Toronto, attribution required')
) t(jurisdiction_key, jurisdiction, country, publisher, scoring_system, fail_means, critical_means,
    publishes_violations, publishes_verdict, data_from, licence);

CREATE VIEW violation_category AS
SELECT * FROM (VALUES
    ('temperature_control', 'Temperature control', 'Hot and cold holding, cooling, cooking, reheating, thawing, date marking, time as a control, thermometers', true, 1),
    ('hand_washing', 'Hand washing', 'Hand sinks (access, supplies, misuse), washing hands', true, 2),
    ('employee_hygiene_health', 'Employee hygiene and health', 'Bare-hand contact, ill workers, hair restraints, eating or smoking by staff, clothing, gloves', true, 3),
    ('food_protection_contamination', 'Food protection and contamination', 'Cross-contamination, raw and ready-to-eat separation, covering and storing food, in-use utensils, ice', true, 4),
    ('food_source_condition', 'Food source and condition', 'Approved source, unsafe or spoiled food, shellfish tags, damaged cans, unpasteurized products', true, 5),
    ('cleaning_sanitizing', 'Cleaning and sanitizing', 'Food-contact surfaces and utensils cleaned and sanitized, sanitizer strength, wiping cloths, warewashing', true, 6),
    ('toxic_chemicals', 'Toxic chemicals', 'Poisonous or toxic substances stored, labelled or used wrongly', true, 7),
    ('pests', 'Pests', 'Rodents, insects, droppings, pest entry and harbourage, pest-control records, live animals (not an FDA risk factor; NYC, Chicago and Toronto flag live pests critical themselves)', false, 8),
    ('water_plumbing_sewage', 'Water, plumbing and sewage', 'Potable water, hot water, plumbing, backflow, sewage', false, 9),
    ('facility_maintenance', 'Facility maintenance', 'Floors, walls, ceilings, lighting, ventilation, toilets, non-food-contact cleanliness, clutter', false, 10),
    ('equipment_utensils', 'Equipment and utensils', 'Equipment design, construction, repair, storage, single-service articles', false, 11),
    ('garbage_waste', 'Garbage and waste', 'Refuse storage and removal', false, 12),
    ('knowledge_certification', 'Knowledge and certification', 'Person in charge, certified manager, food-handler cards and training, HACCP plans', false, 13),
    ('labeling_signage_admin', 'Labelling, signage and admin', 'Labels, consumer advisories, allergen and calorie notices, permits, posted grades, records', false, 14),
    ('other', 'Other', 'Unmatched rows, almost all Boston codes with no description', false, 15)
) t(category_key, category, covers, fda_risk_factor, category_sort);

CREATE VIEW inspection_type AS
SELECT * FROM (VALUES
    ('routine', 'Routine', 1), ('reinspection', 'Re-inspection', 2), ('complaint', 'Complaint', 3),
    ('pre_opening', 'Pre-opening', 4), ('other', 'Other', 5)
) t(inspection_type_key, inspection_type, inspection_type_sort);

CREATE VIEW critical_band AS
SELECT * FROM (VALUES (0, 'No critical'), (1, '1 critical'), (2, '2 critical'), (3, '3+ critical'))
    t(critical_band_key, critical_band);

CREATE VIEW critical_flag AS
SELECT * FROM (VALUES ('Critical', 1), ('Not critical', 2)) t(critical_flag, critical_flag_sort);

CREATE VIEW visit_kind AS
SELECT * FROM (VALUES (1, 'First visit'), (2, 'Follow-up within 60 days')) t(visit_kind_key, visit_kind);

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
       CAST(date_trunc('month', d) AS DATE) AS month_start,
       CASE WHEN month(d) IN (12, 1, 2) THEN 'Dec-Feb' WHEN month(d) <= 5 THEN 'Mar-May'
            WHEN month(d) <= 8 THEN 'Jun-Aug' ELSE 'Sep-Nov' END AS season,
       CASE WHEN month(d) IN (12, 1, 2) THEN 1 WHEN month(d) <= 5 THEN 2 WHEN month(d) <= 8 THEN 3 ELSE 4 END AS season_sort
FROM range(DATE '2023-01-01', DATE '2027-01-01', INTERVAL 1 DAY) r(d);
