-- NOAA Storm Events (data years 2024 and 2025, vintage c20261119) as DuckDB views.
-- Built from the two files of the public dataset; the rules are the model's Power Query steps:
-- dates from YEARMONTH + DAY, damage text with a K/M/B/H suffix turned into dollars,
-- a blank damage cell stays NULL (unknown, never zero), blank tornado scale becomes 'None'.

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

CREATE VIEW end_date AS SELECT * FROM date;

CREATE VIEW fatality_date AS SELECT * FROM date;

CREATE VIEW fact_event AS
WITH raw AS (
    SELECT *, upper(trim(coalesce(DAMAGE_PROPERTY, ''))) AS dp, upper(trim(coalesce(DAMAGE_CROPS, ''))) AS dc
    FROM read_parquet('${DATA}/details.parquet')
)
SELECT
    EVENT_ID AS event_id,
    EPISODE_ID AS episode_id,
    make_date(CAST(left(BEGIN_YEARMONTH, 4) AS INTEGER), CAST(right(BEGIN_YEARMONTH, 2) AS INTEGER), CAST(BEGIN_DAY AS INTEGER)) AS begin_date,
    make_date(CAST(left(END_YEARMONTH, 4) AS INTEGER), CAST(right(END_YEARMONTH, 2) AS INTEGER), CAST(END_DAY AS INTEGER)) AS end_date,
    trim(STATE) AS state,
    CAST(nullif(trim(STATE_FIPS), '') AS INTEGER) AS state_fips,
    trim(EVENT_TYPE) AS event_type,
    CZ_TYPE AS cz_type,
    CZ_NAME AS cz_name,
    CASE WHEN dp = '' THEN NULL
         ELSE coalesce(CAST(nullif(CASE WHEN right(dp, 1) IN ('K', 'M', 'B', 'H') THEN left(dp, length(dp) - 1) ELSE dp END, '') AS DECIMAL(20, 4)), 0)
              * CASE right(dp, 1) WHEN 'K' THEN 1000 WHEN 'M' THEN 1000000 WHEN 'B' THEN 1000000000 WHEN 'H' THEN 100 ELSE 1 END
    END AS property_damage_usd,
    CASE WHEN dc = '' THEN NULL
         ELSE coalesce(CAST(nullif(CASE WHEN right(dc, 1) IN ('K', 'M', 'B', 'H') THEN left(dc, length(dc) - 1) ELSE dc END, '') AS DECIMAL(20, 4)), 0)
              * CASE right(dc, 1) WHEN 'K' THEN 1000 WHEN 'M' THEN 1000000 WHEN 'B' THEN 1000000000 WHEN 'H' THEN 100 ELSE 1 END
    END AS crop_damage_usd,
    CAST(nullif(trim(DEATHS_DIRECT), '') AS INTEGER) AS deaths_direct,
    CAST(nullif(trim(DEATHS_INDIRECT), '') AS INTEGER) AS deaths_indirect,
    CAST(nullif(trim(INJURIES_DIRECT), '') AS INTEGER) AS injuries_direct,
    CAST(nullif(trim(INJURIES_INDIRECT), '') AS INTEGER) AS injuries_indirect,
    coalesce(nullif(trim(TOR_F_SCALE), ''), 'None') AS tornado_scale,
    CAST(nullif(trim(TOR_LENGTH), '') AS DECIMAL(18, 4)) AS tornado_length_miles,
    CAST(nullif(trim(TOR_WIDTH), '') AS INTEGER) AS tornado_width_yards,
    CAST(nullif(trim(MAGNITUDE), '') AS DECIMAL(18, 4)) AS magnitude,
    strptime(FILE_BUILT, '%Y%m%d')::DATE AS file_built
FROM raw;

CREATE VIEW state AS
SELECT state, state_fips,
       CASE WHEN state_fips <= 56 THEN 'State' WHEN state_fips IN (96, 97, 98, 99) THEN 'Territory' ELSE 'Marine' END AS geography_kind,
       CASE WHEN state_fips <= 56 THEN 1 WHEN state_fips IN (96, 97, 98, 99) THEN 2 ELSE 3 END AS geography_kind_sort
FROM (SELECT state, min(state_fips) AS state_fips FROM fact_event GROUP BY state);

