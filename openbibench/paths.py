"""Where things live. The repo root holds data/, models/ and tasks/; downloads go to data/files/ (or $OBB_DATA)."""
import os

ROOT = os.environ.get("OBB_ROOT") or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.environ.get("OBB_DATA") or os.path.join(ROOT, "data", "files")
SOURCES = os.path.join(ROOT, "data", "sources")
MODELS = os.path.join(ROOT, "models")
TASKS = os.path.join(ROOT, "tasks")


def model_data(model):
    return os.path.join(DATA, model)
