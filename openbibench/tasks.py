"""Load the public tasks (tasks/<model>/<id>.json)."""
import glob, json, os

from .paths import TASKS


def load(model=None):
    out = {}
    for p in sorted(glob.glob(os.path.join(TASKS, model or "*", "*.json"))):
        t = json.load(open(p))
        if t["id"] in out:
            raise ValueError(f"duplicate task id {t['id']}")
        out[t["id"]] = t
    return out
