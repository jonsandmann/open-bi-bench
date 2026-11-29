# building-permits: new gold vs the original audited gold

Old gold: open-bi-bench expected/building-permits.json and expected/natural/building-permits.json (computed from the pinned 1,519,874-permit input).
New gold: the Hugging Face file (1,337,277 permits). The public file leaves Philadelphia out (182,597 permits; no reuse licence); every other row of permits_slim.parquet is identical to the old pinned permits_slim.parquet (EXCEPT ALL both ways: 0 rows).
Proof column: the new task SQL run over the OLD pinned file with Philadelphia removed gives exactly the new gold.

| task | reading | old rows | new rows | match | reason if not | old minus Philadelphia = new |
|---|---|---|---|---|---|---|
| building-permits-01 | answer: Sum of the de-duplicated housing-unit contribution over permits issued in 2025 | 1 | 1 | no | old figure includes Philadelphia's 3,244 units; same SQL over the old file with Philadelphia gives 51,247 (= old gold) | yes |
| building-permits-01-n | answer: Units on permits issued in 2025, each unit counted once; the three places that publish no  | 1 | 1 | no | old figure includes Philadelphia's 3,244 units; same SQL over the old file with Philadelphia gives 51,247 (= old gold) | yes |
| building-permits-01-n | trap: Summing the published units added (wrong: Austin copies a project's units onto every relat | 1 | 1 | no | old figure includes Philadelphia's 3,244 units; same SQL over the old file with Philadelphia gives 69,619 (= old gold) | yes |
| building-permits-01-n | trap: Counting only the new-residential category (wrong: drops Los Angeles mixed-use apartments  | 1 | 1 | no | old figure includes Philadelphia's 3,244 units; same SQL over the old file with Philadelphia gives 50,615 (= old gold) | yes |
| building-permits-04 | answer: Permits with a span of exactly 0 days over permits with a span, issued in 2025, above 10% | 4 | 4 | yes |  | yes |
| building-permits-04-n | answer: Share of 2025-issued permits with an apply-to-issue span of exactly 0 days, over the permi | 4 | 4 | yes |  | yes |
| building-permits-04-n | answer: The same count over every permit issued in 2025, a permit with no filing date counted as n | 3 | 3 | yes |  | yes |
| building-permits-04-n | trap: Counting a permit with no apply-to-issue span as same-day (wrong: Boston publishes no fili | 7 | 6 | no | old rows include Philadelphia 1.0; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07 | answer: Units on permits issued in 2025, each unit counted once (the de-duplicated housing-unit co | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07 | trap: Summing the published units added by jurisdiction (wrong: Austin copies a project's units  | 8 | 7 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07 | trap: Counting only the new-residential category (wrong: drops Los Angeles mixed-use apartments  | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07-n | answer: Units on permits issued in 2025, each unit counted once (the de-duplicated housing-unit co | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07-n | answer: The same, listing Boston, New Orleans and Montgomery County with a blank (no usable count) | 10 | 9 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07-n | trap: Summing the published units added by jurisdiction (wrong: Austin copies a project's units  | 8 | 7 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-07-n | trap: Counting only the new-residential category (wrong: drops Los Angeles mixed-use apartments  | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15 | answer: Units on permits issued in 2025, each unit counted once (the de-duplicated housing-unit co | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15 | trap: Summing the published units added by jurisdiction (wrong: Austin copies a project's units  | 8 | 7 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15 | trap: Counting only the new-residential category (wrong: drops Los Angeles mixed-use apartments  | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15-n | answer: Units on permits issued in 2025, each unit counted once (the de-duplicated housing-unit co | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15-n | answer: The same, listing Boston, New Orleans and Montgomery County with a blank (no usable count) | 10 | 9 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15-n | trap: Summing the published units added by jurisdiction (wrong: Austin copies a project's units  | 8 | 7 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
| building-permits-15-n | trap: Counting only the new-residential category (wrong: drops Los Angeles mixed-use apartments  | 7 | 6 | no | old rows include Philadelphia 3244; the public data has no Philadelphia; every other old row matches (yes) | yes |
