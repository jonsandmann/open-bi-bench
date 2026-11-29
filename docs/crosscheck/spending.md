# spending: new gold vs the original audited gold

Public data: jonsandmann/city-vendor-payments, payments.parquet, 3,558,279 lines. The original input had 4,049,310: the 491,031 more are Atlanta's (left out of the public file, no stated licence). Checked: the other eight cities' lines are identical between the two files on city, fiscal year, date, amount, function, department and document id (EXCEPT ALL both ways: 0 rows), with the same line counts and totals per city. The only other change is that 211,631 payees named as possible individuals are redacted to one key (REDACTED_POSSIBLE_INDIVIDUAL); no dev task uses payees.

Proof for each mismatch: removing Atlanta's row from the original gold gives exactly the new rows (checked with the task's own scoring rules).

| task | reading | old rows | new rows | match | reason if no |
|---|---|---:|---:|---|---|
| spending-01-n | Sum of the negative payment lines in FY2025 | 1 | 1 | yes |  |
| spending-01-n | trap: Net spending (all lines) instead of the negative lines only | 1 | 1 | yes |  |
| spending-01 | Sum of the negative payment lines, Kansas City, fiscal year 2025 | 1 | 1 | yes |  |
| spending-04-n | Cities with both years loaded only | 6 | 5 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-04-n | Every city with either year, the missing year and the change left blank (Dallas, Chicago,  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-04-n | trap: Every city, a missing year counted as zero (wrong: Dallas has no FY2025 and Chicago  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-04 | Cities with both years loaded | 6 | 5 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07-n | Total spending over the fiscal years loaded for the city / number of those years / populat | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07-n | Spending in each city's latest loaded fiscal year / population, all eight cities (a plain  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07-n | trap: Total over all loaded years per resident, not divided by the number of years (wrong: | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07-n | trap: Every city divided by two years (wrong: Dallas has one fiscal year loaded, so it is  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07-n | trap: Every city divided by the three fiscal years in the fiscal-year table (wrong: no cit | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-07 | Total spending over the fiscal years loaded for the city / number of those years / populat | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15-n | Total spending over the fiscal years loaded for the city / number of those years / populat | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15-n | Spending in each city's latest loaded fiscal year / population, all eight cities (a plain  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15-n | trap: Total over all loaded years per resident, not divided by the number of years (wrong: | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15-n | trap: Every city divided by two years (wrong: Dallas has one fiscal year loaded, so it is  | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15-n | trap: Every city divided by the three fiscal years in the fiscal-year table (wrong: no cit | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
| spending-15 | Total spending over the fiscal years loaded for the city / number of those years / populat | 9 | 8 | no | Atlanta not in the public data; original rows minus Atlanta = new rows exactly |
