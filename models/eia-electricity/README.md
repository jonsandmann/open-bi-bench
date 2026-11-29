# EIA electricity retail sales

How much electricity US utilities sell to homes, businesses, factories and transit in each state, every month
since January 2010: the money billed, the kilowatthours sold, the number of customer accounts, and the average price.
From the US Energy Information Administration's monthly survey of utilities (Form EIA-861M).

## The data

One Excel workbook, `sales_revenue.xlsx`, exactly as EIA published it on 24 Nov 2026 (the September 2026
release: January 2010 to September 2026; 2026 months are still marked Preliminary). Only the sheet `Monthly-States` is
read: the other sheets are territories, year-to-date and US totals, which would count the same sales twice. EIA's
Total column (the sum of the four sectors) is not loaded, and neither is its per-row price column (price is
recomputed from the sums). Revenue is stored in dollars (EIA's thousand dollars x 1,000) and sales in kilowatthours
(EIA's megawatthours x 1,000).

Downloaded from Hugging Face `jonsandmann/eia-electricity` at revision `4613f67cde873917afd0cc99e21c3a75355c9b7f`; every file is checked by sha256 (`data/sources/eia-electricity.json`).

## Tables

| Table (view) | Key | What it holds | Columns |
|---|---|---|---|
| `date` | date | Calendar, one row per day from 1 January 2010 (the file's first month) to 31 December 2026 (the snapshot's year). EIA data is monthly, so facts land on the first day of each month. | `date`, `year`, `quarter`, `quarter_number`, `year_quarter`, `year_quarter_number`, `month`, `month_short`, `month_number`, `year_month`, `year_month_sort`, `month_start` |
| `fact_retail_sales` | date, state_code, sector | Fact table: electricity retail sales by utilities to end-use customers, from EIA Form EIA-861M (sheet Monthly-States of sales_revenue.xlsx). Grain: state (50 states and DC) x month x sector, four sectors; EIA's Total column is not loaded. Analysis goes through the metrics below and the Date, State and Sector dimensions. | `date`, `state_code`, `sector`, `data_status`, `revenue_amount_usd`, `sales_amount_kwh`, `customer_count` |
| `sector` | sector | End-use sector the utility sold to, as EIA reports it on Form EIA-861M: Residential, Commercial, Industrial, Transportation. EIA's Total column is the sum of these four and is not loaded. | `sector`, `sector_sort` |
| `state` | state_code | The 50 US states and the District of Columbia, with US Census Bureau regions and divisions. A static list entered in the model (not from EIA). DC is South / South Atlantic. | `state_code`, `state_name`, `census_region`, `census_division` |

Relationships (many to one): `fact_retail_sales.date` to `date.date`; `fact_retail_sales.state_code` to `state.state_code`; `fact_retail_sales.sector` to `sector.sector`.

`views.sql` reads the workbook with DuckDB's `excel` extension (`INSTALL excel; LOAD excel;` at the top
of the file). `INSTALL` downloads it once; after that it loads with no network. The state list (with Census regions and
divisions), the four sectors and the daily calendar (1 Jan 2010 to 31 Dec 2026) are written into the views.

## Metrics

Each is plain SQL over the tables above (`table.column`), in OSI's portable SQL.

| Metric | SQL | What it means |
|---|---|---|
| `revenue` | `SUM(fact_retail_sales.revenue_amount_usd)` | Dollars utilities billed retail customers for electricity (EIA publishes thousand dollars; the model stores dollars). |
| `sales_kwh` | `SUM(fact_retail_sales.sales_amount_kwh)` | Kilowatthours of electricity sold to retail customers (EIA publishes megawatthours; the model stores kWh). |
| `sales_mwh` | `SUM(fact_retail_sales.sales_amount_kwh) / 1000` | Retail sales in megawatthours, the unit EIA publishes. Same quantity as Sales kWh. |
| `price_cents_per_kwh` | `(SUM(fact_retail_sales.revenue_amount_usd) / NULLIF(SUM(fact_retail_sales.sales_amount_kwh), 0)) * 100` | Average retail price in cents per kilowatthour: revenue divided by sales, recomputed from the sums (EIA's published price column is the same ratio per row, so averaging it would be wrong). |
| `average_customers` | `SUM(fact_retail_sales.customer_count) / NULLIF(COUNT(DISTINCT fact_retail_sales.date) FILTER (WHERE fact_retail_sales.customer_count IS NOT NULL), 0)` | Customer accounts averaged over the months with data in the rows asked about: each month's accounts (added across states and sectors) averaged across months. Equals Customers for one month. The denominator of the per-customer metrics, so a year divides by its average customer base, not December's. |
| `revenue_per_customer` | `SUM(fact_retail_sales.revenue_amount_usd) * COUNT(DISTINCT fact_retail_sales.date) FILTER (WHERE fact_retail_sales.customer_count IS NOT NULL) / NULLIF(SUM(fact_retail_sales.customer_count), 0)` | Revenue per customer account: revenue in the rows asked about divided by Average customers. For one month it is the average monthly bill; for a whole year, the average annual bill; for a year in progress, the bill so far (Months in scope says how many months). |
| `sales_per_customer_kwh` | `SUM(fact_retail_sales.sales_amount_kwh) * COUNT(DISTINCT fact_retail_sales.date) FILTER (WHERE fact_retail_sales.customer_count IS NOT NULL) / NULLIF(SUM(fact_retail_sales.customer_count), 0)` | Kilowatthours sold per customer account: sales in the rows asked about divided by Average customers. For one month it is average monthly use; for a whole year, annual use; for a year in progress, use so far (Months in scope says how many months). |
| `months_in_scope` | `NULLIF(COUNT(DISTINCT fact_retail_sales.date), 0)` | Number of distinct months with data in the rows asked about. A completeness check: a full year has 12. |
| `preliminary_months` | `NULLIF(COUNT(DISTINCT fact_retail_sales.date) FILTER (WHERE fact_retail_sales.data_status = 'Preliminary'), 0)` | Months in the rows asked about that EIA still marks Preliminary (estimates revised when the annual EIA-861 survey is final). |

## What OSI can't express here

OSI metrics are plain aggregates over the rows a query asks about. These measures of the original model
need something more (moving the date filter, reading the whole table regardless of the question, or taking only the
last month), so they are left out. A question that needs one is answered in SQL directly (the tasks' gold SQL shows
how).

- **Customers** (accounts in the last month asked about): customer counts are a monthly snapshot, so they add across states and sectors but not across months. OSI has no 'last period only' aggregate; `SUM(customer_count)` would count every account once a month. Use `average_customers` for per-customer figures, or filter to one month.
- **Share of US sales** (a state's share of the US, sector and period kept) and **Share of state sales** (a sector's share of its state's sales): both divide by a total that ignores part of the question (all states, or all sectors). An OSI metric cannot step outside the rows it is asked about.
- **Sales YTD kWh** and **Revenue YTD** (January to the selected month): need a running total over dates, which OSI metrics cannot do.
- **Sales prior year kWh**, **Revenue prior year**, **Price prior year cents per kWh** (the same months a year earlier, stopping at the last month with data) and the three changes built on them, **Sales YoY %**, **Revenue YoY %** and **Price YoY cents**: OSI has no way to shift the period a metric is evaluated over.
- **Sales latest month kWh** (sales in the latest month among the rows asked about): needs the maximum date first and then a sum over that month only.
- **Last Data Date** (the latest month in the whole file): reads the whole table whatever the question filters.

## Data licence

Public domain: a work of the US government (US Energy Information Administration, Form EIA-861M). EIA asks that you name it as the source, e.g. "Source: U.S. Energy Information Administration, Form EIA-861M, Sales and Revenue (retrieved 25 Nov 2026)". (https://www.eia.gov/about/copyrights_reuse.php)
