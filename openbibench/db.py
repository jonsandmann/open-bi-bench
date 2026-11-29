"""A DuckDB connection with a model's tables as views (models/<model>/views.sql over the downloaded files).

usage:
  python -m openbibench.db <model> "SELECT ..."     # run one query against a model and print the rows
  python -m openbibench.db <model> --tables         # list the model's tables and columns
"""
import os, sys

from .paths import MODELS, model_data


def views_sql(model):
    p = os.path.join(MODELS, model, "views.sql")
    if not os.path.exists(p):
        raise SystemExit(f"no views for model {model!r} ({p})")
    return open(p).read().replace("${DATA}", model_data(model).replace("'", "''"))


def connect(model, memory_limit="2GB", threads=4):
    import duckdb
    if not os.path.isdir(model_data(model)):
        raise SystemExit(f"data for {model!r} not downloaded: run python -m openbibench.data --model {model}")
    c = duckdb.connect()
    c.execute(f"SET memory_limit='{memory_limit}'")
    c.execute(f"SET threads={int(threads)}")
    c.execute(views_sql(model))
    return c


def rows(con, sql):
    """Run sql and return its rows as JSON-ready lists (decimals to float, dates to ISO strings)."""
    import datetime, decimal
    out = []
    for r in con.execute(sql).fetchall():
        row = []
        for x in r:
            if isinstance(x, decimal.Decimal):
                x = float(x)
            elif isinstance(x, (datetime.date, datetime.datetime)):
                x = x.isoformat()[:10] if isinstance(x, datetime.date) and not isinstance(x, datetime.datetime) else x.isoformat()
            row.append(x)
        out.append(row)
    return out


def main(argv=None):
    a = sys.argv[1:] if argv is None else argv
    if len(a) != 2:
        sys.exit(__doc__)
    c = connect(a[0])
    if a[1] == "--tables":
        for (t,) in c.execute("SELECT table_name FROM information_schema.tables WHERE table_schema='main' ORDER BY 1").fetchall():
            cols = c.execute(f"SELECT column_name, data_type FROM information_schema.columns WHERE table_name = ? ORDER BY ordinal_position", [t]).fetchall()
            print(t + ": " + ", ".join(f"{n} {ty}" for n, ty in cols))
        return
    import json
    for r in rows(c, a[1]):
        print(json.dumps(r, default=str))


if __name__ == "__main__":
    main()
