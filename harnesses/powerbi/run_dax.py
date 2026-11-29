"""Power BI / Fabric harness: run one DAX query per task against a deployed semantic model and write a submission.

usage:
  python harnesses/powerbi/run_dax.py --datasets datasets.json --dax answers.json --out runs/pbi.json
  python harnesses/powerbi/run_dax.py --datasets datasets.json --gold --out runs/pbi-gold.json   # sanity check

datasets.json:  {"workspace": "<workspace id>", "models": {"councils": "<dataset id>", ...}}
answers.json:   {"<task id>": "EVALUATE ...", ...}   (the DAX your tool or model wrote)
--gold uses the reference DAX in harnesses/powerbi/dax/<model>.json.

It calls the Power BI REST API's executeQueries with a token from `az account get-access-token`
(sign in with `az login`; your account needs Build permission on the datasets). The rows that come back are the
answer, exactly as the SQL harness's rows are, so both are scored the same way: python -m openbibench.score OUT.
"""
import argparse, glob, json, os, subprocess, sys, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
API = "https://api.powerbi.com/v1.0/myorg/groups/{ws}/datasets/{ds}/executeQueries"


def token():
    r = subprocess.run(["az", "account", "get-access-token", "--resource", "https://analysis.windows.net/powerbi/api",
                        "--query", "accessToken", "-o", "tsv"], capture_output=True, text=True, check=True)
    return r.stdout.strip()


def execute(ws, ds, dax, tok):
    body = json.dumps({"queries": [{"query": dax}], "serializerSettings": {"includeNulls": True}}).encode()
    req = urllib.request.Request(API.format(ws=ws, ds=ds), data=body, method="POST",
                                 headers={"Content-Type": "application/json", "Authorization": "Bearer " + tok})
    try:
        with urllib.request.urlopen(req, timeout=240) as r:
            res = json.load(r)["results"][0]
    except urllib.error.HTTPError as e:
        raise RuntimeError(e.read().decode()[:800])
    if "error" in res:
        raise RuntimeError(json.dumps(res["error"])[:800])
    return [list(r.values()) for r in res["tables"][0]["rows"]] if res.get("tables") else []


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--datasets", required=True)
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--dax"); g.add_argument("--gold", action="store_true")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    reg = json.load(open(a.datasets))
    if a.gold:
        dax = {}
        for p in glob.glob(os.path.join(HERE, "dax", "*.json")):
            dax.update({k: v["gold_dax"] for k, v in json.load(open(p)).items()})
    else:
        dax = json.load(open(a.dax))
    tasks = {}
    for p in glob.glob(os.path.join(HERE, "..", "..", "tasks", "*", "*.json")):
        t = json.load(open(p)); tasks[t["id"]] = t["model"]
    tok, answers, log = token(), {}, {}
    for tid, q in sorted(dax.items()):
        model = tasks.get(tid)
        if model not in reg["models"]:
            continue
        t0 = time.time()
        try:
            answers[tid] = execute(reg["workspace"], reg["models"][model], q, tok)
            log[tid] = {"dax": q}
        except Exception as e:  # noqa: BLE001
            log[tid] = {"dax": q, "error": str(e)}
        log[tid]["seconds"] = round(time.time() - t0, 1)
        print(f"{'ok ' if tid in answers else 'ERR'} {tid}", flush=True)
    json.dump({"harness": "powerbi", "answers": answers, "log": log}, open(a.out, "w"), indent=1, default=str)
    print(f"wrote {a.out}. Score it: python -m openbibench.score {a.out}")


if __name__ == "__main__":
    sys.exit(main())
