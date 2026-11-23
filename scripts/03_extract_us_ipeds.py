"""Step 1 (US): reduce IPEDS complete data files to tidy institution-level CSVs.

No aggregation or statistics here (done in R): this script only selects the
needed rows/columns from each year's files and stacks the years.

Inputs (data/raw/ipeds/; each may be the downloaded .zip or the extracted .csv)
  HD2024   directory: UNITID, name, state, control, 2021 Carnegie class (C21BASIC)
  EAP{y}   employees by assigned position: headcount by occupational category,
           tenure/faculty status, full-time / part-time         (1 Nov snapshot)
  S{y}_IS  full-time instructional staff by academic rank x tenure status
  EF{y}A   fall enrolment by attendance status (full-time / part-time); ef_years only
If a revised file (*_rv.csv) is inside a zip, it is used in preference to the original.

Outputs (data/processed/)
  us_institutions.csv, us_eap.csv, us_sis.csv, us_enrollment.csv
"""
import io, json, pathlib, zipfile
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())["ipeds"]
RAW = ROOT / "data" / "raw" / "ipeds"; OUT = ROOT / "data" / "processed"
OUT.mkdir(parents=True, exist_ok=True)


def load(name, usecols):
    """Read IPEDS file `name` from RAW: prefer *_rv.csv, from zip or loose csv."""
    stem = name.lower(); src = None
    z = RAW / f"{name}.zip"
    if z.exists():
        zf = zipfile.ZipFile(z); members = [m for m in zf.namelist() if m.lower().endswith(".csv")]
        pick = next((m for m in members if m.lower() == f"{stem}_rv.csv"), None) or \
               next(m for m in members if m.lower() == f"{stem}.csv")
        buf, src = io.BytesIO(zf.read(pick)), f"{z.name}:{pick}"
    else:
        for cand in (f"{stem}_rv.csv", f"{stem}.csv"):
            if (RAW / cand).exists(): buf, src = RAW / cand, cand; break
    if src is None: raise FileNotFoundError(f"{name}: no zip or csv in {RAW}")
    d = pd.read_csv(buf, encoding="utf-8-sig", usecols=lambda c: c.strip() in usecols)
    d.columns = [c.strip() for c in d.columns]
    print(f"  {name:10s} <- {src}  ({len(d):,} rows)")
    return d


hd = load(CFG["directory_file"], {"UNITID", "INSTNM", "STABBR", "CONTROL", CFG["carnegie_variable"]})
hd.rename(columns={CFG["carnegie_variable"]: "carnegie"}).to_csv(OUT / "us_institutions.csv", index=False)

eap_codes = {int(k) for k in CFG["eap_codes"]}
efl = {int(k) for k in CFG["ef_levels"]}
E, S, N = [], [], []
for y in CFG["years"]:
    e = load(f"EAP{y}", {"UNITID", "EAPCAT", "EAPTOT", "EAPFT", "EAPPT", "EAPTYP", "EAPMED"})
    E.append(e[e.EAPCAT.isin(eap_codes)].assign(year=y))
    s = load(f"S{y}_IS", {"UNITID", "SISCAT", "HRTOTLT"})
    S.append(s.assign(year=y))
for y in CFG["ef_years"]:
    n = load(CFG["ef_file"].format(y=y), {"UNITID", "EFALEVEL", "EFTOTLT"})
    N.append(n[n.EFALEVEL.isin(efl)].assign(year=y))

pd.concat(E).to_csv(OUT / "us_eap.csv", index=False)
pd.concat(S).to_csv(OUT / "us_sis.csv", index=False)
pd.concat(N).to_csv(OUT / "us_enrollment.csv", index=False)
print("wrote us_institutions, us_eap, us_sis, us_enrollment")
