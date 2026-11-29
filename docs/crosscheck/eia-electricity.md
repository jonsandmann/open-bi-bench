# Cross-check: eia-electricity

The public data (Hugging Face jonsandmann/eia-electricity at 4613f67) is byte-identical to the old pinned sales_revenue.xlsx (sha256 ac60d38a...), so every gold must match the old audited gold.

Each new answer's rows (computed by its SQL over this model's views) are scored against the old audited rows (open-bi-bench expected/eia-electricity.json for the source task, expected/natural/eia-electricity.json for the extra readings and traps) with openbibench.score.score_rows under the task's own rules. "identical" means the stored rows are equal value for value; otherwise the largest numeric difference is given (float rounding only). Traps were also checked to fail every accepted answer.

| task | kind | reading | old rows | new rows | match |
|---|---|---|---|---|---|
| eia-electricity-01-n | answer | Retail revenue for calendar 2024, every sector (residential, commercial, industrial, transportation), 50 states plus DC | 1 | 1 | yes (identical) |
| eia-electricity-01-n | trap | EIA's raw unit, thousand dollars (wrong: the question asks for dollars) | 1 | 1 | yes (identical) |
| eia-electricity-01-n | trap | Residential revenue only (wrong: every sector) | 1 | 1 | yes (identical) |
| eia-electricity-01 | answer | Retail revenue for calendar 2024, every sector (residential, commercial, industrial, transportation), 50 states plus DC | 1 | 1 | yes (identical) |
| eia-electricity-04-n | answer | Annual price = residential revenue / residential kWh for the year, in cents per kWh, per division | 9 | 9 | yes (max diff 2.66e-15) |
| eia-electricity-04-n | trap | Mean of the twelve monthly division prices (wrong: price is revenue / kWh for the year) | 9 | 9 | yes (max diff 4.44e-15) |
| eia-electricity-04-n | trap | Mean of the states' annual prices (wrong: price is revenue / kWh over the division) | 9 | 9 | yes (max diff 3.55e-15) |
| eia-electricity-04 | answer | Annual price = residential revenue / residential kWh for the year, in cents per kWh, per division | 9 | 9 | yes (max diff 2.66e-15) |
| eia-electricity-07-n | answer | Residential 2025 MWh by Census region; share = that over all 2025 US retail kWh, every sector and every state | 4 | 4 | yes (identical) |
| eia-electricity-07-n | trap | Share of US residential sales only (wrong: the denominator is every sector; the four shares would add to 1) | 4 | 4 | yes (identical) |
| eia-electricity-07-n | trap | Share of the region's own sales (wrong: the denominator is the whole US) | 4 | 4 | yes (identical) |
| eia-electricity-07 | answer | Residential 2025 MWh by Census region; share = that over all 2025 US retail kWh, every sector and every state | 4 | 4 | yes (identical) |
| eia-electricity-15-n | answer | Residential 2025 MWh by Census region; share = that over all 2025 US retail kWh, every sector and every state | 4 | 4 | yes (identical) |
| eia-electricity-15-n | trap | Share of US residential sales only (wrong: the denominator is every sector; the four shares would add to 1) | 4 | 4 | yes (identical) |
| eia-electricity-15-n | trap | Share of the region's own sales (wrong: the denominator is the whole US) | 4 | 4 | yes (identical) |
| eia-electricity-15 | answer | Residential 2025 MWh by Census region; share = that over all 2025 US retail kWh, every sector and every state | 4 | 4 | yes (identical) |

Result: every answer and trap matches the old audited gold; no trap passes an accepted answer.
