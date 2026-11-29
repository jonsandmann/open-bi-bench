"""SQL baseline: a language model reads the model (OSI file + view columns) and a question, writes one DuckDB query;
the query runs on the downloaded data and its rows become the answer.

usage:
  python harnesses/sql/run.py --cmd "claude -p" --out runs/claude.json          # any CLI: prompt on stdin, reply on stdout
  python harnesses/sql/run.py --openai gpt-5 --out runs/gpt5.json               # any OpenAI-compatible API:
        # $OPENAI_API_KEY, optional $OPENAI_BASE_URL (default https://api.openai.com/v1)
  python harnesses/sql/run.py --gold --out runs/gold.json                       # sanity check: the gold SQL, scores 100%
  python harnesses/sql/run.py --prompts runs/prompts/                           # write the prompts only, call nothing
  options: --model <model> (repeatable), --task <id> (repeatable)
then:   python -m openbibench.score runs/claude.json

The model sees only the OSI semantic model, the views' column names and types, and the question with its answer
format. It never sees gold SQL or answers. Every query, error and reply is kept in the output file.
"""
import argparse, json, os, re, subprocess, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
sys.path.insert(0, ROOT)
from openbibench.db import connect, rows  # noqa: E402
from openbibench.paths import MODELS  # noqa: E402
from openbibench.tasks import load  # noqa: E402

PROMPT = """You are a data analyst. Answer the business question with ONE DuckDB SQL query over the tables below.

The semantic model (Open Semantic Interchange / OSI format) says what the tables, columns and metrics mean:

{osi}

The tables available in DuckDB (views), with their columns:

{tables}

Question: {question}
Answer format: {format}
Return exactly these columns, in this order: {columns}

Reply with the SQL query only, in one ```sql block."""


def schema(con):
    out = []
    for (t,) in con.execute("SELECT table_name FROM information_schema.tables WHERE table_schema='main' ORDER BY 1").fetchall():
        cols = con.execute("SELECT column_name, data_type FROM information_schema.columns WHERE table_name = ? "
                           "ORDER BY ordinal_position", [t]).fetchall()
        out.append(f"{t}({', '.join(f'{n} {ty}' for n, ty in cols)})")
    return "\n".join(out)


def osi_text(model):
    p = os.path.join(MODELS, model, f"{model}.osi.yaml")
    return open(p).read()


def extract_sql(reply):
    m = re.search(r"```(?:sql)?\s*(.*?)```", reply, re.S | re.I)
    return (m.group(1) if m else reply).strip().rstrip(";")


def ask_cmd(cmd, prompt):
    r = subprocess.run(cmd, shell=True, input=prompt, capture_output=True, text=True, timeout=600)
    if r.returncode:
        raise RuntimeError(f"{cmd!r} exited {r.returncode}: {r.stderr[-500:]}")
    return r.stdout


def ask_openai(model, prompt):
    base = os.environ.get("OPENAI_BASE_URL", "https://api.openai.com/v1").rstrip("/")
    body = json.dumps({"model": model, "messages": [{"role": "user", "content": prompt}]}).encode()
    req = urllib.request.Request(base + "/chat/completions", data=body, headers={
        "Content-Type": "application/json", "Authorization": "Bearer " + os.environ["OPENAI_API_KEY"]})
    with urllib.request.urlopen(req, timeout=600) as r:
        return json.load(r)["choices"][0]["message"]["content"]


def main():
    ap = argparse.ArgumentParser()
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--cmd"); g.add_argument("--openai"); g.add_argument("--gold", action="store_true")
    g.add_argument("--prompts")
    ap.add_argument("--out")
    ap.add_argument("--model", action="append")
    ap.add_argument("--task", action="append")
    a = ap.parse_args()
    if not a.prompts and not a.out:
        ap.error("--out is required")
    tasks = {k: v for k, v in load().items() if (not a.model or v["model"] in a.model) and (not a.task or k in a.task)}
    answers, log = {}, {}
    for model in sorted({t["model"] for t in tasks.values()}):
        con = connect(model)
        tables, osi = schema(con), osi_text(model)
        for tid, t in sorted((k, v) for k, v in tasks.items() if v["model"] == model):
            prompt = PROMPT.format(osi=osi, tables=tables, question=t["question"], format=t.get("format", ""),
                                   columns=", ".join(t["columns"]))
            if a.prompts:
                os.makedirs(a.prompts, exist_ok=True)
                open(os.path.join(a.prompts, f"{tid}.txt"), "w").write(prompt); continue
            t0, entry = time.time(), {}
            try:
                if a.gold:
                    sql = t["answers"][0]["sql"]
                else:
                    reply = ask_cmd(a.cmd, prompt) if a.cmd else ask_openai(a.openai, prompt)
                    entry["reply"] = reply; sql = extract_sql(reply)
                entry["sql"] = sql
                answers[tid] = rows(con, sql)
            except Exception as e:  # noqa: BLE001  a failed query is a wrong answer
                entry["error"] = str(e)[:2000]
            entry["seconds"] = round(time.time() - t0, 1)
            log[tid] = entry
            print(f"{'ok ' if tid in answers else 'ERR'} {tid} ({entry['seconds']}s)", flush=True)
    if a.prompts:
        print(f"wrote {len(tasks)} prompts to {a.prompts}"); return
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    json.dump({"harness": "sql", "runner": a.cmd or a.openai or "gold", "answers": answers, "log": log},
              open(a.out, "w"), indent=1, default=str)
    print(f"wrote {a.out}: {len(answers)}/{len(tasks)} queries ran. Score it: python -m openbibench.score {a.out}")


if __name__ == "__main__":
    main()
