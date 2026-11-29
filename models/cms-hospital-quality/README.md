# CMS Hospital Quality

How good US hospitals are, as the Centers for Medicare & Medicaid Services (CMS) publish it on Care Compare: each
hospital's overall star rating (1 to 5) with the counts behind it, and each hospital's results on 20 complications and
deaths measures (death rates, surgical complications, patient-safety indicators) with CMS's verdict on how it compares
with the national rate. One catalog release: 12 November 2026.

## The data

Two files from the CMS Provider Data Catalog, converted to Parquet with every field kept as text
(Hugging Face [`jonsandmann/cms-hospital-quality`](https://huggingface.co/datasets/jonsandmann/cms-hospital-quality)):

- `general-information.parquet`: Hospital General Information (CMS dataset `xubh-q36u`), one row per hospital,
  5,435 rows.
- `complications-and-deaths.parquet`: Complications and Deaths - Hospital (CMS dataset `ynj2-r877`), one row per
  hospital and measure, 95,740 rows (4,787 hospitals x 20 measures), 51,682 with a published score.

Rules the numbers rest on:

- **"Not Available" is not zero.** CMS writes `Not Available` (and `Not Applicable` for the PSI 90 denominator) in
  number fields. The views turn those into NULL, so averages skip them and counts don't count them.
- **Every hospital in the complications file has a row for every measure**, scored or not. Counting rows or
  hospitals with a row is not the same as counting hospitals with a score.
- **The comparison is often missing.** `compared_to_national` is `Not Available` on 61,885 of 95,740 rows, including
  every 30-day death-rate row. That is never "no different from national".
- **Scores are on different scales** (death rates near 12 per 100, PSI 90 a ratio near 1), and lower is better for
  every measure. Average a score within one measure only.
- **Performance windows differ by measure** (for example 1 Jul 2022 to 30 Jun 2025 for the death rates). The star
  rating has no window.

## Tables

| View | Rows | Key | What |
|---|---|---|---|
| `fact_measure_result` | 95,740 | facility, measure, window, release | one hospital's result on one measure: score, denominator (eligible cases), interval estimate, comparison with national, footnote |
| `fact_overall_rating` | 5,435 | facility, release | the overall star rating and CMS's counts of mortality, safety and readmission measures scored better, no different or worse |
| `hospital` | 5,435 | `facility_id` | name, type, ownership, emergency services, birthing-friendly flag, address, city, ZIP, county, state code and name |
| `quality_measure` | 20 | `measure_id` | measure name and family (Mortality, Surgical complication, Patient safety) |
| `performance_date` | one per day, 2022 to 2026 | `date` | calendar for the end of the performance window |
| `release_date` | one per day, 2022 to 2026 | `date` | calendar for the catalog release |

Results link to `hospital`, `quality_measure`, `performance_date` (by the window's end date) and `release_date`;
ratings link to `hospital` and `release_date`.

## Metrics

All 26 are in `cms-hospital-quality.osi.yaml` with their descriptions. Two rules from the original carry into the
SQL: a count over no rows is blank there and 0 in SQL, so every count is wrapped in `NULLIF(..., 0)`; and a share
of nothing is blank. Only 4 of them match the original under every filter (`latest_result_release`,
`latest_release_date`, `hospitals`, `birthing_friendly_hospitals`); the other 22 match it on this data, which has one
release (see below).

| Metric | SQL |
|---|---|
| `latest_result_release` | `MAX(fact_measure_result.release_date)` |
| `results` | `NULLIF(COUNT(fact_measure_result.facility_id), 0)` |
| `hospitals_with_a_result` | `NULLIF(COUNT(DISTINCT fact_measure_result.facility_id), 0)` |
| `reported_scores` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.score IS NOT NULL), 0)` |
| `average_score` | `AVG(fact_measure_result.score)` |
| `denominator_weighted_score` | `SUM(fact_measure_result.score * fact_measure_result.denominator) FILTER (WHERE fact_measure_result.score IS NOT NULL AND fact_measure_result.denominator IS NOT NULL) / NULLIF(SUM(fact_measure_result.denominator) FILTER (WHERE fact_measure_result.score IS NOT NULL AND fact_measure_result.denominator IS NOT NULL), 0)` |
| `total_denominator` | `SUM(fact_measure_result.denominator)` |
| `better_than_national` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national IN ('Better Than the National Rate', 'Better Than the National Value')), 0)` |
| `worse_than_national` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national IN ('Worse Than the National Rate', 'Worse Than the National Value')), 0)` |
| `no_different_than_national` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national IN ('No Different Than the National Rate', 'No Different Than the National Value')), 0)` |
| `too_small_to_compare` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national = 'Number of Cases Too Small'), 0)` |
| `not_available_to_compare` | `NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national = 'Not Available'), 0)` |
| `share_worse` | `CAST(NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national IN ('Worse Than the National Rate', 'Worse Than the National Value')), 0) AS DECIMAL) / NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE (fact_measure_result.compared_to_national IN ('Better Than the National Rate', 'Better Than the National Value') OR fact_measure_result.compared_to_national IN ('No Different Than the National Rate', 'No Different Than the National Value') OR fact_measure_result.compared_to_national IN ('Worse Than the National Rate', 'Worse Than the National Value'))), 0)` |
| `share_better` | `CAST(NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE fact_measure_result.compared_to_national IN ('Better Than the National Rate', 'Better Than the National Value')), 0) AS DECIMAL) / NULLIF(COUNT(fact_measure_result.facility_id) FILTER (WHERE (fact_measure_result.compared_to_national IN ('Better Than the National Rate', 'Better Than the National Value') OR fact_measure_result.compared_to_national IN ('No Different Than the National Rate', 'No Different Than the National Value') OR fact_measure_result.compared_to_national IN ('Worse Than the National Rate', 'Worse Than the National Value'))), 0)` |
| `latest_release_date` | `MAX(fact_overall_rating.release_date)` |
| `hospitals_rated` | `NULLIF(COUNT(fact_overall_rating.overall_rating), 0)` |
| `average_stars` | `AVG(fact_overall_rating.overall_rating)` |
| `five_star_hospitals` | `NULLIF(COUNT(fact_overall_rating.facility_id) FILTER (WHERE fact_overall_rating.overall_rating = 5), 0)` |
| `one_star_hospitals` | `NULLIF(COUNT(fact_overall_rating.facility_id) FILTER (WHERE fact_overall_rating.overall_rating = 1), 0)` |
| `five_star_share` | `CAST(NULLIF(COUNT(fact_overall_rating.facility_id) FILTER (WHERE fact_overall_rating.overall_rating = 5), 0) AS DECIMAL) / NULLIF(COUNT(fact_overall_rating.overall_rating), 0)` |
| `one_star_share` | `CAST(NULLIF(COUNT(fact_overall_rating.facility_id) FILTER (WHERE fact_overall_rating.overall_rating = 1), 0) AS DECIMAL) / NULLIF(COUNT(fact_overall_rating.overall_rating), 0)` |
| `mortality_measures_worse` | `SUM(fact_overall_rating.mortality_worse_count)` |
| `safety_measures_worse` | `SUM(fact_overall_rating.safety_worse_count)` |
| `readmission_measures_worse` | `SUM(fact_overall_rating.readmission_worse_count)` |
| `hospitals` | `NULLIF(COUNT(hospital.facility_id), 0)` |
| `birthing_friendly_hospitals` | `NULLIF(COUNT(hospital.facility_id) FILTER (WHERE hospital.birthing_friendly = 'Y'), 0)` |

## What OSI can't express here

The original model has 28 measures. Only 4 carry over exactly. The other 24 don't, for two reasons.

**The latest-release rule (22 measures).** Each catalog release is a full snapshot of every hospital, so adding two
releases together would count every hospital twice. The original measures therefore look only at the newest release
inside whatever is filtered. One OSI metric is a single aggregate over the rows in scope and can't first find the
newest release among those rows (that needs a subquery). The metrics here read every release in scope instead. The
data holds one release (12 Nov 2026), so they give the original's numbers; with several releases loaded, filter to
one `release_date` first. The 22:

- Results, Hospitals with a result, Reported scores, Total denominator.
- Average score and Denominator weighted score. These also go blank in the original unless exactly one quality
  measure is in view, because averaging measures on different scales means nothing; OSI has no such guard, so
  filter to one `measure_id` yourself.
- Better than national, Worse than national, No different than national, Too small to compare, Not available to
  compare, Share worse, Share better (all built on Results).
- Hospitals rated, Average stars, Five star hospitals, One star hospitals, Five star share, One star share.
- Mortality measures worse, Safety measures worse, Readmission measures worse.

**Measures that change the report's own filters (2 measures, left out).** OSI metrics cannot see or change what a
report has filtered.

- Results by window start: counts results by the start of the performance window through a second, switched-off
  link to the calendar. OSI has no switched-off links, and a second link between the same two tables would make every
  join ambiguous, so only the end-date link is declared.
- Results by release: counts results while ignoring any performance-calendar filter.

Smaller differences:

- **`hospitals` ignores measure and date filters** in the original (filters run from dimensions to facts). In OSI a
  filter on a table the hospital table cannot reach is an error, not ignored.
- **Display details**: sort orders (measures by family, months by number), hidden columns, number formats and the
  date-table role are not part of OSI; `is_time` is only a hint.
- **Calendar end.** The original calendars end on 31 December of the year the model is refreshed in; the views fix
  it at 31 December 2026, the year of the pinned release.

## Licence

Public domain in the United States: a work of the US government (CMS Provider Data Catalog,
[data.cms.gov](https://data.cms.gov/provider-data/topics/hospitals)). CMS asks for the citation "Source: Centers for
Medicare & Medicaid Services, Care Compare" and that reuse not imply the government endorses a product.
