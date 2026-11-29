# Cross-check: price-paid

**The data differs from the original.** The original audited gold used the HM Land Registry monthly update file
published 28 Oct 2026 (98,103 rows; transfers up to 30 Sep 2026; most standard sales dated August 2026: 25,403, then
September 18,508, July 4,302). The public Hugging Face file (`jonsandmann/price-paid` at
13a89de9bd553b60ecad23cdf9cbbb8067fc19d0) is the next update, published 27 Nov 2026 (95,542 rows; transfers up to
30 Oct 2026; standard sales mostly September 2026: 21,626, then October 19,260; August only 3,192). The two files
share 565 transaction ids (records the later file changes or deletes). The address columns are not in the public
file; no table or task uses them.

Because August 2026 in the public file holds only late registrations, every task moved on by one month: "August
2026" became "September 2026" and "July 2026" became "August 2026". The figures cannot match the original ones, so
the check was done in two parts:

1. **The SQL and views are right.** The same `views.sql` was built over the original pinned file (its eleven kept
   columns written to parquet under the same column names), and every new answer and trap SQL was run with the
   original months (2026-08, prior 2026-07). Each one matched the original audited rows under the task's scoring
   rules (table below).
2. **The new figures are the data.** The original expected script's own SQL (category A, status not D, first ten
   characters of the date, grouped by county) run straight on the public parquet gives the new gold exactly: for
   September 2026 GREATER LONDON 2,139 (median 500,000), GREATER MANCHESTER 1,020 (249,995), WEST YORKSHIRE 913
   (220,000), WEST MIDLANDS 795 (240,000), KENT 612 (345,500); Kent's September types D 161, S 189, T 163, F 99.
   On the public file August 2026 has GREATER LONDON 372 sales and a tie at ranks 3 and 4 (135 each), which is why
   the original month was not kept.

| task | reading | old rows | match (views + SQL on the original file, original months) | reason if no |
|---|---|---|---|---|
| price-paid-02 | Standard sales, top five | 5 | yes (expected#price-paid-02) | |
| price-paid-02-n | Standard sales, top five | 5 | yes (expected#price-paid-02) | |
| price-paid-02-n | All sales, top five | 5 | yes (natural#all-sales) | |
| price-paid-02-n | trap: mean price | 5 | yes (natural#trap-mean) | |
| price-paid-02-n | trap: deleted records counted | 5 | yes (natural#trap-with-deleted) | |
| price-paid-04 | Standard sales by type | 4 | yes (expected#price-paid-04) | |
| price-paid-04-n | Standard sales by type | 4 | yes (expected#price-paid-04) | |
| price-paid-04-n | All sales by type, with Other | 5 | yes (natural#all-sales) | |
| price-paid-04-n | trap: Detached dropped (change 0) | 3 | not carried over | on the public data no type has a zero change, so the trap no longer tempts anyone |
| price-paid-07 | Standard sales, share of Kent | 4 | yes (expected#price-paid-07) | |
| price-paid-07 | trap: share of all England and Wales | 4 | yes (natural#price-paid-07-n/trap-national-share) | the original base task described this trap in words only |
| price-paid-07-n | Standard sales, share of Kent | 4 | yes (expected#price-paid-07) | |
| price-paid-07-n | All sales, share of Kent | 5 | yes (natural#all-sales) | |
| price-paid-07-n | trap: share of all England and Wales | 4 | yes (natural#trap-national-share) | |
| price-paid-15 | Standard sales, share of Kent | 4 | yes (expected#price-paid-15) | |
| price-paid-15 | trap: share of all England and Wales | 4 | yes (natural#price-paid-15-n/trap-national-share) | |
| price-paid-15-n | Standard sales, share of Kent | 4 | yes (expected#price-paid-15) | |
| price-paid-15-n | All sales, share of Kent | 5 | yes (natural#all-sales) | |
| price-paid-15-n | trap: share of all England and Wales | 4 | yes (natural#trap-national-share) | |

Against the public data (September and August 2026) the gold re-runs 18/18 ok and every trap fails every accepted
reading. No public figure equals an original one: the months and the file are different, as above.
