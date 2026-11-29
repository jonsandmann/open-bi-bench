# Cross-check: cms-hospital-quality

New gold (DuckDB over `models/cms-hospital-quality/views.sql`, Hugging Face `jonsandmann/cms-hospital-quality` at
revision `184fad164da376babafcba5bd05f891e4793c30b`) against the old audited gold of open-bi-bench
(`expected/cms-hospital-quality.json` and `expected/natural/cms-hospital-quality.json`, dev keys only), compared with
`openbibench.score.score_rows` under each task's rules.

## The data is the same

The two Parquet files are conversions of the CSVs the old gold used (CMS catalog release 2026-11-12,
`cms-hospital-general.csv` sha256 6238d626…, `cms-complications-hospital.csv` sha256 71ea440a…). Checked column by
column, every value as text:

- Row counts equal: 5,435 general-information rows, 95,740 complications rows.
- Same columns, same names; every column is text in both. The Parquet adds one column, `Catalog Released`
  (`2026-11-12` on every row), which the views use as the release date.
- The only difference: empty CSV fields are empty strings in the Parquet where the CSV reader gives NULL (seven
  footnote and birthing-friendly columns, 50,538 complications footnotes). With empty string taken as NULL, the
  multiset difference is zero rows both ways in both files. The views turn empty strings into NULL, and no task reads
  those columns.

So every gold must match the old one exactly, and does: 8 of 8 tasks, 20 of 20 readings and traps.

## Readings

| task | reading | old gold | old rows | match | reason if no |
|---|---|---|---|---|---|
| cms-hospital-quality-01-n | Texas hospitals with a CMS overall star rating of 5 | expected/cms-hospital-quality.json#cms-hospital-quality-01 | 1 | yes |  |
| cms-hospital-quality-01-n | trap: Four and five stars (wrong: five-star only) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-01-n/trap-4-plus | 1 | yes |  |
| cms-hospital-quality-01-n | trap: Five-star hospitals nationwide (wrong: Texas only) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-01-n/trap-national | 1 | yes |  |
| cms-hospital-quality-01 | Texas hospitals with a CMS overall star rating of 5 | expected/cms-hospital-quality.json#cms-hospital-quality-01 | 1 | yes |  |
| cms-hospital-quality-04-n | Worse / (better + no different + worse), hospitals with too few cases or no comparison left out, states with 30+ rated, top 5 | expected/cms-hospital-quality.json#cms-hospital-quality-04 | 5 | yes |  |
| cms-hospital-quality-04-n | trap: No size floor (wrong: the question leaves out small states) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-04-n/trap-no-floor | 5 | yes |  |
| cms-hospital-quality-04-n | trap: Hospitals with no comparison counted in the denominator (wrong: only rated hospitals count) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-04-n/trap-unrated-in-denominator | 5 | yes |  |
| cms-hospital-quality-04 | Worse / (better + no different + worse), states with 30+ compared results, top 5 | expected/cms-hospital-quality.json#cms-hospital-quality-04 | 5 | yes |  |
| cms-hospital-quality-07-n | Hospitals with a numeric COMP_HIP_KNEE score ('Not Available' is no score), by the hospital's state | expected/cms-hospital-quality.json#cms-hospital-quality-07 | 6 | yes |  |
| cms-hospital-quality-07-n | trap: Every hospital with a hip/knee result row, scored or 'Not Available' (wrong: 'Not Available' is no score) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-07-n/trap-roster | 6 | yes |  |
| cms-hospital-quality-07-n | trap: Every hospital in the state, whatever the measure (wrong: ignores the measure) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-07-n/trap-all-hospitals | 6 | yes |  |
| cms-hospital-quality-07 | Hospitals with a numeric COMP_HIP_KNEE score, by the hospital's state | expected/cms-hospital-quality.json#cms-hospital-quality-07 | 6 | yes |  |
| cms-hospital-quality-07 | trap: Every hospital with a hip/knee result row, scored or 'Not Available' (wrong: 'Not Available' is no score) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-07-n/trap-roster (twin; old task's traps text gives the same figures) | 6 | yes |  |
| cms-hospital-quality-07 | trap: Every hospital in the state, whatever the measure (wrong: ignores the measure) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-07-n/trap-all-hospitals (twin; old task's traps text gives the same figures) | 6 | yes |  |
| cms-hospital-quality-15-n | Hospitals with a numeric COMP_HIP_KNEE score ('Not Available' is no score), by the hospital's state | expected/cms-hospital-quality.json#cms-hospital-quality-15 | 6 | yes |  |
| cms-hospital-quality-15-n | trap: Every hospital with a hip/knee result row, scored or 'Not Available' (wrong: 'Not Available' is no score) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-15-n/trap-roster | 6 | yes |  |
| cms-hospital-quality-15-n | trap: Every hospital in the state, whatever the measure (wrong: ignores the measure) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-15-n/trap-all-hospitals | 6 | yes |  |
| cms-hospital-quality-15 | Hospitals with a numeric COMP_HIP_KNEE score, by the hospital's state | expected/cms-hospital-quality.json#cms-hospital-quality-15 | 6 | yes |  |
| cms-hospital-quality-15 | trap: Every hospital with a hip/knee result row, scored or 'Not Available' (wrong: 'Not Available' is no score) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-15-n/trap-roster (twin; old task's traps text gives the same figures) | 6 | yes |  |
| cms-hospital-quality-15 | trap: Every hospital in the state, whatever the measure (wrong: ignores the measure) | expected/natural/cms-hospital-quality.json#cms-hospital-quality-15-n/trap-all-hospitals (twin; old task's traps text gives the same figures) | 6 | yes |  |
