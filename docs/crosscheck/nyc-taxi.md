# Cross-check: nyc-taxi

The public data (Hugging Face jonsandmann/nyc-taxi at 8754684) is byte-identical to the old pinned 13 Parquet files and zone lookup (same sha256 for all 14 files), so every gold must match the old audited gold. The views load 44,644,891 trips, the count the old gold asserted.

Each new answer's rows (computed by its SQL over this model's views) are scored against the old audited rows (open-bi-bench expected/nyc-taxi.json for the source task, expected/natural/nyc-taxi.json for the extra readings and traps) with openbibench.score.score_rows under the task's own rules. "identical" means the stored rows are equal value for value; otherwise the largest numeric difference is given (float rounding only). Traps were also checked to fail every accepted answer.

| task | kind | reading | old rows | new rows | match |
|---|---|---|---|---|---|
| nyc-taxi-01-n | answer | Pickups at JFK, LaGuardia and Newark (zones 132, 138 and 1), August 2024 | 1 | 1 | yes (identical) |
| nyc-taxi-01-n | answer | Pickups at the two New York airports only (JFK and LaGuardia; Newark is in New Jersey) | 1 | 1 | yes (identical) |
| nyc-taxi-01-n | trap | Drop-offs at the airports (wrong: the question asks about pickups) | 1 | 1 | yes (identical) |
| nyc-taxi-01 | answer | Pickups at JFK, LaGuardia and Newark (zones 132, 138 and 1), August 2024 | 1 | 1 | yes (identical) |
| nyc-taxi-04-n | answer | Every pickup borough in the zone lookup, including EWR, Unknown and N/A | 8 | 8 | yes (identical) |
| nyc-taxi-04-n | answer | Named places only: Unknown and N/A dropped, EWR (Newark Airport) kept | 6 | 6 | yes (identical) |
| nyc-taxi-04-n | answer | The five boroughs only (EWR, Unknown and N/A dropped) | 5 | 5 | yes (identical) |
| nyc-taxi-04-n | trap | By drop-off borough (wrong: the question is about pickups) | 8 | 8 | yes (identical) |
| nyc-taxi-04 | answer | Every pickup borough in the zone lookup, including EWR, Unknown and N/A | 8 | 8 | yes (identical) |
| nyc-taxi-07-n | answer | Total charged to passengers (total_amount), 1-31 Jan 2025 (all the 2025 data) vs 1-31 Jan 2024 | 5 | 5 | yes (max diff 2.78e-17) |
| nyc-taxi-07-n | answer | Metered fare only (fare_amount), same span | 5 | 5 | yes (identical) |
| nyc-taxi-07-n | trap | Against all of 2024 (wrong: one month against twelve) | 5 | 5 | yes (identical) |
| nyc-taxi-07 | answer | Total charged to passengers (total_amount), 1-31 Jan 2025 (all the 2025 data) vs 1-31 Jan 2024 | 5 | 5 | yes (max diff 2.78e-17) |
| nyc-taxi-15-n | answer | Total charged to passengers (total_amount), 1-31 Jan 2025 (all the 2025 data) vs 1-31 Jan 2024 | 5 | 5 | yes (max diff 2.78e-17) |
| nyc-taxi-15-n | answer | Metered fare only (fare_amount), same span | 5 | 5 | yes (identical) |
| nyc-taxi-15-n | trap | Against all of 2024 (wrong: one month against twelve) | 5 | 5 | yes (identical) |
| nyc-taxi-15 | answer | Total charged to passengers (total_amount), 1-31 Jan 2025 (all the 2025 data) vs 1-31 Jan 2024 | 5 | 5 | yes (max diff 2.78e-17) |

Result: every answer and trap matches the old audited gold; no trap passes an accepted answer.
