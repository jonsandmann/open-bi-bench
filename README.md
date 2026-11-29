# Open BI Bench

**Can an AI (or a tool, or a person) answer real business questions from real data correctly?**

Open BI Bench is a free, open test for that. It has twelve public datasets, from city spending to taxi trips, and
96 plain business questions about them, such as "How much did Kansas City reverse in fiscal 2025?". Every question
has a checked answer; a few accept a second careful reading, and both are listed.

You answer the questions however you like: SQL, Python, a BI tool, an AI agent, a spreadsheet. Then you hand in a
file of answers, and the scorer tells you how many were right. No particular tool is needed.

Each dataset comes with a description of its tables, how they connect and how each number is defined (its
*semantic model*), in three forms: a README to read, a `views.sql` that sets the tables up in DuckDB, and the same
model as an open-standard file any tool can load (details under [What's in here](#whats-in-here)). To take the test
you only need the first two.

## What it measures

Whether an answer is **right**, to the cent, the row and the date. A query that runs and gives a plausible number
doesn't pass. The questions are the ones a business user asks: totals for a period, year-over-year changes, shares,
rankings, averages per resident, the top items in a group. Many hide a trap a careful analyst catches: a fiscal year
that isn't a calendar year, negative lines that are reversals, a city with a missing year, a figure that one city
doesn't publish. Shares are written as fractions: a 4.9% drop is `-0.049`.

## Why

Most "text to SQL" tests use small made-up databases and check that the query looks right. Business intelligence is
harder: definitions matter (what counts as "spending"?), the data is messy, and a number that's slightly wrong is
worse than no number. No open test checked that with real public data and answers you can verify yourself, so we
built one.

## Try it in five commands

You need Python 3.10 or newer. One dataset is a few MB; all twelve are about 850 MB, most of it taxi trips.

```sh
git clone https://github.com/jonsandmann/open-bi-bench && cd open-bi-bench
python3 -m venv .venv && . .venv/bin/activate && pip install -e .
python -m openbibench.data --model spending          # download one dataset (leave off --model for all twelve)
python -m openbibench.db spending --tables           # see its tables and columns
python -m openbibench.db spending "SELECT sum(amount) FROM fact_payment WHERE city = 'kansas-city' AND fiscal_year = 2025 AND amount < 0"
```

The last line answers the worked example below. To take the whole test, answer every question in `tasks/` with any
tool, put the answers in one file, and score it:

```sh
python -m openbibench.score my-answers.json
```

Two checks you can run any time: `python -m openbibench.gold` re-computes every stored correct answer from the
downloaded data and fails on any difference, and `python -m openbibench.score --self-test` tests the scorer.

## One worked example

**The question.** Each question is a file in `tasks/`. Read three fields: `question`, `format` and `columns`. The
same file also holds the correct SQL and answer (`answers`), so skip that part while you take the test.

From `tasks/spending/spending-01-n.json`:

> *How much did Kansas City reverse in fiscal 2025?*
> One number: reversals (dollars; reversals are negative payment lines, so the figure is negative).

**The model** ([models/spending](models/spending/)) says what a reversal is:

```yaml
- name: reversals
  expression:
    sql: SUM(fact_payment.amount) FILTER (WHERE fact_payment.amount < 0)
  datatype: Decimal
  description: Sum of negative lines (reversals, refunds, voids).
```

**A query** that answers it, on the model's DuckDB tables:

```sql
SELECT sum(amount) AS reversals
FROM fact_payment
WHERE city = 'kansas-city' AND fiscal_year = 2025 AND amount < 0
```

**The answer**: `-190885280.93`, that is, $190.9 million of reversals.

**The score.** Answers go in one JSON file, keyed by task id. A one-cell answer is just the number; anything bigger
is a list of rows, each row a list of values in the order of the task's `columns`:

```json
{"answers": {
  "spending-01-n": -190885280.93,
  "spending-04": [["austin", 4024989549.44, 3723618481.04, 0.0809]]
}}
```

`python -m openbibench.score my-answers.json` marks `spending-01-n` right, because it matches the correct answer to
within half a cent. The usual trap, Kansas City's net spending over all lines ($2,090,812,334.57), is marked wrong.
(The `spending-04` line above is only there to show the shape; it leaves out the other cities, so it fails.)

## What's in here

| Folder | What |
|---|---|
| [`data/`](data/) | where each dataset lives on Hugging Face, pinned by version and checksum, and its licence |
| [`models/`](models/) | each semantic model three ways: a README, DuckDB views (`views.sql`), and an [Open Semantic Interchange](https://github.com/open-semantic-interchange/OSI) file (OSI, now Apache Ossie: an open standard for semantic models that BI and AI tools can read). Each README lists what OSI can't express |
| [`tasks/`](tasks/) | the questions, one JSON file each, with the SQL that computes the correct answer and the answer itself |
| [`score/`](score/) | how answers are scored: [the rules](score/README.md) |
| [`harnesses/`](harnesses/) | optional ready-made ways to take the test |
| [`openbibench/`](openbibench/) | the small Python package behind the commands above |

The file formats are in [docs/FORMAT.md](docs/FORMAT.md).

## Ways to take the test (harnesses)

You don't need any of these; they're there to save you time.

- **[SQL baseline](harnesses/sql/)**: a language model reads the OSI model and the question and writes one DuckDB
  query; the query's rows are its answer. Works with any command-line model (`--cmd "claude -p"`) or any
  OpenAI-compatible API.
- **[Power BI / Fabric](harnesses/powerbi/)** (optional): the same models in Power BI's own format, with a Power BI
  query per question. Only for people who already use Power BI; the SQL in `tasks/` stays the reference.

Add your own: anything that writes an answers file can be scored.

## The questions you see, and the ones you don't

This repository has the **development set**: 96 questions you can see, study and tune on. A separate
**test set** of 84 questions on the same models is kept private, so that results can't be gamed by training on
the answers. Results on the test set will be published.

Every task file carries a canary string (`OPEN-BI-BENCH CANARY 7f3c9a2e-5d1b-4e8a-9c6f-2b0d4a1e8f37`). If you
train language models, please leave out any document containing it.

## Results

Results come later. We'll publish scores for common AI models and tools on the private test set, with every
answer file, so anyone can re-score them.

## The data and its licences

The data isn't stored in this repository. `python -m openbibench.data` downloads it from Hugging Face, pinned to one
version and checked byte for byte, so everyone computes the same answers.

| Data | On Hugging Face | Size | Licence |
|---|---|---|---|
| [Building permits, 9 US cities and counties](models/building-permits/) | [building-permits](https://huggingface.co/datasets/jonsandmann/building-permits) | 14.2 MB | each city's own terms (see the card) |
| [US retail sales by month (Census)](models/census-retail/) | [census-retail](https://huggingface.co/datasets/jonsandmann/census-retail) | 0.3 MB | public domain (US government work) |
| [City finances from audited annual reports](models/city-finances/) | [city-finances](https://huggingface.co/datasets/jonsandmann/city-finances) | 0.1 MB | CC0 1.0 |
| [US hospital quality (Medicare)](models/cms-hospital-quality/) | [cms-hospital-quality](https://huggingface.co/datasets/jonsandmann/cms-hospital-quality) | 0.9 MB | public domain (US government work) |
| [City council votes, 8 US cities](models/councils/) | [council-votes](https://huggingface.co/datasets/jonsandmann/council-votes) | 0.6 MB | public meeting records; compilation CC0 1.0 |
| [US electricity sales and revenue by state (EIA)](models/eia-electricity/) | [eia-electricity](https://huggingface.co/datasets/jonsandmann/eia-electricity) | 2.3 MB | public domain (US government work) |
| [Wildfire detections from satellites, Portugal (NASA)](models/nasa-firms/) | [nasa-firms](https://huggingface.co/datasets/jonsandmann/nasa-firms) | 0.7 MB | public domain (NASA) |
| [US storm events (NOAA)](models/noaa-storm-events/) | [noaa-storm-events](https://huggingface.co/datasets/jonsandmann/noaa-storm-events) | 1.9 MB | public domain (US government work) |
| [New York yellow taxi trips, Jan 2024 to Jan 2025](models/nyc-taxi/) | [nyc-taxi](https://huggingface.co/datasets/jonsandmann/nyc-taxi) | 752.2 MB | NYC Open Data, no restrictions on use |
| [House sales in England and Wales (one month)](models/price-paid/) | [price-paid](https://huggingface.co/datasets/jonsandmann/price-paid) | 0.9 MB | Open Government Licence v3.0 |
| [Restaurant inspections, several cities](models/restaurant-inspections/) | [restaurant-inspections](https://huggingface.co/datasets/jonsandmann/restaurant-inspections) | 23.8 MB | ODbL 1.0 (each city's rows keep their terms) |
| [City payments to vendors, 8 US cities](models/spending/) | [city-vendor-payments](https://huggingface.co/datasets/jonsandmann/city-vendor-payments) | 47.6 MB | each city's own terms (see the card) |

Full licence wording and attribution: [data/README.md](data/README.md).

## Licence

The code, questions and model files are under the [MIT licence](LICENSE). Each dataset keeps its own licence, listed
above.
