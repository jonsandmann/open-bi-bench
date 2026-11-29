"""Re-run every gold answer from the downloaded data and check it equals the stored answer.

usage:
  python -m openbibench.gold                    # every model; exit 1 on any mismatch
  python -m openbibench.gold --model councils
  python -m openbibench.gold --write --model M  # (maintainers) store freshly computed rows in the task files

Each task's answers[i].sql runs against the model's views (models/<model>/views.sql). The result must match the
stored rows under the same rules the scorer uses, with no tolerance on counts and text. Any difference is printed and
fails the run: the stored gold is never trusted without re-running it.
"""
import argparse, json, os, sys, time

from . import data
from .db import connect, rows
from .paths import TASKS
from .score import score_rows
from .tasks import load


def check_model(model, tasks, write=False):
    bad = 0
    con = connect(model)
    for tid, t in sorted(tasks.items()):
        changed = False
        for acc in t["answers"] + t.get("traps", []):
            t0 = time.time()
            try:
                got = rows(con, acc["sql"])
            except Exception as e:  # noqa: BLE001
                print(f"ERROR    {tid} [{acc['reading']}]: {e}"); bad += 1; continue
            if write:
                if got != acc.get("rows"):
                    acc["rows"] = got; changed = True
                continue
            ok, why = score_rows(got, acc["rows"], t, acc.get("strict_blank", t.get("strict_blank", False)))
            if not ok and len(got) == len(acc["rows"]) and len(got) <= 1:
                why += f" (re-run gave {got})"
            print(f"{'ok' if ok else 'MISMATCH':8s} {tid} [{acc['reading']}] {len(got)} rows, {time.time() - t0:.1f}s"
                  + ("" if ok else f": {why}"))
            bad += 0 if ok else 1
        if changed:
            p = os.path.join(TASKS, model, f"{tid}.json")
            json.dump(t, open(p, "w"), indent=1, ensure_ascii=False); open(p, "a").write("\n")
            print(f"wrote    {tid}")
    return bad


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m openbibench.gold")
    ap.add_argument("--model", action="append")
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--no-download", action="store_true")
    a = ap.parse_args(argv)
    all_tasks = load()
    models = a.model or sorted({t["model"] for t in all_tasks.values()})
    bad = 0
    for m in models:
        if data.ensure(m, verify_only=a.no_download, quiet=True):
            print(f"FAILED   {m}: data missing or changed"); bad += 1; continue
        bad += check_model(m, {k: v for k, v in all_tasks.items() if v["model"] == m}, a.write)
    n = sum(len(t["answers"]) + len(t.get("traps", [])) for t in all_tasks.values() if t["model"] in models)
    print(f"{n - bad}/{n} gold answers re-ran and matched" if not bad else f"FAILED: {bad} gold problem(s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
