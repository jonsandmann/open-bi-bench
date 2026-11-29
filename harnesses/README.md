# Harnesses

A harness is one ready-made way to take the test. Each one ends by writing an answers file, and every answers file
is scored the same way (`python -m openbibench.score <file>`), so results from different tools compare directly.

| Harness | Who it's for |
|---|---|
| [sql](sql/) | anyone with Python: a language model writes DuckDB SQL from the OSI model |
| [powerbi](powerbi/) | Power BI / Microsoft Fabric users: DAX queries on the models deployed as Power BI semantic models |

To add one: read the questions from `tasks/`, answer them with your tool, write `{"answers": {"<task id>": rows}}`.
