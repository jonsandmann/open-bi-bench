# Restaurant inspections

Food-safety inspections from ten health departments, put into one shape: nine in the US (New York City, Chicago,
King County WA, Austin TX, Montgomery County MD, Delaware, Marin County CA, New York State outside NYC, Boston) and
Toronto. Each row is one visit by an inspector: when, where, what kind of visit, how many violations and critical
violations were found, and the department's own verdict. A second table holds each violation cited. Inspections run
from January 2023 to late November 2026 (Delaware has two dated December 2026).

Each department keeps its own rulebook. A Boston "fail", a King County "Unsatisfactory" and a Toronto closure are
different events, and what counts as "critical" differs too, so compare places on what inspectors found (critical
violations per inspection, rates at 3+ critical violations), not on published verdicts. Austin publishes a score only,
no violations: its violation count is a placeholder 0, so it is left out of every per-inspection violation figure.

Data: Hugging Face [`jonsandmann/restaurant-inspections`](https://huggingface.co/datasets/jonsandmann/restaurant-inspections),
pinned in `data/sources/restaurant-inspections.json`.

## Tables

| Table | One row per | What |
|---|---|---|
| `fact_inspection` | inspection (582,036) | date, jurisdiction, establishment, type, verdict, violation and critical counts, burden score, days since the previous visit |
| `fact_violation` | violation cited (1,181,038) | its inspection, common category, critical or not, the jurisdiction's own code, points |
| `establishment` | establishment (147,445) | name, address, facility type, and whether it is one of 18 tracked national chains; inspections with no id point to a `<jurisdiction>:(unknown)` row |
| `jurisdiction` | jurisdiction (10) | name, country, scoring system, what its worst verdict means, what it calls critical, whether it publishes violations and verdicts, when its data starts |
| `outcome` | jurisdiction + published verdict (64) | the verdict as published, a common tier 1 to 3 (blank when none), whether it closed the place |
| `violation_category` | category (15) | the common categories every code is mapped to, and whether each is an FDA risk factor |
| `violation_code` | jurisdiction + code (1,051) | each jurisdiction's own violation codes with their first published description |
| `inspection_type` | type (5) | routine, re-inspection, complaint, pre-opening, other |
| `critical_band` | band (4) | none, 1, 2, 3 or more critical violations |
| `critical_flag` | flag (2) | Critical, Not critical |
| `visit_kind` | kind (2) | first visit, or follow-up within 60 days of an earlier visit to the same place |
| `date` | day, 2023 to 2026 | year, quarter, month, season |

Inspections join to every dimension; violations join to their inspection, so a date or jurisdiction filter reaches
violations through it.

## Metrics

All are counted on `fact_inspection` unless they say otherwise. "Publishing" means `jurisdiction.publishes_violations`
(every jurisdiction but Austin). A count of nothing is blank, not 0.

| Metric | SQL |
|---|---|
| inspections | `NULLIF(COUNT(fact_inspection.inspection_key), 0)` |
| inspections_with_violation_data | inspections where `jurisdiction.publishes_violations` |
| establishments_inspected | `COUNT(DISTINCT fact_inspection.establishment_key)` |
| inspections_per_establishment | inspections / establishments inspected |
| follow_up_share | inspections with `visit_kind_key = 2` / inspections |
| share_with_no_violation | publishing inspections with `COALESCE(violation_count, 0) = 0` / publishing inspections |
| average_burden_score | `AVG(fact_inspection.burden_score)` |
| inspections_with_3_plus_criticals | publishing inspections with `critical_band_key = 3` |
| share_with_3_plus_criticals | that / publishing inspections |
| inspections_with_a_verdict | inspections with `outcome.tier IS NOT NULL` |
| re_inspection_rate_at_3_plus_criticals | rated inspections at 3+ criticals with `outcome.tier >= 2` / rated inspections at 3+ criticals |
| closures | inspections with `outcome.closed` |
| closure_rate | closures / rated inspections |
| closure_rate_at_3_plus_criticals | closures at 3+ criticals / rated inspections at 3+ criticals |
| published_outcome | rated inspections with `outcome.tier = 3` / rated inspections (not comparable across jurisdictions) |
| last_inspection_date | `MAX(fact_inspection.inspection_date)` (see below) |
| violations | `COUNT(*)` on `fact_violation` |
| critical_violations | violations with `critical_flag = 'Critical'` |
| critical_share_of_violations | critical violations / violations |
| violations_per_inspection | `COALESCE(AGG(fact_violation.violations), 0) / AGG(fact_inspection.inspections_with_violation_data)` |
| critical_violations_per_inspection | the same with critical violations: the headline comparable figure |
| inspections_citing | `COUNT(DISTINCT fact_violation.inspection_key)` |
| share_of_inspections_citing | inspections citing / publishing inspections |

The exact expressions are in `restaurant-inspections.osi.yaml`. The ratios across the two fact tables use OSI's
`AGG(dataset.metric)`, so each side is counted on its own table and violations never multiply inspections.

## What OSI can't express here

- **Last inspection date ignores every filter** in the original model (it is the latest date in the whole data,
  4 December 2026). An OSI metric can't step outside the query's filters, so `last_inspection_date` is the latest
  date in whatever is being filtered.
- **Inspections prior year** and **inspections year-on-year change**: the original shifts the query's dates back one
  year (up to the last inspection date). OSI has no time shifting. Left out; compute it by querying each year.
- **Critical violations per inspection prior year** and **its change**: the same reason. Left out.
- **Chain critical per inspection** and **independent critical per inspection**: each applies a filter on the
  establishment's chain flag to both a violation count and an inspection count. `AGG(...)` can't take a filter, and
  writing both counts in one expression would join violations to inspections and double count. Left out; filter on
  `establishment.is_chain` in the query instead.
- **Chain ratio**: the two figures above divided, and blank unless exactly one jurisdiction is in view. OSI can't
  test what the query is filtered to. Left out.
- **Attribution**: a fixed sentence, not a number. Left out; the attribution owed is in the data licence below.
- Blanks: the original treats a blank violation count as 0 in filters; the SQL says so with `COALESCE`. Sort orders,
  hidden columns and number formats have no OSI form and are not carried.

## Data licence

The joined database is under the Open Database License (ODbL) 1.0, because Marin County's input is ODbL
(https://opendatacommons.org/licenses/odbl/1-0/). Each input keeps its own terms, listed in the dataset card: most are
public domain; New York City's are the NYC Open Data Terms of Use; Chicago's rows come with the City of Chicago
disclaimer; Toronto's need the attribution "Contains information licensed under the Open Government Licence –
Toronto"; Marin's: "Contains information from the County of Marin, made available under the ODbL".
