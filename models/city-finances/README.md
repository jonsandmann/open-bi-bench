# City Finances

What US cities took in, spent, own and owe, read from each city's own audited annual financial report (the ACFR,
Annual Comprehensive Financial Report). 61 cities: the largest US cities, nine Washington cities near Bellevue and ten
of the next 20 largest. Each city has its latest fiscal year (2025 for most, 2024 for Bakersfield, Redmond and
Stockton) and the year before, taken from the same report's comparison column. Every figure points at the PDF and page
it came from, so any number can be checked against the report.

Values are whole US dollars. A fiscal year is named by the calendar year it ends in (Kansas City's ends 30 April, most
others 30 June, 30 September or 31 December).

## Tables

| Table | Rows | What |
|---|---|---|
| `fact_figure` | 4,285 | one figure for one city and fiscal year: its value, page and how it was read |
| `city` | 69 | the 61 cities in the data plus 8 attempted whose reports are not in it (`in_data` false); population and group |
| `figure` | 43 | the figures read: label, statement and section, in statement order |
| `report` | 122 | one per city and fiscal year: the PDF the figures came from |
| `year_position` | 2 | Latest (the city's newest report) or Prior (that report's comparison column) |
| `fiscal_year_end` | 1,096 | one row per day, 2023 to 2025; `year` is the fiscal year |

`fact_figure` joins to every other table (city_key, figure_id, report_key, year_position, fiscal_year_end = date).

Things to know:
- Compare cities on their latest report (`year_position = 'Latest'`). All of a city's figures come from that one
  report: its own year plus the comparison column. Net position is a balance, so never add two years of it.
- Each headline metric picks one figure. Never add a total to its parts.
- Expense lines are mapped by their labels, which cities name differently: compare totals freely, lines with care.
- Not in the data: New York, Philadelphia, Miami, Kent and Bothell (tables the reader can't read), and Everett,
  Indianapolis and Omaha, whose reports were read from the MSRB's EMMA site, whose terms forbid redistributing them.
  Chicago has no net-position figures. The other ten of the next 20 cities that were tried are not listed at all.
- `city_group` is one group per city: Seattle, on both lists, is a Top 50 US city. The model this was converted from
  had only two groups; the public data adds the next-20 cities, so they have their own group, `Next 20 US city`.

## Metrics

| Metric | SQL | What it means |
|---|---|---|
| `figure_value` | `SUM(fact_figure.value_usd)` | Sum of the figures in context, US dollars. Meaningful with one figure, or a set of lines from one section of one statement (put figure on rows); never across a total and its parts. |
| `total_revenues` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'rev_total')` | Total revenues of the primary government (governmental + business-type), from the condensed Changes in Net Position table. |
| `total_expenses` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'exp_total')` | Total expenses of the primary government, accrual basis (payroll, pension expense and depreciation in; capital outlay and debt principal out). |
| `revenues_less_expenses` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'rev_total') - SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'exp_total')` | Total revenues minus total expenses. Before transfers and special items, so not always the reported change in net position. |
| `net_position` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'np_total')` | Total net position: assets and deferred outflows less liabilities and deferred inflows. A stock: never add two years. |
| `unrestricted_net_position` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'np_unrestricted')` | Unrestricted net position. Negative in most large cities, usually because pension and OPEB liabilities sit there. |
| `total_assets` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'total_assets')` | Total assets from the condensed Net Position table (found for fewer cities; unchecked). |
| `total_liabilities` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'total_liabilities')` | Total liabilities from the condensed Net Position table (found for fewer cities; unchecked). |
| `net_pension_liability` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'net_pension_liability')` | Net pension liability, government-wide Statement of Net Position, primary-government total column (found for few city-years; unchecked). |
| `general_fund_balance` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'general_fund_balance')` | Total fund balance of the General Fund, Balance Sheet for Governmental Funds (unchecked). |
| `property_tax_revenue` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'rev_property_tax')` | Property tax line of general revenues. |
| `property_tax_share_of_revenues` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'rev_property_tax') / NULLIF(SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'rev_total'), 0)` | Property tax revenue over total revenues. Across several cities, a city without a property tax line still counts in the denominator. |
| `business_type_share_of_expenses` | `SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'exp_business_type_total') / NULLIF(SUM(fact_figure.value_usd) FILTER (WHERE fact_figure.figure_id = 'exp_total'), 0)` | Business-type activities expenses over total expenses: how much of the city runs as enterprises (Seattle City Light and utilities: 43%). |
| `figures_read` | `COUNT(fact_figure.row_id)` | Figure rows in context. |
| `cities_reporting` | `COUNT(DISTINCT fact_figure.city_key)` | Cities with at least one figure in context. |
| `hand_checked_figures` | `SUM(fact_figure.hand_checked)` | Figures a person read on the cited PDF page and found right. Every other figure is unchecked. |

## What OSI can't express here

The original model has 31 measures; these are not in the OSI file, or are there only in a simpler form:

- **Total Revenues Prior Year, Total Expenses Prior Year, Revenue Growth %, Expense Growth %**: each city's own prior
  fiscal year, found from the year in context, city by city. That is time intelligence over a changing context; OSI
  metrics are one aggregate over the rows in context. Write it as a self-join on the fiscal year in a query instead.
- **Share of Total Expenses, Share of Total Revenues**: a line over its statement's total with the figure filter
  removed from the denominator. OSI has no way to drop one filter for part of an expression.
- **Revenues, Expenses, Net Position, Unrestricted Net Position and Net Pension Liability per Resident**: divide by the
  population of only the cities that report the figure, and go blank when a city has more than one year in context.
  Population sits on `city`, one row per city, so it can't be summed through the fact rows without counting it many
  times.
- **Years per City**: a maximum over cities of a per-city count; OSI metrics don't nest aggregates.
- **Cities with Sums OK, Cities with Negative Unrestricted Net Position**: counts of cities that pass a test on another
  table or on a per-city total. OSI's filter may only use fields of the metric's own dataset.
- **Attribution**: a constant text, not a metric; it is in the model description.
- **Revenues less Expenses** is in the file, but the original is blank when either total is missing; the OSI version
  treats a missing total as nothing.

## Data and licence

Hugging Face [jonsandmann/city-finances](https://huggingface.co/datasets/jonsandmann/city-finances), pinned in
`data/sources/city-finances.json`. CC0 1.0 (public domain): the values are facts read from public audited reports,
and the populations are US Census Bureau Vintage 2024 estimates (public domain). Credit each city's annual report.
