# Open BI Bench

**Can an AI (or a tool, or a person) answer real business questions from real data correctly?**

Open BI Bench is a free, open test for that. It has twelve public datasets, from city spending to taxi trips. Each
comes with a description of its tables, how they connect and how each number is defined (its *semantic model*).
There is a set of plain business questions, such as "How much did Kansas City reverse in fiscal 2025?", and each
question has one checked correct answer.

You answer the questions however you like: SQL, Python, a BI tool, an AI agent, a spreadsheet. Then you hand in a
file of answers, and the scorer tells you how many were right.

It doesn't depend on any tool. The models are written in the
[Open Semantic Interchange](https://github.com/open-semantic-interchange/OSI) format (OSI, now Apache Ossie), an
open standard for describing models that any tool can read, and as plain DuckDB views that anyone can query. Power BI
is one optional way to take the test, not the test itself.

## What it measures

Whether an answer is **right**, to the cent, the row and the date. A query that runs and gives a plausible number
doesn't pass. The questions are the ones a business user asks: totals for a period, year-over-year changes, shares,
rankings, averages per resident, the top items in a group. Many hide a trap a careful analyst catches: a fiscal year
that isn't a calendar year, negative lines that are reversals, a city with a missing year, a figure that one city
doesn't publish.

## Why

Most "text to SQL" tests use small made-up databases and check that the query looks right. Business intelligence is
harder: definitions matter (what counts as "spending"?), the data is messy, and a number that's slightly wrong is
worse than no number. No open test checked that with real public data and answers you can verify yourself, so we
built one.

## Run it in five commands

You need Python 3.10 or newer and about 850 MB of disk for all the data, most of it taxi trips (or a few MB for one model).

```sh
git clone https://github.com/jonsandmann/open-bi-bench && cd open-bi-bench
python3 -m venv .venv && . .venv/bin/activate && pip install -e .
python -m openbibench.data --model councils        # download one dataset (leave off --model for all twelve)
python -m openbibench.gold --model councils        # re-compute every correct answer from the data yourself
python -m openbibench.score --self-test            # check the scorer
```

Then take the test with any tool and score your answers:

```sh
python -m openbibench.score my-answers.json
```

## One worked example

**The question** (task `spending-01-n`): *How much did Kansas City reverse in fiscal 2025?*
The answer is one column, `reversals`, in dollars.

**The model** ([models/spending](models/spending/)) says what a reversal is. This is the metric in the OSI file:

```yaml
- name: reversals
  expression:
    sql: SUM(fact_payment.amount) FILTER (WHERE fact_payment.amount < 0)
  datatype: Decimal
  description: Sum of negative lines (reversals, refunds, voids).
```

**A query** that answers it, against the model's plain DuckDB views:

```sql
SELECT sum(amount) AS reversals
FROM fact_payment
WHERE city = 'kansas-city' AND fiscal_year = 2025 AND amount < 0
```

**The answer**: `-190885280.93`, that is, $190.9 million of reversals.

**The score**: the answer goes in a file, one line per task:

```json
{"answers": {"spending-01-n": -190885280.93}}
```

`python -m openbibench.score my-answers.json` marks it right, because it matches the gold answer to within half a
cent. The usual trap, the city's net spending over all lines ($2,090,812,334.57, all lines added up), is marked wrong.

## What's in here

| Folder | What |
|---|---|
| [`data/`](data/) | where each dataset lives on Hugging Face, pinned by version and checksum, and its licence |
| [`models/`](models/) | each semantic model as an OSI file, as DuckDB views, and a README with what OSI can't express |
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
- **[Power BI / Fabric](harnesses/powerbi/)**: the same models as Power BI semantic models (TMDL), with a DAX query
  per question, run on a deployed model. One harness among others.

Add your own: anything that writes an answers file can be scored.

## The questions you see, and the ones you don't

This repository has the **development set**: 96 questions you can see, study and tune on. A separate
**test set** of 84 questions on the same models is kept private, so that results can't be gamed by training on
the answers. Results on the test set will be run by us on request, and published.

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
