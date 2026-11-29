"""Score a submission against the gold answers.

usage:
  python -m openbibench.score SUBMISSION.json [--model M] [--json OUT.json] [--verbose]
  python -m openbibench.score --self-test

A submission is JSON: {"answers": {"<task id>": <answer>, ...}} (or just the mapping). An answer is a table, a list
of rows each a list of cells in the order the question asks for ([["chicago", 12.5], ...]), or {"rows": [...]},
or a single value for a one-cell answer. A task left out counts as wrong.

The rules (score/README.md):
- Columns are by position, in the order the question names them; your column names are ignored.
- Rows are matched as a set unless the task says order matters; every expected row must be there, no extra rows.
- A blank (null) and 0 are the same in a cell, unless the task sets strict_blank.
- Numbers compare by the column's type (column_types):
    count     exact
    amount    within 0.005 (half a cent, or half a unit in the second decimal)
    fraction  within 0.000001 (so 25 is not 0.25: shares are fractions)
    number    within max(1e-6, 1e-9 x the gold value)
    text      trimmed, case-insensitive
    date      the ISO date YYYY-MM-DD
  A task may widen one column's band with "tolerance": {"<column>": {"abs": x, "rel": y}} and says why in its notes.
- A task with several accepted readings (a question two careful analysts could read two ways) passes if the answer
  matches any of them.
"""
import argparse, json, math, re, sys

DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}")
TYPES = ("count", "amount", "fraction", "number", "text", "date")
BANDS = {"count": (0.0, 0.0), "amount": (0.005, 0.0), "fraction": (1e-6, 0.0), "number": (1e-6, 1e-9)}


def _num(v):
    if isinstance(v, bool):
        return None
    if isinstance(v, (int, float)):
        return float(v)
    return None


def infer_types(columns, exp_rows):
    out = []
    for j in range(len(columns)):
        vals = [r[j] for r in exp_rows if r[j] is not None]
        if vals and all(_num(v) is not None for v in vals):
            out.append("count" if all(float(v).is_integer() for v in vals) else "number")
        elif vals and all(isinstance(v, str) and DATE_RE.match(v) and len(v) == 10 for v in vals):
            out.append("date")
        else:
            out.append("text")
    return out


def column_bands(task, columns, exp_rows):
    types = task.get("column_types") or infer_types(columns, exp_rows)
    if len(types) != len(columns):
        raise ValueError(f"{task.get('id')}: column_types has {len(types)} entries for {len(columns)} columns")
    over = task.get("tolerance") or {}
    bands = []
    for name, ty in zip(columns, types):
        if ty not in TYPES:
            raise ValueError(f"{task.get('id')}: unknown column type {ty!r}")
        b = BANDS.get(ty)
        if name in over:
            b = (over[name].get("abs", 0.0), over[name].get("rel", 0.0))
        bands.append((ty, b))
    return bands


def _cell_eq(got, exp, band, strict_blank):
    ty, tol = band
    if exp is None or got is None:
        if exp is None and got is None:
            return True
        if strict_blank:
            return False
        other = got if exp is None else exp
        return _num(other) is not None and _num(other) == 0
    if ty == "date":
        return str(got).strip()[:10] == str(exp).strip()[:10]
    ne = _num(exp)
    if ne is not None and tol is not None:
        ng = _num(got)
        if ng is None:
            try:
                ng = float(str(got).strip())
            except ValueError:
                return False
        if math.isnan(ng) or math.isinf(ng):
            return False
        return abs(ng - ne) <= max(tol[0], tol[1] * abs(ne))
    return str(got).strip().casefold() == str(exp).strip().casefold()


def _match(got, exp, eq):
    """Maximum bipartite matching (Kuhn): each answer row can fill one expected row. Returns unmatched expected rows."""
    adj = [[i for i, g in enumerate(got) if eq(g, e)] for e in exp]
    owner = [-1] * len(got)

    def try_(k, seen):
        for i in adj[k]:
            if i in seen:
                continue
            seen.add(i)
            if owner[i] == -1 or try_(owner[i], seen):
                owner[i] = k
                return True
        return False

    sys.setrecursionlimit(max(10000, sys.getrecursionlimit()))
    return [exp[k] for k in range(len(exp)) if not try_(k, set())]


def score_rows(got_rows, exp_rows, task, strict_blank=None):
    """Compare one answer table with one gold table. Returns (passed, reason)."""
    strict = task.get("strict_blank", False) if strict_blank is None else strict_blank
    exp = [list(r) for r in exp_rows]
    got = [list(r) for r in got_rows]
    columns = task.get("columns") or [f"c{j}" for j in range(len(exp[0]) if exp else 0)]
    n = len(columns)
    for i, r in enumerate(exp):
        if len(r) != n:
            return False, f"gold row {i} has {len(r)} cells, task has {n} columns"
    for i, r in enumerate(got):
        if len(r) != n:
            return False, f"row {i} has {len(r)} cells, the question asks for {n} columns"
    bands = column_bands(task, columns, exp)
    if len(got) != len(exp):
        return False, f"{len(got)} rows, expected {len(exp)}"
    eq = lambda g, e: all(_cell_eq(x, y, b, strict) for x, y, b in zip(g, e, bands))
    if task.get("order_matters"):
        for i, (g, e) in enumerate(zip(got, exp)):
            if not eq(g, e):
                return False, f"row {i}: got {g}, expected {e}"
        return True, "ok"
    missing = _match(got, exp, eq)
    if missing:
        return False, f"expected row not found: {missing[0]}"
    return True, "ok"


