# SQL baseline harness

A language model is given, for each question:

1. the model's OSI file (`models/<model>/<model>.osi.yaml`): tables, columns, relationships and metric definitions;
2. the DuckDB views' column names and types;
3. the question, its answer format and the columns to return.

It replies with one DuckDB query. The query runs on the downloaded data and the rows it returns are the answer.
A query that fails is a wrong answer. Nothing else is shown to the model: no gold SQL, no answers, no data rows.

```sh
python -m openbibench.data                                   # all twelve datasets
python harnesses/sql/run.py --gold --out runs/gold.json      # sanity check: should score 100%
python harnesses/sql/run.py --cmd "claude -p" --out runs/claude.json
python -m openbibench.score runs/claude.json
```

- `--cmd "<command>"` runs any command-line model: the prompt goes in on stdin, the reply comes out on stdout.
- `--openai <model name>` calls any OpenAI-compatible chat API (`OPENAI_API_KEY`, and `OPENAI_BASE_URL` for other
  providers such as OpenRouter or a local server).
- `--prompts <dir>` only writes the prompts, so you can use them any way you like.
- `--model <name>` and `--task <id>` limit the run.

The output file keeps every reply, query, error and time, next to the answers.
