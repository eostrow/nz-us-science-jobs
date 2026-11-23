"""Build data/raw/sources/SOURCES.csv: one row per web page or PDF cited in data/manual/.

How the copies were obtained (Oct 2026): each cited URL was looked up in the Internet Archive
(CDX API, latest HTTP-200 capture, also trying www/non-www, trailing-slash and http variants)
and the capture was saved unmodified via https://web.archive.org/web/<timestamp>id_/<url>.
Downloads were named src__<file> (first pass) or src2__<file> (retry pass); each pass wrote a log
[url, file, status, timestamp, bytes, content_type, (captured url)].
Pages already archived directly (config.json source_pages) are reused.
URLs with no copy are listed with status "missing" so they can be saved by hand
(browser: File > Save as PDF) into data/raw/sources/<file> and the script rerun with --refresh.

Usage: python3 scripts/make_sources_index.py --incoming DIR --srclist srclist.csv
       python3 scripts/make_sources_index.py --refresh   (pick up hand-saved files; recompute checksums)
"""
import argparse, csv, datetime as dt, hashlib, json, pathlib, shutil

ROOT = pathlib.Path(__file__).resolve().parents[1]
SRC = ROOT / "data" / "raw" / "sources"
OUT = SRC / "SOURCES.csv"
COLS = ["url", "file", "cited_in", "status", "archive_timestamp", "captured_url", "retrieved_utc",
        "bytes", "sha256", "content_type"]
TREASURY = {"b23-expenditure-data.xlsx", "b26-expenditure-data.xlsx"}   # go to data/raw/nzbudget (MANIFEST.csv)


def sha256(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def stamp(p):
    return dt.datetime.fromtimestamp(p.stat().st_mtime, dt.timezone.utc).isoformat(timespec="seconds")


def finish(rows):
    for r in rows:
        p = ROOT / r["file"]
        if p.exists():
            if r["status"] != "archived":   # saved by hand since the last run
                r.update(status="archived", archive_timestamp="", captured_url="saved by hand",
                         retrieved_utc=stamp(p))
            r["bytes"], r["sha256"] = p.stat().st_size, sha256(p)
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--incoming"); ap.add_argument("--srclist"); ap.add_argument("--refresh", action="store_true")
    a = ap.parse_args()
    if a.refresh:
        rows = finish(list(csv.DictReader(open(OUT))))
    else:
        inc = pathlib.Path(a.incoming)
        log = {}
        for prefix in ("src__", "src2__"):           # retry pass overrides first pass
            lp = inc / f"{prefix}LOG.json"
            if lp.exists():
                for e in json.load(open(lp)):
                    if e[2].startswith("ok") or e[0] not in log:
                        log[e[0]] = (prefix, e)
        direct = {u: d for d, u in json.loads((ROOT / "config.json").read_text())["source_pages"].items()
                  if not d.startswith("_")}
        rows = []
        for w in csv.DictReader(open(a.srclist)):       # url, file, kind, cited_in
            u, base = w["url"], pathlib.Path(w["file"]).name
            dest = (ROOT / "data" / "raw" / "nzbudget" / base) if base in TREASURY else (SRC / base)
            r = dict(url=u, file=str(dest.relative_to(ROOT)), cited_in=w["cited_in"], status="missing",
                     archive_timestamp="", captured_url="", retrieved_utc="", bytes="", sha256="", content_type="")
            if u in direct and (ROOT / direct[u]).exists():
                p = ROOT / direct[u]
                r.update(file=direct[u], status="archived", captured_url="direct from publisher",
                         retrieved_utc=stamp(p), content_type="text/html")
            elif u in log and log[u][1][2].startswith("ok"):
                prefix, e = log[u]
                p = inc / f"{prefix}{base}"
                if p.exists() and p.stat().st_size == e[4]:
                    dest.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(p, dest)
                    r.update(status="archived", archive_timestamp=e[3], retrieved_utc=stamp(p),
                             content_type=e[5] or "", captured_url=(e[6] if len(e) > 6 else u))
                else:
                    r["status"] = "missing (download incomplete)"
            elif u in log:
                r["status"] = f"missing ({log[u][1][2][:40]})"
            rows.append(r)
        rows = finish(rows)
    rows = [r for r in rows if pathlib.Path(r["file"]).name not in TREASURY]   # tracked in MANIFEST.csv
    with open(OUT, "w", newline="") as f:
        wr = csv.DictWriter(f, fieldnames=COLS); wr.writeheader(); wr.writerows(rows)
    n = sum(r["status"] == "archived" for r in rows)
    print(f"{OUT.relative_to(ROOT)}: {n}/{len(rows)} archived")
    for r in rows:
        if r["status"] != "archived": print("  ", r["status"], r["file"], r["url"])


if __name__ == "__main__":
    main()
