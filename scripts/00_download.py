"""Step 0: acquire every raw input and record provenance.

Downloads
  * NZ Ministry of Education tertiary staffing workbook (Education Counts)
  * IPEDS complete data files (directory, staff, enrolment) + dictionaries
  * BLS Current Employment Statistics series (public API v2)

Every file is logged in data/raw/MANIFEST.csv with URL, UTC retrieval time,
size and SHA-256, so a later run can confirm it used identical inputs. Recorded rows are the
reference and are not overwritten: a new download is checked against them. Use --update-manifest
to adopt newer versions deliberately.

Files already present in data/raw are NOT re-downloaded (use --force to refresh).
BLS data are revised monthly; the raw JSON is kept so analyses are pinned to
the vintage actually used.

Usage:  python scripts/00_download.py [--force] [--skip-bls] [--update-manifest] [--manifest-only]
Optional: export BLS_API_KEY=...  (raises the API's daily limits)
"""
import argparse, csv, datetime as dt, hashlib, json, os, pathlib, sys, time
import requests

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())
RAW = ROOT / "data" / "raw"
MANIFEST = RAW / "MANIFEST.csv"
# a browser-like identification: some publishers (e.g. Education Counts) refuse requests from scripts
UA = {"User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) "
                    "Chrome/124.0 Safari/537.36 (nz-us-science-jobs research reproduction)"}
FAILED = []            # (file, reason) for downloads that did not succeed


def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


UPDATE = False          # set by --update-manifest: replace recorded checksums with those of new downloads
MISMATCH = []           # files whose new download differs from the recorded checksum


def log(path, url, manual=False):
    """Record a downloaded file in MANIFEST.csv.

    The checksums already in MANIFEST.csv are the reference for this analysis. A row that exists is never
    replaced unless --update-manifest is given: a new download is checked against it instead, and a
    difference is reported (01_check_inputs.py then fails). Files not yet in the manifest are appended."""
    rel = str(path.relative_to(ROOT))
    rows = list(csv.DictReader(open(MANIFEST))) if MANIFEST.exists() else []
    new = {"file": rel, "url": url, "retrieved_utc": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
           "bytes": path.stat().st_size, "sha256": sha256(path)}
    old = next((r for r in rows if r["file"] == rel), None)
    if old is not None and not UPDATE:
        if old["sha256"] == new["sha256"]:
            print(f"        matches recorded version")
        else:
            MISMATCH.append(rel)
            print(f"  WARNING {rel} differs from the recorded version (recorded {old['retrieved_utc']}); "
                  f"MANIFEST.csv not changed", file=sys.stderr)
        return
    if manual and old is not None:      # --manifest-only --update-manifest: keep the recorded source details
        new.update(url=old["url"], retrieved_utc=old["retrieved_utc"])
    rows = [new if r["file"] == rel else r for r in rows] if old is not None else rows + [new]
    with open(MANIFEST, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["file", "url", "retrieved_utc", "bytes", "sha256"])
        w.writeheader(); w.writerows(rows)


def get(u, tries=3):
    """GET with retries; never raises. Returns (response or None, reason)."""
    reason = ""
    for k in range(tries):
        if "web.archive.org" in u:
            time.sleep(1.5)                    # the Internet Archive refuses rapid repeated requests
        try:
            r = requests.get(u, headers=UA, timeout=120)
            if r.status_code == 200 and len(r.content) > 2000:   # IPEDS returns a small HTML page on 404
                return r, ""
            reason = f"HTTP {r.status_code}" + ("" if r.status_code != 200 else f", only {len(r.content)} bytes")
            if r.status_code in (403, 404, 410):
                break                          # retrying will not help
        except requests.RequestException as e:
            reason = type(e).__name__
        if k < tries - 1:
            time.sleep(5 * (k + 1))
    return None, reason


