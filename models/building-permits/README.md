# Building permits

Building permits from nine US cities and counties, put into one shape: Seattle, New York, Chicago, San Francisco,
Los Angeles, Austin, Boston, New Orleans and Montgomery County, MD. 1,337,277 permits applied for or issued from
2023 to 24 Nov 2026 (2026 is year to date), each in one of 14 common categories (new homes, alterations, demolition,
trades, solar and EV...). Each permit has up to three dates: filed, issued and finaled. Counts go by the issue date
unless a question says otherwise (that is how the Census Bureau counts permits).

Data: [jonsandmann/building-permits](https://huggingface.co/datasets/jonsandmann/building-permits) on Hugging Face,
the file `permits_slim.parquet`, pinned in `data/sources/building-permits.json`.

## Tables

| Table | One row per | What it holds |
|---|---|---|
| `fact_permit` | permit | jurisdiction, category, work and use class, status, the three dates, units published, the housing-unit count, declared value, days from filing to issue |
| `issue_date`, `apply_date`, `final_date` | day, 2022 to 2026 | the same calendar three times, one for each date on a permit (year, quarter, month) |
| `jurisdiction` | city or county (9) | population (Census 2024), whether it publishes a usable housing-unit count, its data licence |
| `category` | category (14) | display name and work class |
| `work_class`, `use_class`, `status` | value | labels and sort order |

## Rules the numbers rest on

- **Housing units are counted once.** Austin copies one project's unit count onto every related permit;
  `housing_units_contribution` keeps one copy. Los Angeles mixed-use apartment buildings filed as commercial are
  counted as new homes. Never sum `units_added` for housing.
- **Three places have no usable housing-unit count.** Boston and New Orleans publish none, and Montgomery County only
  a placeholder of 1 per house. Their housing units are blank (not zero). The file holds 0 for Boston and New Orleans
  and the placeholder for Montgomery County, so `views.sql` sets all three to blank, as the original model does.
- **No filing date, no same-day issue.** A permit without both dates has no `days_apply_to_issue` and is neither a
  same-day issue nor counted in the share's denominator.
- **Philadelphia is not here.** The original model had ten jurisdictions; Philadelphia's data carries no reuse
  licence, so the public file leaves it out. All other permits are the same as in the original.

## Metrics

The metrics sit on `fact_permit` (from the reviewed OSI twin of the original model). Two blank rules are written into
the SQL so the numbers match the original: a count of no rows is blank, not 0 (`NULLIF(COUNT(...), 0)`), and a
permit with no filing-to-issue span is never a same-day issue.

| Metric | What it means | SQL |
|---|---|---|
| `permits` | Permits in context, every category and jurisdiction. A permit is not the same unit everywhere (NYC issues one work permit per trade per job; Seattle's file holds no trades), so compare categories. | `NULLIF(COUNT(*), 0)` |
| `housing_units` | Net dwelling units on new homes, Census BPS convention (issue date). Austin related permits that copy the same unit count onto every building permit under one master (phases, fire areas, amenity buildings, identical descriptions on 2–4 permits) count once. Los Angeles mixed-use apartment buildings filed as Bldg-New Commercial Apartment are included. Boston, New Orleans and Montgomery County publish no usable unit counts (blank here: Montgomery's 1-per-house proxy, which counts nothing for multifamily, is not loaded). Alteration conversions are excluded, matching BPS. | `SUM(housing_units_contribution)` |
| `units_in_200_plus_permits` | Housing units on permits of 200 or more units. The numerator of Share of units in 200+ permits. | `SUM(housing_units_contribution) FILTER (WHERE units_added >= 200)` |
| `share_of_units_in_200_plus_permits` | Share of Housing Units that sit on permits of 200 or more units (towers). New York 41% in 2023–2025; Los Angeles 4%. | `SUM(housing_units_contribution) FILTER (WHERE units_added >= 200) / NULLIF(SUM(housing_units_contribution), 0)` |
| `median_days_apply_to_issue` | Median calendar days from application to issue for rows that have both dates and issue on or after apply. FINDINGS.md reports this on new residential by issue year. | `MEDIAN(days_apply_to_issue)` |
| `same_day_issue_share` | Share of permits in context issued the same day they were filed (Days Apply To Issue == 0), over permits that have both dates. Uses == because in DAX BLANK = 0 is true: permits with no apply-to-issue span must not count as same-day. | `COUNT(*) FILTER (WHERE days_apply_to_issue = 0) / NULLIF(COUNT(*) FILTER (WHERE days_apply_to_issue IS NOT NULL), 0)` |
| `valuation_usd` | Declared job value, US dollars, excluding Austin (the field is copied onto trades and is unusable) and values outside 1 .. 2 billion (NYC $1,000 placeholders and a handful of overflows). Self-declared and nominal; within-city trends are sounder than cross-city levels. | `SUM(valuation_usable)` |
| `new_construction_valuation` | New-construction declared value: Valuation USD on new residential and new non-residential only. | `SUM(valuation_usable) FILTER (WHERE category_key IN ('new_residential', 'new_nonresidential'))` |
| `last_issue_date` | Last issue date in context, used by the prior-year measures. | `MAX(issued_date)` |
| `applications` | Permits that have an application date in context (Apply Date). Boston publishes issued permits only. | `NULLIF(COUNT(*) FILTER (WHERE applied_date IS NOT NULL), 0)` |
| `finaled_permits` | Permits that have a final / certificate date in context (Final Date). Recent years are incomplete by construction. | `NULLIF(COUNT(*) FILTER (WHERE final_date IS NOT NULL), 0)` |

## What OSI can't express here

Six of the original model's 17 measures have no OSI SQL. They are kept in the OSI file with their original
Power BI formula only, and the reason:

- **Prior year and year-over-year** (`permits_prior_year`, `permits_yoy_pct`, `housing_units_prior_year`,
  `housing_units_yoy_pct`): these shift the date filter back one year, up to the last issue date loaded. OSI has no
  time functions of that kind, and a metric cannot move the query's date filter. Compute them with two queries (this
  year and last year over the same days). The two YoY measures depend on the prior-year ones, so they go too.
- **Housing units per 1,000 residents per year** (`housing_units_per_1_000_per_year`): blank unless exactly one
  jurisdiction is selected, then divides by that jurisdiction's population and by the number of issue years that
  have housing units. It needs that "one jurisdiction only" guard and fields from two other tables, which a metric
  on the permits table cannot reach. By hand: `sum(housing_units_contribution) * 1000.0 / (years with units *
  population)` for one jurisdiction.
- **Attribution**: a fixed credit line, not a number; nothing to add up. The credit is in the data licence below.

Also worth knowing:

- `new_construction_valuation`: the original filters on the category table's work class ("new"); the OSI metric
  filters on the two category keys that work class covers (`new_residential`, `new_nonresidential`), which gives
  the same rows.
- Date tables: OSI has no "this is the calendar" role; `is_time` on the date fields is only a hint, and the three
  calendars (issue, apply, final) are separate tables joined to the three dates on a permit.

## Data licence

No single licence covers the data: each city's rows stay under its own terms. Seattle, Austin and Montgomery County:
public domain. New Orleans: CC0 1.0. San Francisco and Boston: ODC PDDL. New York: NYC Open Data Terms of Use.
Los Angeles: none stated. Chicago: City of Chicago Data Portal Terms of Use, which ask that this notice travel with
the data: "This dataset includes data that has been modified for use from its original source,
www.cityofchicago.org, the official website of the City of Chicago. The City of Chicago makes no claims as to the
content, accuracy, timeliness, or completeness of any of the data provided here. The data is subject to change at any
time. It is understood that the data provided is being used at one's own risk." The compilation (shared schema and
category mapping) is CC0 1.0. Population: US Census Bureau Vintage 2024, public domain. Full terms:
https://huggingface.co/datasets/jonsandmann/building-permits/blob/main/LICENSE.md
