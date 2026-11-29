# File formats

Everything in Open BI Bench is plain files: JSON, YAML and SQL. No tool is needed to read them.

## data/sources/<model>.json

One file per model: where its public data lives on Hugging Face, pinned to one revision, and the sha256 and size
of every file. `python -m openbibench.data` downloads them to `data/files/<model>/` and refuses any file whose bytes
differ.

```json
{
    "hf_repo": "jonsandmann/council-votes",
    "revision": "<HF commit sha>",
    "license": "<licence of the data, in plain words>",
    "license_url": "https://huggingface.co/datasets/jonsandmann/council-votes",
    "files": [{"path": "data/items.parquet", "sha256": "…", "size": 552077}]
}
```

A file may set `"as": "<name>"` to be saved under another file name.

## models/<model>/

| File | What |
|---|---|
| `<model>.osi.yaml` | the semantic model in the Open Semantic Interchange format (Apache Ossie, spec 0.3.0.dev0) |
| `views.sql` | the same tables as plain DuckDB views over the downloaded files |
| `README.md` | what the model covers, its tables and metrics, and anything OSI cannot express |

`views.sql` is a list of `CREATE VIEW` statements, one per table of the model. It reads files only as
`'${DATA}/<file name>'`; `${DATA}` is replaced with the folder the files were downloaded to. Table and column names
are lower snake case (`fact_payment.payment_date`). Views must not depend on anything outside the model's own files.

In the OSI file each dataset's `source` is the view name, each field's `expression.sql` is the view's column, and
each metric is an aggregate SQL expression over `dataset.field` (model-scoped) in the portable `OSSIE_SQL_2026` form,
with a `DuckDB` dialect entry when the portable form cannot say it. Validate with the spec's own validator:
`python validation/validate.py models/<model>/<model>.osi.yaml` from a checkout of
github.com/open-semantic-interchange/OSI.

## tasks/<model>/<task id>.json

```json
{
  "id": "councils-01",
  "model": "councils",
  "split": "dev",
  "question": "How many agenda items did Denver's council vote on in 2025?",
  "format": "One number: items.",
  "columns": ["items"],
  "column_types": ["count"],
  "order_matters": false,
  "strict_blank": false,
  "answers": [
    {"reading": "Items with at least one recorded vote, meeting date in 2025",
     "sql": "SELECT count(DISTINCT …) FROM …",
     "rows": [[123]]}
  ],
  "traps": [
    {"reading": "All agenda items, voted or not (wrong: the question asks about votes)",
     "sql": "SELECT …", "rows": [[456]]}
  ],
  "skills": ["filter", "time"],
  "tier": 1,
  "notes": "…",
  "canary": "OPEN-BI-BENCH CANARY 7f3c9a2e-5d1b-4e8a-9c6f-2b0d4a1e8f37"
}
```

- `columns` and `column_types` give the answer's shape. Types: `count`, `amount`, `fraction`, `number`, `text`,
  `date` (see `score/README.md`).
- `answers` holds every accepted reading. Each has the DuckDB SQL that computes it from the model's views, and the
  rows it gives. The first is the main reading. An answer passes if it matches any one.
- `traps` (optional) are tempting wrong readings; they must fail every accepted reading.
- `tolerance` (optional) widens one column's band: `{"<column>": {"abs": x, "rel": y}}`, with the reason in `notes`.
- The canary string lets anyone find these files in a training set and leave them out.

`python -m openbibench.gold` re-runs every `sql` against freshly downloaded data and fails on any difference.

## Submissions

```json
{"answers": {"councils-01": 123, "spending-04": [["atlanta", 2298244590.28, 2416199119.18, -0.0488]]}}
```

One entry per task id. An answer is a value (one-cell answers), a row, or a list of rows in the column order the
question asks for. Column names don't matter; a missing task counts as wrong.
