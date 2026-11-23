"""Step 1 (NZ): reshape the Ministry of Education staffing workbook into tidy CSVs.

No statistics are computed here (that is done in R); this script only
un-pivots the published tables.

Input : data/raw/nz/2025-Human-Resources-July-2026.xlsx
          HNR.2  staff by subsector x designation (headcount and FTE), 2016-2025
          HNR.4  academic staff by subsector x designation x age x FT/PT (headcount)
          HNR.11 students (EFTS) per academic staff FTE, by subsector
Output: data/processed/nz_staff_by_designation.csv
        data/processed/nz_academic_ftpt.csv
        data/processed/nz_student_staff_ratio.csv
Note  : MoE rounds every cell to the nearest 5 (ratios are unrounded).
"""
import json, pathlib
import openpyxl, pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())
OUT = ROOT / "data" / "processed"; OUT.mkdir(parents=True, exist_ok=True)
wb = openpyxl.load_workbook(ROOT / CFG["nz"]["workbook_file"], read_only=True, data_only=True)


def rows(sheet):
    # read-only mode returns ragged rows; pad so every row has the same width
    r = [list(x) for x in wb[sheet].iter_rows(values_only=True)]
    w = max(len(x) for x in r)
    return [x + [None] * (w - len(x)) for x in r]


def is_year(v):
    return isinstance(v, (int, float)) and 2000 <= v <= 2100


# ---- HNR.2 : headcount + FTE by designation --------------------------------
r = rows("HNR.2")
yrow = next(i for i, x in enumerate(r) if sum(is_year(v) for v in x) >= 5)
ycols = {j: int(v) for j, v in enumerate(r[yrow]) if is_year(v)}
out, cur = [], [None] * 4          # forward-filled: measure, subsector, broad, detailed
for x in r[yrow + 1:]:
    if not any(isinstance(x[j], (int, float)) for j in ycols):
        if x[1] and str(x[1]).startswith("Notes"): break
        continue
    # Labels are printed only where they change, so carry each level forward.
    # The detailed designation is printed on every data row.
    for k in range(4):
        if x[1 + k] is not None: cur[k] = str(x[1 + k]).strip()
    for j, y in ycols.items():
        v = x[j]
        out.append(dict(measure=cur[0], subsector=cur[1], broad=cur[2], designation=cur[3],
                        year=y, value=None if v in (None, "nc") else float(v)))
d = pd.DataFrame(out)
d["measure"] = d.measure.replace({"Number of staff": "headcount", "Full-time equivalent staff (FTE)": "FTE"})
d.to_csv(OUT / "nz_staff_by_designation.csv", index=False)
print("nz_staff_by_designation:", len(d), "rows;", d.subsector.unique().tolist())

# ---- HNR.4 : academic FT/PT headcount (all ages) -------------------------------
r = rows("HNR.4")
hdr, yr = r[2], r[4]
status_at = {}; s = None
for j, v in enumerate(hdr):
    if v in ("Full-time", "Part-time", "Total"): s = v
    if is_year(yr[j]) and s: status_at[j] = (s, int(yr[j]))
out, cur = [], [None] * 4          # measure, subsector, designation, age
for x in r[5:]:
    if x is None or len(x) < 6 or not any(isinstance(x[j], (int, float)) for j in status_at): continue
    for k in range(4):
        if x[1 + k] is not None: cur[k] = str(x[1 + k]).strip()
    if cur[3] != "Total": continue
    for j, (st, y) in status_at.items():
        out.append(dict(measure=cur[0], subsector=cur[1], designation=cur[2], status=st, year=y,
                        value=None if x[j] in (None, "nc") else float(x[j])))
d = pd.DataFrame(out)
d["measure"] = d.measure.replace({"Number of staff": "headcount", "Full-time equivalent staff (FTE)": "FTE"})
d.to_csv(OUT / "nz_academic_ftpt.csv", index=False)
print("nz_academic_ftpt:", len(d), "rows")

# ---- HNR.11 : students per academic FTE ---------------------------------------
r = rows("HNR.11")
yrow = next(i for i, x in enumerate(r) if sum(is_year(v) for v in x) >= 5)
ycols = {j: int(v) for j, v in enumerate(r[yrow]) if is_year(v)}
out = []
for x in r[yrow + 1:]:
    if not x or x[1] is None or str(x[1]).startswith("Notes"): break
    for j, y in ycols.items():
        out.append(dict(subsector=str(x[1]).strip(), year=y, students_per_academic_fte=float(x[j])))
pd.DataFrame(out).to_csv(OUT / "nz_student_staff_ratio.csv", index=False)
print("nz_student_staff_ratio:", len(out), "rows")