def score_task(answer, task):
    """Passes if the answer matches any accepted reading's gold rows. Returns (passed, reason)."""
    got = normalize(answer)
    if got is None:
        return False, "no answer"
    misses = []
    for acc in task["answers"]:
        ok, why = score_rows(got, acc["rows"], task, acc.get("strict_blank"))
        if ok:
            return True, "ok" if len(task["answers"]) == 1 else f"ok ({acc['reading']})"
        misses.append(why if len(task["answers"]) == 1 else f"{acc['reading']}: {why}")
    return False, " | ".join(misses)


def normalize(answer):
    """An answer as a list of rows: a table, {"rows": table}, or one value."""
    if answer is None:
        return None
    if isinstance(answer, dict):
        answer = answer.get("rows")
        if answer is None:
            return None
    if not isinstance(answer, list):
        return [[answer]]
    if answer and not any(isinstance(r, list) for r in answer):
        return [answer]  # a flat list is one row
    if not all(isinstance(r, list) for r in answer):
        return None
    return answer


def score_submission(sub, tasks):
    answers = sub.get("answers", sub) if isinstance(sub, dict) else {}
    results = {}
    for tid, task in sorted(tasks.items()):
        try:
            ok, why = score_task(answers.get(tid), task)
        except Exception as e:  # noqa: BLE001  a malformed answer is a wrong answer, never a crash
            ok, why = False, f"could not score: {e}"
        results[tid] = {"model": task["model"], "passed": ok, "reason": why}
    extra = sorted(set(answers) - set(tasks)) if isinstance(answers, dict) else []
    n = len(results); p = sum(r["passed"] for r in results.values())
    by_model = {}
    for r in results.values():
        m = by_model.setdefault(r["model"], [0, 0]); m[0] += r["passed"]; m[1] += 1
    return {"passed": p, "total": n, "accuracy": p / n if n else 0.0,
            "by_model": {k: {"passed": a, "total": b} for k, (a, b) in sorted(by_model.items())},
            "unknown_task_ids": extra, "tasks": results}


def self_test():
    import os, unittest
    here = os.path.dirname(os.path.abspath(__file__))
    root = os.path.dirname(here)
    suite = unittest.defaultTestLoader.discover(os.path.join(root, "tests"), pattern="test_score*.py", top_level_dir=root)
    r = unittest.TextTestRunner(verbosity=1).run(suite)
    # The gold answers, submitted as answers, must all pass; an empty submission must score zero.
    from .tasks import load
    tasks = load()
    if tasks:
        gold = {tid: t["answers"][0]["rows"] for tid, t in tasks.items()}
        full = score_submission({"answers": gold}, tasks)
        empty = score_submission({"answers": {}}, tasks)
        print(f"gold as a submission: {full['passed']}/{full['total']}; empty submission: {empty['passed']}/{empty['total']}")
        if full["passed"] != full["total"] or empty["passed"] != 0:
            return 1
    return 0 if r.wasSuccessful() else 1


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m openbibench.score", description="Score a submission against gold.")
    ap.add_argument("submission", nargs="?")
    ap.add_argument("--model", action="append", help="score only this model's tasks (repeatable)")
    ap.add_argument("--json", help="write the full result here")
    ap.add_argument("--verbose", "-v", action="store_true", help="print every task, not just the misses")
    ap.add_argument("--self-test", action="store_true", help="run the scorer's own tests")
    a = ap.parse_args(argv)
    if a.self_test:
        sys.exit(self_test())
    if not a.submission:
        ap.error("give a submission file, or --self-test")
    from .tasks import load
    tasks = {k: v for k, v in load().items() if not a.model or v["model"] in a.model}
    res = score_submission(json.load(open(a.submission)), tasks)
    for tid, r in res["tasks"].items():
        if a.verbose or not r["passed"]:
            print(f"{'PASS' if r['passed'] else 'FAIL'}  {tid}: {r['reason']}"[:300])
    for m, s in res["by_model"].items():
        print(f"  {m:24s} {s['passed']}/{s['total']}")
    if res["unknown_task_ids"]:
        print(f"ignored {len(res['unknown_task_ids'])} unknown task id(s): {res['unknown_task_ids'][:5]}")
    print(f"score: {res['passed']}/{res['total']} = {res['accuracy']:.1%}")
    if a.json:
        json.dump(res, open(a.json, "w"), indent=1)


if __name__ == "__main__":
    main()