def fetch(urls, dest, force, expected_sha=None, archive_fallback=True):
    """Download dest from the first url that works. Files with expected_sha (cited sources, recorded in
    SOURCES.csv) are checked against it and not added to MANIFEST.csv; all others are logged there."""
    if dest.exists() and not force:
        print(f"  have  {dest.relative_to(ROOT)}"); return True
    tried = list(urls)
    if archive_fallback and not any("web.archive.org" in u for u in urls):
        tried += [f"https://web.archive.org/web/2026id_/{u}" for u in urls]   # closest Internet Archive copy
    reasons = []
    for u in tried:
        r, why = get(u)
        if r is None:
            reasons.append(f"{u} ({why})"); continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        dest.write_bytes(r.content)
        print(f"  got   {dest.relative_to(ROOT)}  <- {u}")
        if expected_sha is None:
            log(dest, u)
        elif sha256(dest) == expected_sha:
            print("        matches recorded version")
        else:
            MISMATCH.append(str(dest.relative_to(ROOT)))
            print(f"  WARNING {dest.relative_to(ROOT)} differs from the recorded version in SOURCES.csv", file=sys.stderr)
        return True
    FAILED.append((str(dest.relative_to(ROOT)), "; ".join(reasons)))
    print(f"  FAILED {dest.name}: " + "; ".join(reasons), file=sys.stderr)
    return False


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--force", action="store_true")
    ap.add_argument("--skip-bls", action="store_true")
    ap.add_argument("--manifest-only", action="store_true",
                    help="no downloads: record files in data/raw that are missing from MANIFEST.csv (for files obtained by hand)")
    ap.add_argument("--update-manifest", action="store_true",
                    help="replace recorded checksums with those of the files now downloaded (use only when moving to newer data)")
    a = ap.parse_args()
    global UPDATE; UPDATE = a.update_manifest
    if a.manifest_only:
        for p in sorted(RAW.rglob("*")):
            if p.is_file() and p.name != "MANIFEST.csv" and "/sources/_incoming/" not in str(p):
                log(p, "provided manually (see README for source URL)", manual=True)
        print(f"checked {MANIFEST.relative_to(ROOT)}"); return
    ok = True

    print("NZ Education Counts workbook")
    ok &= fetch([CFG["nz"]["workbook_url"]], ROOT / CFG["nz"]["workbook_file"], a.force)

    print("IPEDS complete data files")
    ip = CFG["ipeds"]
    names = [ip["directory_file"]] + ip["dictionaries"] + \
            [t.format(y=y) for y in ip["years"] for t in ip["files_per_year"]] + \
            [ip["ef_file"].format(y=y) for y in ip["ef_years"]]
    for n in names:
        # IPEDS moved newer files to /complete-data-files/; older ones remain under /datacenter/data/
        ok &= fetch([b + n + ".zip" for b in ip["url_bases"]], RAW / "ipeds" / f"{n}.zip", a.force)

    f = CFG["funding"]
    print("OECD R&D statistics (SDMX)")
    for name, url in f["oecd"].items():
        ok &= fetch([url], RAW / "oecd" / name, a.force)
    print("Stats NZ R&D survey")
    ok &= fetch([f["statsnz_url"]], RAW / "statsnz" / f["statsnz_url"].rsplit("/", 1)[1], a.force)
    print("Stats NZ Business Employment Data (filled jobs by industry; fig 3 NZ panel)")
    u = CFG["nz_bed"]["url"]
    ok &= fetch([u], ROOT / CFG["nz_bed"]["raw_file"], a.force)
    print("NCSES HERD FY2024 table 9 (university R&D by field)")
    ok &= fetch([CFG["herd"]["url"]], ROOT / CFG["herd"]["file"], a.force)
    print("PhD pipeline: NCSES GSS 2024 data tables; Education Counts provider-based enrolments 2025")
    ph = CFG["phd"]
    ok &= fetch([ph["us_gss_zip_url"]], ROOT / ph["us_gss_zip"], a.force)
    ok &= fetch([ph["nz_enrolments_url"]], ROOT / ph["nz_enrolments_file"], a.force)
    print("BLS QCEW annual averages, private R&D firms by area (step 2b)")
    q = CFG["qcew"]
    for y in q["years"]:
        for n in q["industries"]:
            ok &= fetch([q["api_url"].format(year=y, naics=n)], RAW / "qcew" / f"qcew_{y}_a_{n}.csv", a.force)
    ok &= fetch([q["titles_url"]], RAW / "qcew" / "qcew_area_titles.csv", a.force)
    print("NCSES National Patterns + Federal Funds tables")
    for key in ("national_patterns", "federal_funds"):
        for t in f["ncses"][key + "_tables"]:
            u = f["ncses"][key].format(t=t)
            ok &= fetch([u], RAW / "ncses" / u.rsplit("/", 1)[1], a.force)
    print("NZ Treasury Budget expenditure workbooks (full; rows filtered by 05_filter_nz_budget.py)")
    for wb, u in f["nz_budget_workbooks"].items():
        ok &= fetch([u], RAW / "nzbudget" / f"{wb}-expenditure-data.xlsx", a.force)

    print("Cited sources behind data/manual (data/raw/sources/SOURCES.csv)")
    sp = RAW / "sources" / "SOURCES.csv"
    if sp.exists():
        for s in csv.DictReader(open(sp)):
            if s["status"] != "archived": continue
            # prefer the Internet Archive capture actually used, so the checksum can match
            u = f"https://web.archive.org/web/{s['archive_timestamp']}id_/{s['url']}" if s["archive_timestamp"] else s["url"]
            ok &= fetch([u], ROOT / s["file"], a.force, expected_sha=s["sha256"] or None)
    print("NZ Treasury Estimates PDFs, Vote BSI (cross-check only)")
    for yr, u in f["nz_estimates"].items():
        if yr.startswith("_"): continue
        ok &= fetch([u], RAW / "nzbudget" / u.rsplit("/", 1)[1], a.force)

    print("OPM Federal Workforce Data, employment snapshots (Step 3b; ~60-75 MB each)")
    o = CFG["opm"]
    for y, m, v in o["snapshots"].values():
        ok &= fetch([o["api"].format(yyyy=y, mm=m, version=v)], RAW / "opm" / f"employment_{y}{m}_{v}.parquet", a.force)

    print("Save Science Coalition job-loss tables (step 1d; transcribed into data/manual/science_job_losses_nz.csv)")
    for dest, u in CFG["save_science"]["files"].items():
        ok &= fetch([u], ROOT / dest, a.force)

    print("Archived source pages behind hand-built tables (data/manual)")
    for dest, u in CFG["source_pages"].items():
        if dest.startswith("_"): continue
        ok &= fetch([u], ROOT / dest, a.force)

    print("NZ Public Service Commission workforce data (Step 3c)")
    for n, u in CFG["nz_psc"]["files"].items():
        ok &= fetch([u], RAW / "nzpsc" / n, a.force)

    if not a.skip_bls:
        print("BLS CES series")
        b = CFG["bls"]
        for series, dest in ((b["series"], ROOT / b["raw_file"]), (b["rd_detail"]["series"], ROOT / b["rd_detail"]["raw_file"])):
          if dest.exists() and not a.force:
            print(f"  have  {dest.relative_to(ROOT)}")
          else:
            body = {"seriesid": list(series), "startyear": str(b["start_year"]), "endyear": str(b["end_year"])}
            if os.environ.get("BLS_API_KEY"): body["registrationkey"] = os.environ["BLS_API_KEY"]
            try:
                r = requests.post(b["api_url"], json=body, headers=UA, timeout=120).json()
            except (requests.RequestException, ValueError) as e:
                r = {"status": "FAILED", "message": type(e).__name__}
            if r.get("status") != "REQUEST_SUCCEEDED":
                print("  BLS request failed:", r.get("message"), file=sys.stderr); ok = False
                FAILED.append((str(dest.relative_to(ROOT)), f"BLS API: {r.get('message')}"))
            else:
                r["retrieved_utc"] = dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds")
                r["request"] = {k: v for k, v in body.items() if k != "registrationkey"}
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_text(json.dumps(r, indent=1))
                print(f"  got   {dest.relative_to(ROOT)}"); log(dest, b["api_url"])
    if FAILED:
        print(f"\n{len(FAILED)} download(s) failed. Download each by hand from the publisher's page (listed in "
              "outputs/article/data_sources.md and config.json) and save it at the path shown, then rerun:",
              *[f"  {f}" for f, _ in FAILED], sep="\n", file=sys.stderr)
    if MISMATCH:
        print(f"\n{len(MISMATCH)} file(s) differ from the versions recorded in MANIFEST.csv (the publisher has changed them):",
              *[f"  {m}" for m in MISMATCH], "Results may differ from the published ones. "
              "To run on them anyway, use ./run_all.sh --accept-changed; to adopt them as the new reference, --update-manifest.", sep="\n", file=sys.stderr)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
