# Cross-check: census-retail

The public data (Hugging Face jonsandmann/census-retail, first pinned under its earlier name retail-one-number at e91ee3f; the file is unchanged at 56edf94) is mrts_cells.parquet, a cell-by-cell dump of the workbook, not the xlsx itself. All 52,263 non-empty cells of its 35 year sheets were compared with the old pinned mrtssales92-present.xlsx (sha256 50dc8509...) and are identical (text equal, numbers exactly equal), and the views reproduce the old gold's asserted counts (42,534 cells, 710 (S), 432 (NA), 64 kinds, 417 months). So every gold must match the old audited gold.

Each new answer's rows (computed by its SQL over this model's views) are scored against the old audited rows (open-bi-bench expected/census-retail.json for the source task, expected/natural/census-retail.json for the extra readings and traps) with openbibench.score.score_rows under the task's own rules. "identical" means the stored rows are equal value for value; otherwise the largest numeric difference is given (float rounding only). Traps were also checked to fail every accepted answer.

| task | kind | reading | old rows | new rows | match |
|---|---|---|---|---|---|
| census-retail-01-n | answer | Calendar 2024, not seasonally adjusted, the thirteen additive lines (= the published retail and food services total) | 1 | 1 | yes (identical) |
| census-retail-01-n | trap | Retail trade only, restaurants and bars left out (wrong: the question includes food service) | 1 | 1 | yes (identical) |
| census-retail-01-n | trap | Every published line added up (wrong: the lines nest, so sales are counted several times) | 1 | 1 | yes (identical) |
| census-retail-01 | answer | Calendar 2024, not seasonally adjusted, the thirteen additive lines (= the published retail and food services total) | 1 | 1 | yes (identical) |
| census-retail-04-n | answer | Not seasonally adjusted, each 2025 month vs the same month of 2024 (NAICS 722) | 12 | 12 | yes (identical) |
| census-retail-04-n | answer | Seasonally adjusted, same comparison | 12 | 12 | yes (identical) |
| census-retail-04-n | trap | Each month against the month before (wrong: the question compares with a year earlier) | 12 | 12 | yes (max diff 0) |
| census-retail-04 | answer | Not seasonally adjusted, each 2025 month vs the same month of 2024 (NAICS 722) | 12 | 12 | yes (identical) |
| census-retail-07-n | answer | Calendar 2024, not seasonally adjusted; share of retail trade (the 'Retail sales, total' line, restaurants and bars excluded) | 5 | 5 | yes (max diff 0) |
| census-retail-07-n | answer | The same, share of the headline retail and food services total (restaurants and bars included, as news reports of 'retail sales' use) | 5 | 5 | yes (max diff 0) |
| census-retail-07-n | trap | Share of the five lines' own total (wrong: the question asks for a share of all retail sales) | 5 | 5 | yes (max diff 0) |
| census-retail-07 | answer | Calendar 2024, not seasonally adjusted; share of retail trade (the 'Retail sales, total' line, restaurants and bars excluded) | 5 | 5 | yes (max diff 0) |
| census-retail-15-n | answer | Calendar 2024, not seasonally adjusted; share of retail trade (the 'Retail sales, total' line, restaurants and bars excluded) | 5 | 5 | yes (max diff 0) |
| census-retail-15-n | trap | Share of retail and food services (wrong: restaurants and bars are left out) | 5 | 5 | yes (max diff 0) |
| census-retail-15-n | trap | Share of the five lines' own total (wrong: the question asks for a share of all retail sales) | 5 | 5 | yes (max diff 0) |
| census-retail-15 | answer | Calendar 2024, not seasonally adjusted; share of retail trade (the 'Retail sales, total' line, restaurants and bars excluded) | 5 | 5 | yes (max diff 0) |

Result: every answer and trap matches the old audited gold; no trap passes an accepted answer.
