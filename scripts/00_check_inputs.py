"""Step 0: confirm every input is in the repo and unchanged before anything runs.

Checks
  * every file in data/raw/MANIFEST.csv exists and matches its SHA-256 (downloaded data)
  * every archived row of data/raw/sources/SOURCES.csv exists and matches its SHA-256
    (copies of the web pages and PDFs cited in data/manual)
  * every source_url cited in data/manual/*.csv has a row in SOURCES.csv

Stops with a list of problems if anything is missing or altered.
Usage:  python3 scripts/00_check_inputs.py [--sources-optional]
  --sources-optional  report missing cited-source copies but do not fail
                      (for a public clone, where data/raw/sources/ is not distributed)
"""
import csv, hashlib, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def check(rows, label):
    bad = []
    for r in rows:
        p = ROOT / r["file"]
        if not p.exists():
            bad.append(f"missing  {r['file']}  ({r['url']})")
        elif sha256(p) != r["sha256"]:
            bad.append(f"changed  {r['file']}")
    print(f"{label}: {len(rows) - len(bad)}/{len(rows)} present and unchanged")
    return bad


opt = "--sources-optional" in sys.argv
problems = check(list(csv.DictReader(open(ROOT / "data/raw/MANIFEST.csv"))), "downloaded data (MANIFEST.csv)")

src_path = ROOT / "data/raw/sources/SOURCES.csv"
src = list(csv.DictReader(open(src_path))) if src_path.exists() else []
arch = [r for r in src if r["status"] == "archived"]
sbad = check(arch, "cited sources (SOURCES.csv)")
unarchived = [r for r in src if r["status"] != "archived"]
for r in unarchived:
    sbad.append(f"no copy  {r['url']}  (cited in {r['cited_in']})")

known = {r["url"] for r in src}
URL = re.compile(r"https?://[^\s;,\"'<>]+")
for m in sorted((ROOT / "data/manual").glob("*.csv")):
    cited = set()
    for r in csv.DictReader(open(m, encoding="utf-8")):
        for k, v in r.items():   # source columns only (url, source_url, source_before, ...), not notes
            if k and re.search("url|source", k): cited |= set(URL.findall(v or ""))
    for u in sorted(cited):
        if u not in known:
            sbad.append(f"not in SOURCES.csv  {u}  (cited in {m.name})")

problems += [] if opt else sbad
if opt and sbad:
    print(f"  ({len(sbad)} cited-source problems ignored: --sources-optional)")
if problems:
    print("\nINPUT CHECK FAILED:", *problems, sep="\n  ")
    sys.exit(1)
print("all inputs present")
