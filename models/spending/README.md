# Spending: eight cities' checkbooks

What eight large US cities paid out, line by line, from their open checkbooks: Chicago, Los Angeles, San Francisco,
Austin, Dallas, Kansas City, Cincinnati and Boston. Each line says who was paid, how much, when, by which department,
and which common government function it falls under (public safety, transportation and so on). A shared payee name
joins the same company across cities, so you can ask which companies several cities pay.

The data covers each city's two latest complete fiscal years as of 24 Nov 2026 (Dallas: one): 3,558,279 payment lines,
$100.4 billion. Amounts are US dollars as published; a negative line is a reversal, refund or void. Totals match each
city's own portal to the cent.

Things to know before you compare cities:
- Fiscal years end in different months (June, September or December) and are named by the year they end in. Chicago
  and Kansas City are calendar years.
- Not every city holds the same years: Dallas has FY2026 only, Chicago and Kansas City FY2024 and FY2025, the rest
  FY2025 and FY2026.
- San Francisco's lines have no payment date, so whole-year comparisons use the fiscal year, not the calendar.
- A checkbook is cash paid to outside payees. It has no payroll, but it does include pension funds, health plans, debt
  payments and money passed on to other governments. "Vendor spending" leaves those out.
- Payees the cities' data named as possible individuals are redacted in the public file. They all share one payee name,
  REDACTED_POSSIBLE_INDIVIDUAL (211,631 lines, $479M), so count companies with care.
- Atlanta, which the original model had, is not in the public data: Atlanta states no licence for its checkbook.

## Tables

| table | one row per | what |
|---|---|---|
| `fact_payment` | payment line | city, fiscal year, payment date, amount, payee, department, function, and whether the line counts as vendor spending |
| `city` | city (8) | name, state, when its fiscal year ends, which years are loaded, Census 2024 population, a note on its data |
| `fiscal_year` | fiscal year (2024 to 2026) | the year and its label |
| `date` | day, 2023 to 2026 | calendar for the payment date: year, quarter, month |
| `vendor` | payee (38,067) | the shared payee name, whether it is a pass-through (bank, pension or health plan, another government), and how many cities paid it |
| `department` | city and department | the department as the city publishes it (not comparable across cities) |
| `function` | function (17) | the common function and the annual-report line it matches |

A line is **vendor spending** when its function is not "benefits, debt and non-departmental", it has a payee, and the
payee is not on the pass-through list (names with BANK, TRUST, PENSION, RETIREMENT, INSURANCE, HEALTH PLAN, PAYROLL,
TREASURER, STATE OF, COUNTY OF and similar).

## Metrics

| metric | SQL | what |
|---|---|---|
| spending | `SUM(fact_payment.amount)` | net dollars paid out, reversals included |
| payment_lines | `COUNT(*)` | payment lines (the grain differs by city, so compare dollars) |
| reversals | `SUM(fact_payment.amount) FILTER (WHERE fact_payment.amount < 0)` | the negative lines |
| unmapped_share | `COALESCE(SUM(ABS(fact_payment.amount)) FILTER (WHERE fact_payment.function = 'unmapped'), 0) / NULLIF(SUM(ABS(fact_payment.amount)), 0)` | share of dollars no function could be found for |
| spending_per_resident | `CASE WHEN COUNT(DISTINCT fact_payment.city) = 1 THEN SUM(fact_payment.amount) / NULLIF(MAX(city.population), 0) END` | spending over the city's population, for one city; not per year |
| vendor_spending | `SUM(fact_payment.amount) FILTER (WHERE fact_payment.vendor_spend = 1)` | spending to outside payees |
| payees | `COUNT(DISTINCT fact_payment.vendor_key) FILTER (WHERE fact_payment.vendor_spend = 1)` | payees with vendor spending |
| cities_paying | `COUNT(DISTINCT fact_payment.city) FILTER (WHERE fact_payment.vendor_spend = 1)` | cities with vendor spending |
| multi_city_vendors | `COUNT(DISTINCT fact_payment.vendor_key) FILTER (WHERE fact_payment.vendor_spend = 1 AND vendor.cities_paid >= 3)` | payees three or more cities paid |
| multi_city_vendor_spending | `SUM(fact_payment.amount) FILTER (WHERE fact_payment.vendor_spend = 1 AND vendor.cities_paid >= 3)` | vendor spending to those payees |
| multi_city_vendor_share | the line above divided by vendor_spending | their share of vendor spending |

## What OSI can't express here

- **Top 10 and top 100 payee share** are left out. They rank payees within whatever is being looked at and sum the
  top ones; an OSI metric is one aggregate and can't rank inside itself.
- **Spending in the prior fiscal year** and **year-over-year change** are left out. They move the fiscal-year filter
  back one year; an OSI metric can't change the filter it is evaluated under.
- **Spending per resident** is close but not the same. The original is blank unless exactly one city is selected;
  the OSI version is blank unless the payments in view come from exactly one city.
- **Attribution** is left out: it is a fixed sentence, not a calculation. The credit lines are in the licence below.

## Data and licence

Hugging Face dataset `jonsandmann/city-vendor-payments`, pinned in `data/sources/spending.json`. There is no single
licence: each city's rows keep that city's terms. Austin, Cincinnati and Kansas City are public domain; San Francisco
and Boston ODC PDDL; Los Angeles CC BY 4.0 (credit the Los Angeles City Controller); Dallas ODC-BY 1.0 (credit the City
of Dallas). Chicago's rows are under the City of Chicago Data Portal Terms of Use, and this notice must travel with
them: "This dataset includes data that has been modified for use from its original source, www.cityofchicago.org, the
official website of the City of Chicago. The City of Chicago makes no claims as to the content, accuracy, timeliness,
or completeness of any of the data provided here. The data is subject to change at any time. It is understood that the
data provided is being used at one's own risk." The compilation and derived columns are CC0 1.0. Full terms:
https://huggingface.co/datasets/jonsandmann/city-vendor-payments/blob/main/LICENSE.md
