# Power BI / Fabric harness

One optional way to take Open BI Bench, for people who already use Power BI: answer each question with a DAX query
(Power BI's query language) against the models deployed as Power BI semantic models. The benchmark itself doesn't
depend on Power BI; the SQL answers in `tasks/` are the reference.

Known differences from the public data, so the `--gold` check will miss a few tasks until they are fixed in your
copy: the public city-spending data leaves out Atlanta, the public building-permits data leaves out Philadelphia,
and the public city-finances data drops three cities and adds ten (their sources' terms), and the price-paid model reads the Land Registry's live monthly file, which moves on every month. The TMDL models and the
reference DAX here still reflect the deployment they were first checked on. The SQL gold in `tasks/` is the
reference; the DAX is a convenience.

What's here:

- `models/<model>/`: each model as a Power BI semantic model in TMDL (the same tables, relationships and measures
  as the OSI file, without descriptions). The workspace and lakehouse ids are placeholders.
- `dax/<model>.json`: a reference DAX query for every task (and for each extra accepted reading), as checked
  against our own deployment.
- `run_dax.py`: runs DAX queries through the Power BI REST API (`executeQueries`) and writes an answers file.

Steps:

1. Build the models' tables. The TMDL models read prepared Parquet files from a OneLake folder (the `…Folder`
   parameter in `expressions.tmdl`). The prepared files are made from the public data by the prep scripts in
   [open-semantic-models](https://github.com/jonsandmann/open-semantic-models) (`models/<model>/data/prep.py`).
   Upload them to a lakehouse, set the folder parameter and deploy each model (for example with Tabular Editor,
   the Fabric CLI or Power BI Desktop).
2. Write `datasets.json`: `{"workspace": "<workspace id>", "models": {"councils": "<dataset id>", ...}}`.
3. Check your deployment: `python harnesses/powerbi/run_dax.py --datasets datasets.json --gold --out runs/pbi-gold.json`
   then `python -m openbibench.score runs/pbi-gold.json`. Every task should pass; a miss means your deployed data
   differs from the public data.
4. Have your tool or model write one DAX query per task (`{"<task id>": "EVALUATE ..."}`), run it the same way with
   `--dax answers.json`, and score it.

Sign-in uses the Azure CLI (`az login`). Querying a model on a Fabric capacity costs capacity time: pause the
capacity when you're done.
