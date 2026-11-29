"""Download the public datasets the benchmark runs on, and check them.

usage:
  python -m openbibench.data                 # download whatever is missing, then check every file
  python -m openbibench.data --model councils
  python -m openbibench.data --verify        # check only, download nothing

Every file is pinned in data/sources/<model>.json by Hugging Face revision, sha256 and size. A file whose bytes differ is
refused: the gold answers were computed from exactly those bytes.
"""
import argparse, hashlib, json, os, shutil, sys, tempfile, urllib.request

from .paths import SOURCES, model_data

HF = "https://huggingface.co/datasets/{repo}/resolve/{revision}/{path}"


def sources():
    import glob
    return {os.path.splitext(os.path.basename(p))[0]: json.load(open(p))
            for p in sorted(glob.glob(os.path.join(SOURCES, "*.json")))}


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for b in iter(lambda: f.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def local_path(model, f):
    return os.path.join(model_data(model), f.get("as") or os.path.basename(f["path"]))


def good(p, f):
    return os.path.exists(p) and os.path.getsize(p) == f["size"] and sha256(p) == f["sha256"]


def download(model, src, f):
    dst = local_path(model, f)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    url = HF.format(repo=src["hf_repo"], revision=src["revision"], path=f["path"])
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(dst)); os.close(fd)
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "open-bi-bench"})
        with urllib.request.urlopen(req, timeout=300) as r, open(tmp, "wb") as out:
            shutil.copyfileobj(r, out)
        if not good(tmp, f):
            raise RuntimeError(f"{url}: got sha256 {sha256(tmp)[:12]}… size {os.path.getsize(tmp)}, "
                               f"pinned {f['sha256'][:12]}… size {f['size']}")
        os.replace(tmp, dst)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def ensure(model, verify_only=False, quiet=False):
    """Make sure every file of a model is present and matches. Returns the number of problems."""
    src = sources()[model]
    bad = 0
    for f in src["files"]:
        p = local_path(model, f)
        if good(p, f):
            quiet or print(f"ok       {model}/{os.path.basename(p)}")
            continue
        if verify_only:
            print(f"{'MISSING' if not os.path.exists(p) else 'DIFFERS'}  {model}/{os.path.basename(p)}"); bad += 1
            continue
        try:
            quiet or print(f"download {model}/{os.path.basename(p)} ({f['size'] / 1e6:.1f} MB)", flush=True)
            download(model, src, f)
        except Exception as e:  # noqa: BLE001
            print(f"FAILED   {model}/{os.path.basename(p)}: {e}", file=sys.stderr); bad += 1
    return bad


def main(argv=None):
    ap = argparse.ArgumentParser(prog="python -m openbibench.data", description=__doc__.split("\n")[0])
    ap.add_argument("--model", action="append", help="only this model (repeatable)")
    ap.add_argument("--verify", action="store_true", help="check files, download nothing")
    a = ap.parse_args(argv)
    models = a.model or sorted(sources())
    unknown = [m for m in models if m not in sources()]
    if unknown:
        sys.exit(f"unknown model(s): {unknown}; known: {sorted(sources())}")
    bad = sum(ensure(m, a.verify) for m in models)
    print("all files ok" if not bad else f"{bad} problem(s)")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
