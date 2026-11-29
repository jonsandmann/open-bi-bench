-- US Census Monthly Retail Trade: the model's four tables as DuckDB views over mrts_cells.parquet, every non-empty
-- cell of the Census workbook mrtssales92-present.xlsx (one row per sheet x row x column, 0-based from A1).

-- Every published cell as one row per kind of business x month x adjustment, read from the one sheet per year
-- (sheet position 0 is the newest year). Row 5 of a sheet holds the month headers ("Jan. 2026" ... "Sep. 2026(p)");
-- only columns whose header starts with a month name are read, so the CY CUM, PY CUM and TOTAL columns are never
-- loaded. The section rows "NOT ADJUSTED" and "ADJUSTED" set the adjustment for the kind lines under them; a kind line
-- is a row under a section with a name in column 2 (footnotes have text in column 1 only). (S) suppressed and (NA)
-- not-available cells are kept with a blank sales_usd. Census prints millions of dollars; sales_usd is dollars.
CREATE VIEW mrts_cells AS
WITH c AS (
    SELECT "Sheet" AS sheet, "Sheet Position" AS sheet_order, "Row" AS r, "Column" AS col,
           trim(coalesce("Text", '')) AS txt, "Number" AS num
    FROM read_parquet('${DATA}/mrts_cells.parquet')
),
hdr AS (
    SELECT sheet, col, txt AS label,
           make_date(CAST(split(trim(replace(replace(txt, '(p)', ''), '(r)', '')), ' ')[-1] AS INTEGER),
                     list_position(['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
                                   left(txt, 3)), 1) AS month_date,
           contains(txt, '(p)') AS preliminary
    FROM c
    WHERE r = 4 AND left(txt, 3) IN ('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec')
),
body AS (
    SELECT sheet, sheet_order, r,
           max(txt) FILTER (WHERE col = 0) AS code_raw,
           max(txt) FILTER (WHERE col = 1) AS name_raw
    FROM c WHERE r >= 5 GROUP BY 1, 2, 3
),
marked AS (
    SELECT *, CASE WHEN starts_with(upper(coalesce(name_raw, '')), 'NOT ADJUSTED') THEN 'Not seasonally adjusted'
                   WHEN starts_with(upper(coalesce(name_raw, '')), 'ADJUSTED') THEN 'Seasonally adjusted' END AS section
    FROM body
),
filled AS (
    SELECT *, last_value(section IGNORE NULLS) OVER (PARTITION BY sheet ORDER BY r
                                                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS adjustment
    FROM marked
),
lines AS (
    SELECT * FROM filled WHERE section IS NULL AND adjustment IS NOT NULL AND coalesce(name_raw, '') <> ''
)
SELECT
    h.month_date AS date,
    coalesce(nullif(l.code_raw, ''), l.name_raw) AS kind_key,
    nullif(l.code_raw, '') AS kind_code,
    l.name_raw AS kind_name,
    l.adjustment,
    coalesce(nullif(l.code_raw, '') IN ('441', '442', '443', '444', '445', '446', '447', '448', '451', '452', '453', '454', '722'), false)
        AS include_in_total,
    CAST(x.num AS DECIMAL(38, 4)) * 1000000 AS sales_usd,
    h.preliminary,
    CASE WHEN x.num IS NOT NULL THEN 'Published' WHEN x.txt = '(S)' THEN 'Suppressed'
         WHEN x.txt = '(NA)' THEN 'Not available' ELSE 'Other' END AS cell_status,
    l.sheet_order,
    l.r - 5 AS row_order
FROM lines l
JOIN hdr h ON h.sheet = l.sheet
JOIN c x ON x.sheet = l.sheet AND x.r = l.r AND x.col = h.col
WHERE x.txt <> '' OR x.num IS NOT NULL;

CREATE VIEW fact_retail_sales AS
SELECT date, kind_key, adjustment, include_in_total, sales_usd, preliminary, cell_status FROM mrts_cells;

-- One row per kind line (NAICS code, or the published name for the uncoded total and "excl." lines). Its label and
-- sort position come from its first appearance (newest sheet, not adjusted section first, then row order). Parent
-- code = the longest shorter prefix (at least three digits) of its first code that the workbook publishes.
CREATE VIEW kind AS
WITH firsts AS (
    SELECT kind_key, arg_min(kind_code, o) AS kind_code, arg_min(kind_name, o) AS kind_name,
           arg_min(include_in_total, o) AS include_in_total, min(o) AS kind_sort
    FROM (SELECT *, sheet_order * 1000 + CASE WHEN adjustment = 'Not seasonally adjusted' THEN 0 ELSE 500 END + row_order AS o
          FROM mrts_cells)
    GROUP BY 1
),
k AS (
    SELECT *, trim(split(kind_code, ',')[1]) AS first_code,
           CASE WHEN kind_code IS NULL THEN kind_name ELSE kind_code || ' ' || kind_name END AS kind
    FROM firsts
),
codes AS (SELECT DISTINCT kind_code AS code FROM firsts WHERE kind_code IS NOT NULL),
par AS (
    SELECT k.kind_key, arg_max(p.code, length(p.code)) AS parent_code
    FROM k JOIN codes p ON length(k.first_code) > 3 AND length(p.code) >= 3 AND length(p.code) < length(k.first_code)
                        AND k.first_code LIKE p.code || '%'
    GROUP BY 1
)
SELECT k.kind_key, k.kind, k.kind_code, k.kind_name, k.kind_sort,
       CASE WHEN k.kind_code IS NULL THEN 'Total or aggregate' WHEN contains(k.kind_code, ',') THEN 'Combined codes'
            ELSE 'NAICS code' END AS kind_type,
       k.include_in_total, par.parent_code, pk.kind AS parent_kind,
       CAST(coalesce(length(k.first_code), 0) AS BIGINT) AS level
FROM k LEFT JOIN par ON par.kind_key = k.kind_key LEFT JOIN k pk ON pk.kind_key = par.parent_code;

CREATE VIEW adjustment AS
SELECT * FROM (VALUES ('Not seasonally adjusted', 1), ('Seasonally adjusted', 2)) AS t(adjustment, adjustment_sort);

-- One row per day, 1 January 1992 (the workbook's first month) to 31 December 2026 (the snapshot's year).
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
FROM (SELECT CAST(unnest(generate_series(DATE '1992-01-01', DATE '2026-12-31', INTERVAL 1 DAY)) AS DATE) AS d);
