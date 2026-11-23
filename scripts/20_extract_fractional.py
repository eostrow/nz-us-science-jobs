"""Step 11 (extraction): full-time / part-time status of university and government science staff.

No statistics here (done in 21_fractional_appointments.R); this script selects and stacks rows.

Inputs
  data/raw/nz/2025-Human-Resources-July-2026.xlsx   MoE HNR.3: all university staff by staff group
        (academic / research / other) x full-time / part-time, headcount and FTE, 2016-2025
  data/raw/ipeds/EAP{y}.zip                         IPEDS EAP: headcount by occupation x tenure status /
        contract length x full-time / part-time (1 Nov snapshot); codes in config ipeds.eap_codes_fractional
  data/raw/opm/employment_{yyyymm}_{v}.parquet      OPM status snapshots: work schedule of every employee
        of the six research-performing agencies (config opm.science_units, research subset below)
Outputs (data/processed/)
  nz_staff_group_ftpt.csv     measure, staff_group, status, year, value   (universities only)
  us_eap_fractional.csv       UNITID, EAPCAT, EAPTOT, EAPFT, EAPPT, year   (all institutions; panel chosen in R)
  opm_work_schedule.csv       snapshot, unit, stem, tenure_group, work_schedule, headcount
"""
import io, json, pathlib, zipfile
import openpyxl, pandas as pd, pyarrow.parquet as pq

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())
OUT = ROOT / "data" / "processed"

# ---- NZ: HNR.3 staff group x FT/PT (universities, all ages) ---------------------------------------------
wb = openpyxl.load_workbook(ROOT / CFG["nz"]["workbook_file"], read_only=True, data_only=True)
r = [list(x) for x in wb["HNR.3"].iter_rows(values_only=True)]
w = max(len(x) for x in r); r = [x + [None] * (w - len(x)) for x in r]
hdr = next(i for i, x in enumerate(r) if "Full-time" in x and "Part-time" in x)
status_at, cur = {}, None
for j, v in enumerate(r[hdr]):
    if v in ("Full-time", "Part-time", "Total"): cur = v
    status_at[j] = cur
yrow = hdr + 2
cols = {j: (status_at[j], int(v)) for j, v in enumerate(r[yrow]) if isinstance(v, (int, float)) and 2000 <= v <= 2100}
out, lab = [], [None] * 4                     # measure, subsector, staff group, age group (labels carried down)
for x in r[yrow + 1:]:
    if x[1] and str(x[1]).startswith("Notes"): break
    for k in range(4):
        if x[1 + k] is not None: lab[k] = str(x[1 + k]).strip()
    if lab[1] != "Universities" or lab[3] != "Total" or not any(isinstance(x[j], (int, float)) for j in cols):
        continue
    for j, (st, y) in cols.items():
        out.append(dict(measure=lab[0], staff_group=lab[2], status=st, year=y,
                        value=None if x[j] in (None, "nc") else float(x[j])))
d = pd.DataFrame(out)
d["measure"] = d.measure.replace({"Number of staff": "headcount", "Full-time equivalent staff (FTE)": "FTE"})
d.to_csv(OUT / "nz_staff_group_ftpt.csv", index=False)
print("nz_staff_group_ftpt:", len(d), "rows;", sorted(d.staff_group.unique()))

# ---- US: IPEDS EAP, extra tenure / contract / occupation codes ---------------------------------------------
codes = {int(k) for k in CFG["ipeds"]["eap_codes_fractional"]}
E = []
for y in CFG["ipeds"]["years"]:
    zf = zipfile.ZipFile(ROOT / "data" / "raw" / "ipeds" / f"EAP{y}.zip")
    m = [n for n in zf.namelist() if n.lower().endswith(".csv")]
    pick = next((n for n in m if n.lower() == f"eap{y}_rv.csv"), None) or next(n for n in m if n.lower() == f"eap{y}.csv")
    e = pd.read_csv(io.BytesIO(zf.read(pick)), encoding="utf-8-sig",
                    usecols=lambda c: c.strip() in {"UNITID", "EAPCAT", "EAPTOT", "EAPFT", "EAPPT"})
    e.columns = [c.strip() for c in e.columns]
    E.append(e[e.EAPCAT.isin(codes)].assign(year=y))
    print(f"  EAP{y} <- {pick}")
pd.concat(E).to_csv(OUT / "us_eap_fractional.csv", index=False)

# ---- US federal: work schedule at the research-performing agencies -----------------------------------------
units = CFG["fractional"]["opm_research_units"]
O = []
for label in CFG["fractional"]["opm_snapshots"]:
    y, m, v = CFG["opm"]["snapshots"][label]
    t = pq.read_table(ROOT / "data" / "raw" / "opm" / f"employment_{y}{m}_{v}.parquet",
                      columns=["agency_subelement_code", "stem_occupation", "tenure", "work_schedule"]).to_pandas()
    t = t[t.agency_subelement_code.isin(units)]
    g = t.groupby(["agency_subelement_code", "stem_occupation", "tenure", "work_schedule"], dropna=False).size()
    g = g.rename("headcount").reset_index().rename(columns={"tenure": "tenure_group"})
    g.insert(0, "snapshot", label); g.insert(1, "unit", g.pop("agency_subelement_code").map(units))
    O.append(g)
    print(f"  OPM {label}: {int(g.headcount.sum()):,} staff in {len(units)} research agencies")
pd.concat(O).to_csv(OUT / "opm_work_schedule.csv", index=False)