CREATE VIEW event_type AS
WITH t AS (SELECT DISTINCT event_type FROM fact_event),
g AS (
    SELECT event_type,
        CASE
            WHEN event_type IN ('Thunderstorm Wind', 'Hail', 'Tornado', 'Funnel Cloud', 'Lightning', 'Dust Devil', 'Marine Thunderstorm Wind', 'Marine Hail', 'Marine Lightning', 'Waterspout') THEN 'Convective'
            WHEN event_type IN ('Flash Flood', 'Flood', 'Coastal Flood', 'Lakeshore Flood', 'Heavy Rain', 'Debris Flow', 'Storm Surge/Tide', 'Seiche') THEN 'Flood'
            WHEN event_type IN ('Blizzard', 'Cold/Wind Chill', 'Extreme Cold/Wind Chill', 'Frost/Freeze', 'Heavy Snow', 'Ice Storm', 'Lake-Effect Snow', 'Sleet', 'Winter Storm', 'Winter Weather', 'Freezing Fog', 'Avalanche') THEN 'Winter'
            WHEN event_type IN ('Tropical Storm', 'Tropical Depression', 'Hurricane', 'Hurricane (Typhoon)', 'Marine Tropical Storm', 'Marine Tropical Depression', 'Marine Hurricane/Typhoon') THEN 'Tropical'
            WHEN event_type IN ('Excessive Heat', 'Heat', 'Drought', 'Wildfire', 'Dust Storm') THEN 'Heat and drought'
            WHEN event_type IN ('High Wind', 'Strong Wind', 'Marine High Wind', 'Marine Strong Wind') THEN 'Wind'
            ELSE 'Other'
        END AS event_group
    FROM t
)
SELECT event_type, event_group,
       list_position(['Convective', 'Flood', 'Winter', 'Tropical', 'Heat and drought', 'Wind', 'Other'], event_group) AS event_group_sort
FROM g;

CREATE VIEW area_type AS
SELECT * FROM (VALUES ('C', 'County'), ('Z', 'Zone'), ('M', 'Marine zone')) t(cz_type, area_type);

CREATE VIEW tornado_scale AS
WITH s AS (
    SELECT tornado_scale, CAST(nullif(regexp_replace(tornado_scale, '[^0-9]', '', 'g'), '') AS INTEGER) AS scale_number
    FROM (SELECT DISTINCT tornado_scale FROM fact_event)
)
SELECT tornado_scale, scale_number,
       CASE WHEN scale_number IS NOT NULL THEN scale_number * 10 + CASE WHEN starts_with(tornado_scale, 'EF') THEN 1 ELSE 0 END
            WHEN tornado_scale = 'None' THEN 999 ELSE 900 END AS scale_sort
FROM s;

CREATE VIEW fact_fatality AS
SELECT fatality_id, event_id, fatality_date,
       fatality_type || '|' || fatality_location || '|' || sex AS profile_key,
       age
FROM (
SELECT
    FATALITY_ID AS fatality_id,
    EVENT_ID AS event_id,
    make_date(CAST(left(FAT_YEARMONTH, 4) AS INTEGER), CAST(right(FAT_YEARMONTH, 2) AS INTEGER), CAST(FAT_DAY AS INTEGER)) AS fatality_date,
    CASE FATALITY_TYPE WHEN 'D' THEN 'Direct' WHEN 'I' THEN 'Indirect' ELSE 'Unknown' END AS fatality_type,
    coalesce(nullif(trim(FATALITY_LOCATION), ''), 'Unknown') AS fatality_location,
    CASE FATALITY_SEX WHEN 'F' THEN 'Female' WHEN 'M' THEN 'Male' ELSE 'Not recorded' END AS sex,
    CAST(nullif(trim(FATALITY_AGE), '') AS INTEGER) AS age
FROM read_parquet('${DATA}/fatalities.parquet')
);

CREATE VIEW fatality_profile AS
SELECT DISTINCT fatality_type || '|' || fatality_location || '|' || sex AS profile_key, fatality_type, fatality_location, sex
FROM (
SELECT
    FATALITY_ID AS fatality_id,
    EVENT_ID AS event_id,
    make_date(CAST(left(FAT_YEARMONTH, 4) AS INTEGER), CAST(right(FAT_YEARMONTH, 2) AS INTEGER), CAST(FAT_DAY AS INTEGER)) AS fatality_date,
    CASE FATALITY_TYPE WHEN 'D' THEN 'Direct' WHEN 'I' THEN 'Indirect' ELSE 'Unknown' END AS fatality_type,
    coalesce(nullif(trim(FATALITY_LOCATION), ''), 'Unknown') AS fatality_location,
    CASE FATALITY_SEX WHEN 'F' THEN 'Female' WHEN 'M' THEN 'Male' ELSE 'Not recorded' END AS sex,
    CAST(nullif(trim(FATALITY_AGE), '') AS INTEGER) AS age
FROM read_parquet('${DATA}/fatalities.parquet')
);
