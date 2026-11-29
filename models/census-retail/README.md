# US retail and food services sales (Census Monthly Retail Trade)

How much US stores and restaurants sell each month, by kind of business, from January 1992: the Census
Bureau's Monthly Retail Trade Survey, both as sold (not seasonally adjusted) and seasonally adjusted, US totals only.

## The data

One Parquet file, `mrts_cells.parquet`: every cell of the Census workbook `mrtssales92-present.xlsx` (the
17 Nov 2026 release, January 1992 to September 2026, September 2026 preliminary), one row per sheet, row and column
(0-based from A1), with the cell's text and, for numbers, its value. All 52,263 non-empty cells of the 35 year sheets
were checked against the original workbook and are identical. `views.sql` reads the year sheets the way the original
model does: month columns picked by their header, kind lines under the NOT ADJUSTED and ADJUSTED sections, (S)
suppressed and (NA) not-available cells kept with a blank `sales_usd`. That gives 42,534 cells, 64 kinds of business
and 417 months. Census prints millions of dollars; `sales_usd` is dollars.

The kind lines nest (441 holds 4411, which holds 44111) and include totals ("Retail sales, total", the "excl." lines),
so adding every line counts the same sales several times. The thirteen three-digit lines 441-448, 451-454 and 722
(`include_in_total`) together make up the published grand total exactly, with nothing left over.

Downloaded from Hugging Face `jonsandmann/census-retail` at revision `56edf9499bb84d1f88aa52eb963faa824ad88387`; every file is checked by sha256 (`data/sources/census-retail.json`).

## Tables

| Table (view) | Key | What it holds | Columns |
|---|---|---|---|
| `adjustment` | adjustment | The two series Census publishes for every month: Not seasonally adjusted (what was sold) and Seasonally adjusted (adjusted for seasonal variation, holiday and trading-day differences, not for price changes). They are the same sales measured twice, so the metrics read one at a time: with no selection they read Not seasonally adjusted, with both selected they are blank. | `adjustment`, `adjustment_sort` |
| `date` | date | Calendar, one row per day from 1 January 1992 (the workbook's first month) to 31 December 2026 (the snapshot's year). Census data is monthly, so facts land on the first day of each month. | `date`, `year`, `quarter`, `quarter_number`, `year_quarter`, `year_quarter_number`, `month`, `month_short`, `month_number`, `year_month`, `year_month_sort`, `month_start` |
| `fact_retail_sales` | none | Fact table: U.S. retail and food services sales from the Census Bureau's Monthly Retail Trade Survey (mrtssales92-present.xlsx). Grain: kind of business x month x adjustment (not seasonally adjusted, seasonally adjusted), U.S. total only. The kind lines nest (441 holds 4411, which holds 44111) and include totals, so summing every row multiplies sales: Sales adds only the thirteen lines that partition the total, and the Line metrics read one published line at a time. Analysis goes through the metrics and the Date, Kind and Adjustment dimensions. | `date`, `kind_key`, `adjustment`, `include_in_total`, `sales_usd`, `preliminary`, `cell_status` |
| `kind` | kind_key | Kind of business: every line the Monthly Retail Trade workbook publishes, 64 in the November 2026 file. NAICS lines nest (441 > 4411 > 44111) and the uncoded lines are totals or "excl." aggregates, so only the thirteen lines with Include In Total add up; Parent Code and Level describe the nesting. Built from the workbook itself, so labels follow Census. | `kind_key`, `kind`, `kind_code`, `kind_name`, `kind_sort`, `kind_type`, `include_in_total`, `parent_code`, `parent_kind`, `level` |

Relationships (many to one): `fact_retail_sales.date` to `date.date`; `fact_retail_sales.kind_key` to `kind.kind_key`; `fact_retail_sales.adjustment` to `adjustment.adjustment`.

`views.sql` also has a helper view, `mrts_cells` (every kind x month x adjustment cell with the kind's
code, name, sheet and row), which `fact_retail_sales` and `kind` are built from, as in the original model's shared
query. `kind.parent_code` is the longest shorter prefix of a line's (first) code that the workbook publishes (44111 is
in 4411, 4541 in 454). The calendar runs from 1 January 1992 to 31 December 2026.

## Metrics

Each is plain SQL over the tables above (`table.column`), in OSI's portable SQL.

