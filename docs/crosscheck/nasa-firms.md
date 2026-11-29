# Cross-check: nasa-firms

Every new answer and trap (DuckDB over models/nasa-firms/views.sql on the public Hugging Face file) compared with the original audited gold (expected/nasa-firms.json for answers, expected/natural/nasa-firms.json for the traps of the natural tasks), under each task's scoring rules.

The public file holds exactly the same 59,568 detections as the six original FIRMS CSVs (every kept column equal, row for row, with VIIRS brightness taken from bright_ti4 as the model does), so every figure must match.

| Task | Reading | Kind | Original key | Original rows | Match | Reason if no |
|---|---|---|---|---|---|---|
| nasa-firms-01 | VIIRS NOAA-20 detections and their summed FRP by UTC quarter of 2025 | answer | nasa-firms-01 | 4 | yes |  |
| nasa-firms-01 | All three products added (wrong: the same fires seen two or three times) | trap | nasa-firms-01-n/trap-all-products | 4 | yes |  |
| nasa-firms-01 | Both VIIRS satellites added, NOAA-20 and Suomi NPP (wrong: the question asks for NOAA-20) | trap | nasa-firms-01-n/trap-both-viirs | 4 | yes |  |
| nasa-firms-01-n | VIIRS NOAA-20 detections and their summed FRP by UTC quarter of 2025 | answer | nasa-firms-01 | 4 | yes |  |
| nasa-firms-01-n | All three products added (wrong: the same fires seen two or three times) | trap | nasa-firms-01-n/trap-all-products | 4 | yes |  |
| nasa-firms-01-n | Both VIIRS satellites added, NOAA-20 and Suomi NPP (wrong: the question asks for NOAA-20) | trap | nasa-firms-01-n/trap-both-viirs | 4 | yes |  |
| nasa-firms-02 | VIIRS NOAA-20 detections per 2025 month, the same month of 2024, and the change over 2024 | answer | nasa-firms-02 | 12 | yes |  |
| nasa-firms-02 | Each month against the month before it (wrong: the question asks for the same month a year earlier) | trap | nasa-firms-02-n/trap-prior-month | 12 | yes |  |
| nasa-firms-02 | All three products added (wrong: the same fires seen two or three times) | trap | nasa-firms-02-n/trap-all-products | 12 | yes |  |
| nasa-firms-02-n | VIIRS NOAA-20 detections per 2025 month, the same month of 2024, and the change over 2024 | answer | nasa-firms-02 | 12 | yes |  |
| nasa-firms-02-n | Each month against the month before it (wrong: the question asks for the same month a year earlier) | trap | nasa-firms-02-n/trap-prior-month | 12 | yes |  |
| nasa-firms-02-n | All three products added (wrong: the same fires seen two or three times) | trap | nasa-firms-02-n/trap-all-products | 12 | yes |  |
| nasa-firms-07 | MODIS Terra + Aqua detections by UTC date, divided by the quarter's calendar days | answer | nasa-firms-07 | 4 | yes |  |
| nasa-firms-07 | Averaged over the days that had a MODIS detection only (wrong: a day with no detection counts as zero) | trap | nasa-firms-07-n/trap-active-days | 4 | yes |  |
| nasa-firms-07 | VIIRS NOAA-20 instead of MODIS (wrong product) | trap | nasa-firms-07-n/trap-noaa20 | 4 | yes |  |
| nasa-firms-07-n | MODIS Terra + Aqua detections by UTC date, divided by the quarter's calendar days | answer | nasa-firms-07 | 4 | yes |  |
| nasa-firms-07-n | Averaged over the days that had a MODIS detection only (wrong: a day with no detection counts as zero) | trap | nasa-firms-07-n/trap-active-days | 4 | yes |  |
| nasa-firms-07-n | VIIRS NOAA-20 instead of MODIS (wrong product) | trap | nasa-firms-07-n/trap-noaa20 | 4 | yes |  |
| nasa-firms-15 | MODIS (Terra + Aqua) detections by UTC date, divided by the quarter's calendar days | answer | nasa-firms-15 | 4 | yes |  |
| nasa-firms-15 | Averaged over the days that had a MODIS detection only (wrong: a day with no detection counts as zero) | trap | nasa-firms-15-n/trap-active-days | 4 | yes |  |
| nasa-firms-15 | VIIRS NOAA-20 instead of MODIS (wrong product) | trap | nasa-firms-15-n/trap-noaa20 | 4 | yes |  |
| nasa-firms-15-n | MODIS (Terra + Aqua) detections by UTC date, divided by the quarter's calendar days | answer | nasa-firms-15 | 4 | yes |  |
| nasa-firms-15-n | Averaged over the days that had a MODIS detection only (wrong: a day with no detection counts as zero) | trap | nasa-firms-15-n/trap-active-days | 4 | yes |  |
| nasa-firms-15-n | VIIRS NOAA-20 instead of MODIS (wrong product) | trap | nasa-firms-15-n/trap-noaa20 | 4 | yes |  |

24 of 24 match.
