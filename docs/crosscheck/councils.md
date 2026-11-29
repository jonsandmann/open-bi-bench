# Cross-check: councils

New gold (DuckDB over models/councils/views.sql, Hugging Face jonsandmann/council-votes at revision 93f3880bf2113aeff67776620fc858a82b3e26ce) compared with the original audited gold (open-bi-bench expected/councils.json and expected/natural/councils.json, dev keys) using `openbibench.score.score_rows` with each task's rules.

## The data

The Hugging Face files hold the same rows as the original pinned inputs (the data factory's meetings, items, votes and item_votes CSVs of 24 Nov 2026): 295 meetings, 16,206 items, 24,541 votes, 2,397 item roll calls. Compared row for row (as text, in file order for items): meetings, votes and item_votes are identical; items differ only in money_usd on two Madison agenda lines that were not decided (one parse of 1.2e25 is now blank, one of 2,502,823,000,000 is now 2,502,823). No gold reads money_usd on undecided items, so neither touches any answer. Items keep their original file order (row by row the same item ids), which the once-per-matter dollar rule depends on.

The views also equal the original model's own tables (its deployed items, votes, members and meetings Parquet): every column of Fact Item (including Money Counted), Fact Vote, Member and Fact Meeting matches exactly, apart from that one cleaned Madison money_usd.

## Results

| task | reading | original gold | old rows | match | reason if not |
|---|---|---|---|---|---|
| councils-01 | answer: Full-council meetings dated in calendar 2026 (the data runs to 24 Nov 2026) | expected/councils.json#councils-01 | 1 | yes |  |
| councils-01-n | answer: Full-council meetings dated in calendar 2026 (the data runs to 24 Nov 2026) | expected/councils.json#councils-01 | 1 | yes |  |
| councils-01-n | trap: Every Seattle meeting in the data, from late November 2025 (wrong: the question asks about 2026) | expected/natural/councils.json#councils-01-n/trap-whole-period | 1 | yes |  |
| councils-04 | answer: One no per member per roll call, by meeting month January-May 2026; the running total starts on 1 January 2026 | expected/councils.json#councils-04 | 5 | yes |  |
| councils-04-n | answer: One no per member per roll call, by meeting month January-May 2026; the running total starts on 1 January 2026 | expected/councils.json#councils-04 | 5 | yes |  |
| councils-04-n | trap: Running total from the start of the data, carrying in November-December 2025's Denver no votes (wrong: 'for the year' is calendar 2026) | expected/natural/councils.json#councils-04-n/trap-from-data-start | 5 | yes |  |
| councils-07 | answer: Each matter once (all its readings are one decision), first dollar figure in its title, whole period in the data | expected/councils.json#councils-07 | 2 | yes |  |
| councils-07 | trap: Every decided agenda line with a dollar figure, so a matter read twice is counted twice (wrong: Denver's first and second readings and Madison's budget substitutes repeat the same figure) | expected/natural/councils.json#councils-07-n/trap-every-reading (same figures as the old task's traps text) | 2 | yes |  |
| councils-07-n | answer: Each matter once (all its readings are one decision), first dollar figure in its title, whole period in the data | expected/councils.json#councils-07 | 2 | yes |  |
| councils-07-n | trap: Every decided agenda line with a dollar figure, so a matter read twice is counted twice (wrong: Denver's first and second readings and Madison's budget substitutes repeat the same figure) | expected/natural/councils.json#councils-07-n/trap-every-reading | 2 | yes |  |
| councils-15 | answer: Each matter once (all its readings are one decision), first dollar figure in its title, whole period in the data | expected/councils.json#councils-15 | 2 | yes |  |
| councils-15 | trap: Every decided agenda line with a dollar figure, so a matter read twice is counted twice (wrong: Denver's first and second readings and Madison's budget substitutes repeat the same figure) | expected/natural/councils.json#councils-15-n/trap-every-reading (same figures as the old task's traps text) | 2 | yes |  |
| councils-15-n | answer: Each matter once (all its readings are one decision), first dollar figure in its title, whole period in the data | expected/councils.json#councils-15 | 2 | yes |  |
| councils-15-n | trap: Every decided agenda line with a dollar figure, so a matter read twice is counted twice (wrong: Denver's first and second readings and Madison's budget substitutes repeat the same figure) | expected/natural/councils.json#councils-15-n/trap-every-reading | 2 | yes |  |

14/14 readings (answers and traps) match the original audited gold exactly.
