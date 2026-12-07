"""Step 0: confirm every input is in the repo and unchanged before anything runs.

Checks
  * every file in data/raw/MANIFEST.csv exists and matches its SHA-256 (downloaded data)
  * every archived row of data/raw/sources/SOURCES.csv exists and matches its SHA-256
    (copies of the web pages and PDFs cited in data/manual)
  * every source_url cited in data/manual/*.csv has a row in SOURCES.csv

Stops with a list of problems if a data file is missing or altered. Copies of cited web pages and reports
are evidence for values transcribed into data/manual (which is versioned in git), not inputs to any
calculation, so a page whose copy differs from the recorded one (live pages change) is reported, not fatal.
Usage:  python3 scripts/01_check_inputs.py [--sources-optional] [--accept-changed]
  --sources-optional  report missing cited-source copies but do not fail
                      (for a public clone, where data/raw/sources/ is not distributed)
  --accept-changed    report data files that differ from the recorded versions but do not fail
                      (results may then differ from the published ones)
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
    """Returns (missing, changed)."""
    missing, changed = [], []
    for r in rows:
        p = ROOT / r["file"]
        if not p.exists():
            missing.append(f"missing  {r['file']}  ({r['url']})")
        elif sha256(p) != r["sha256"]:
            changed.append(f"changed  {r['file']}")
    print(f"{label}: {len(rows) - len(missing) - len(changed)}/{len(rows)} present and unchanged")
    return missing, changed


opt = "--sources-optional" in sys.argv
accept = "--accept-changed" in sys.argv
man = list(csv.DictReader(open(ROOT / "data/raw/MANIFEST.csv")))
pages = [r for r in man if r["file"].startswith("data/raw/sources/")]      # archived web pages (evidence)
data = [r for r in man if not r["file"].startswith("data/raw/sources/")]
miss, chg = check(data, "downloaded data (MANIFEST.csv)")
problems = miss + ([] if accept else chg)
warnings = chg if accept else []
pmiss, pchg = check(pages, "archived source pages (MANIFEST.csv)")
problems += pmiss; warnings += pchg

src_path = ROOT / "data/raw/sources/SOURCES.csv"
src = list(csv.DictReader(open(src_path))) if src_path.exists() else []
arch = [r for r in src if r["status"] == "archived"]
sbad, schg = check(arch, "cited sources (SOURCES.csv)")
warnings += schg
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
if warnings:
    print("\nNot fatal (archived pages differ from the recorded copies" + (", or --accept-changed" if accept else "") + "):",
          *warnings, sep="\n  ")
if problems:
    print("\nINPUT CHECK FAILED:", *problems, sep="\n  ")
    sys.exit(1)
print("all inputs present")