| Metric | SQL | What it means |
|---|---|---|
| `sales` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total)` | Retail and food services sales in dollars, adding only the thirteen kind lines that partition the published total (441-448, 451-454, 722). With no kind filter it equals Census's "Retail and food services sales, total"; for a line outside the thirteen it is blank, so use line_sales there. Pick one adjustment in the question (adjustment.adjustment): unlike the original measure, this one does not fall back to the not seasonally adjusted series when none is picked, and with both picked it counts the same sales twice. |
| `sales_millions` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total) / 1000000` | Sales in millions of dollars, the unit Census prints. Pick one adjustment in the question (adjustment.adjustment): unlike the original measure, this one does not fall back to the not seasonally adjusted series when none is picked, and with both picked it counts the same sales twice. |
| `line_sales` | `SUM(fact_retail_sales.sales_usd)` | Sales of one published kind line, in dollars, exactly as Census prints it (the line already includes its children). Ask it for one kind line at a time (group or filter by kind.kind_key): the lines nest, so over several lines it adds the same sales more than once, where the original measure is blank. Pick one adjustment in the question (adjustment.adjustment): unlike the original measure, this one does not fall back to the not seasonally adjusted series when none is picked, and with both picked it counts the same sales twice. |
| `line_sales_millions` | `SUM(fact_retail_sales.sales_usd) / 1000000` | Line sales in millions of dollars, the unit Census prints. One kind line at a time, as line_sales. Pick one adjustment in the question (adjustment.adjustment): unlike the original measure, this one does not fall back to the not seasonally adjusted series when none is picked, and with both picked it counts the same sales twice. |
| `not_adjusted_sales` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total AND fact_retail_sales.adjustment = 'Not seasonally adjusted')` | Sales from the not seasonally adjusted series, whatever adjustment is selected: what was actually sold, over the thirteen additive lines. The original measure reads the one kind line instead when exactly one is selected; here, for one line, use line_sales filtered to the not adjusted series. |
| `seasonally_adjusted_sales` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total AND fact_retail_sales.adjustment = 'Seasonally adjusted')` | Sales from the seasonally adjusted series (adjusted for seasonal variation, holiday and trading-day differences; not for price changes), whatever adjustment is selected, over the thirteen additive lines. For one kind line, use line_sales filtered to the adjusted series. |
| `seasonal_factor` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total AND fact_retail_sales.adjustment = 'Not seasonally adjusted') / NULLIF(SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total AND fact_retail_sales.adjustment = 'Seasonally adjusted'), 0)` | Not adjusted sales divided by seasonally adjusted sales over the thirteen additive lines: above 1 when the month sells more than its adjusted level (December), below 1 when less. The ratio of the two published series, not Census's official factor files. |
| `preliminary_sales` | `SUM(fact_retail_sales.sales_usd) FILTER (WHERE fact_retail_sales.include_in_total AND fact_retail_sales.preliminary)` | Sales in months Census still marks preliminary, (p) in the month header; revised in the next release. Pick one adjustment in the question (adjustment.adjustment): unlike the original measure, this one does not fall back to the not seasonally adjusted series when none is picked, and with both picked it counts the same sales twice. |
| `kinds_in_total` | `NULLIF(COUNT(DISTINCT fact_retail_sales.kind_key) FILTER (WHERE fact_retail_sales.include_in_total = TRUE AND fact_retail_sales.cell_status = 'Published'), 0)` | Kind lines counted in Sales that have a published figure in context. Should be 13 for any month: a completeness check on the double-counting guard. |
| `suppressed_cells` | `NULLIF(COUNT(*) FILTER (WHERE fact_retail_sales.cell_status = 'Suppressed'), 0)` | Cells Census withheld, marked (S): the estimate did not meet publication standards. Stored blank, never zero. |
| `not_available_cells` | `NULLIF(COUNT(*) FILTER (WHERE fact_retail_sales.cell_status = 'Not available'), 0)` | Cells Census marked (NA), not available (mostly seasonally adjusted lines that are not adjusted). Stored blank, never zero. |
| `months_in_scope` | `NULLIF(COUNT(DISTINCT fact_retail_sales.date), 0)` | Number of distinct months with data in the rows asked about. A full year has 12. |

## What OSI can't express here

OSI metrics are plain aggregates over the rows a query asks about. The original model leans on knowing
what a report has selected (one adjustment or none, one kind line or several), which OSI cannot see. Where a plain
aggregate gives the same number for a sensible question, the metric is kept with a note on how to ask it; the rest
are left out. A question that needs one is answered in SQL directly (the tasks' gold SQL shows how).

- **Sales in adjustment** (left out), and the default behind **Sales**, **Sales millions**, **Line sales**, **Line sales millions** and **Preliminary sales** (kept, closest form): the original reads the not seasonally adjusted series when no adjustment is picked and is blank when both are. OSI cannot look at what the question selected, so these metrics need one adjustment picked; with both they count the same sales twice.
- **Line sales** guard (kept, closest form): the original is blank unless exactly one kind line is selected, so nested lines are never added. Here `line_sales` is a plain sum: ask it one kind line at a time.
- **Not adjusted sales**, **Seasonally adjusted sales**, **Seasonal factor** (kept for the thirteen additive lines only): the original switches to the one kind line when exactly one is selected. For one line, use `line_sales` with the adjustment filtered.
- **Share of retail and food services** and **Share of parent** (left out): both divide by another kind line's sales in the same months (the headline total, or the line's parent), which means stepping outside the rows the question asks about.
- **Sales YTD**, **Line sales YTD** (left out): need a running total over dates.
- **Sales prior year**, **Line sales prior year**, **Sales prior month** and the changes built on them, **Sales YoY %**, **Line sales YoY %**, **Sales month to month %** (left out): OSI has no way to shift the months a metric is evaluated over.
- **Last Data Date** (left out): the latest month in the whole workbook, whatever the question filters.

## Data licence

Public domain: a work of the US government (U.S. Census Bureau, Monthly Retail Trade Survey). Cite "U.S. Census Bureau, Monthly Retail Trade". (https://huggingface.co/datasets/jonsandmann/census-retail/blob/56edf9499bb84d1f88aa52eb963faa824ad88387/README.md)
