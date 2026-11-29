# Cross-check: restaurant-inspections

New gold (DuckDB over `models/restaurant-inspections/views.sql`, Hugging Face `jonsandmann/restaurant-inspections`
at revision `4f9c665ce7d858a95c8b80e9ba8bcc4dcf59d12b`) compared with the old audited gold (`expected/restaurant-inspections.json`
and `expected/natural/restaurant-inspections.json` of the original benchmark), using `openbibench.score.score_rows` with each
task's own rules.

**The data are the same rows.** The Hugging Face `inspections.parquet` (582,036 rows) and `violations.parquet` (1,181,038 rows)
have the same columns and types as the files the old gold was computed from. Inspections: identical, row for row. Violations:
identical except the free-text `description` of 40 Marin rows, where email addresses and phone numbers were replaced with
`[email removed]` / `[phone removed]`. No task reads descriptions (they only feed `violation_code.code_description`), so no
gold can change. The file bytes differ (re-encoded), so the sha256 values are new. `establishments.parquet` is new on Hugging
Face; the old benchmark did not need it because no task touches establishment attributes.

**Result: 17 of 17 readings and traps match the old gold. No mismatches.** Every trap fails every accepted answer.

| task | reading | old rows | match | reason if no |
|---|---|---|---|---|
| restaurant-inspections-01-n | Every inspection of every type in all ten jurisdictions, calendar 2025 (Austin included) | 1 | yes |  |
| restaurant-inspections-01-n | Routine inspections only (wrong: the question means every type) | 1 | yes |  |
| restaurant-inspections-01 | Every inspection of every type in all ten jurisdictions, calendar 2025 (Austin included) | 1 | yes |  |
| restaurant-inspections-01 | its trap (added; the old base task had none stored) | same as the -n twin | yes | same SQL and rows as the -n twin's trap, which matches the old stored trap rows |
| restaurant-inspections-04-n | Routine inspections per jurisdiction, 2025 vs 2024 as in the data, change as a fraction of 2024 | 10 | yes |  |
| restaurant-inspections-04-n | The same counts, change left blank for Montgomery County and Delaware, whose data starts in June and November 2024 (not a like-for-like year) | 10 | yes |  |
| restaurant-inspections-04-n | Every inspection type instead of routine ones (wrong: the question asks about routine inspections) | 10 | yes |  |
| restaurant-inspections-04 | Routine inspections per jurisdiction, 2025 vs 2024 as in the data, change as a fraction of 2024 | 10 | yes |  |
| restaurant-inspections-04 | its trap (added; the old base task had none stored) | same as the -n twin | yes | same SQL and rows as the -n twin's trap, which matches the old stored trap rows |
| restaurant-inspections-07-n | Inspections with violation data only (Austin publishes a score, no violations, so it is left out), count and share | 2 | yes |  |
| restaurant-inspections-07-n | Austin's placeholder 0 counted as clean (wrong: Austin publishes no violations) | 2 | yes |  |
| restaurant-inspections-07 | Inspections with violation data only (Austin publishes a score, no violations, so it is left out), count and share | 2 | yes |  |
| restaurant-inspections-07 | its trap (added; the old base task had none stored) | same as the -n twin | yes | same SQL and rows as the -n twin's trap, which matches the old stored trap rows |
| restaurant-inspections-15-n | Inspections with violation data only (Austin publishes a score, no violations, so it is left out), count and share | 2 | yes |  |
| restaurant-inspections-15-n | Austin's placeholder 0 counted as clean (wrong: Austin publishes no violations) | 2 | yes |  |
| restaurant-inspections-15 | Inspections with violation data only (Austin publishes a score, no violations, so it is left out), count and share | 2 | yes |  |
| restaurant-inspections-15 | its trap (added; the old base task had none stored) | same as the -n twin | yes | same SQL and rows as the -n twin's trap, which matches the old stored trap rows |
