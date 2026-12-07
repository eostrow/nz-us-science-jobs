"""Step 1c: PhD pipeline. Reshapes doctoral-student counts for the US and NZ.

Inputs (config: phd)
  data/raw/ncses/nsf27303-data-tables-tables-excels.zip   NCSES GSS 2025 data tables
      table 1-7  : doctoral students in science, engineering & health (SEH) by citizenship, fall 2017-2025
      table 1-10 : full-time doctoral students, total and first-time, fall 2017-2025
  data/raw/nz/nz_provider_based_enrolments_2025.xlsx      Education Counts, sheet ENR.10
      doctorates (NZQF level 10) at universities, domestic vs international, 2016-2025 (all fields;
      a student enrolled at any time in the year)
Output: data/processed/phd_students.csv
  columns: country, year, group, measure, value
"""
import io, json, pathlib, re, zipfile
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())["phd"]
yr = lambda v: int(re.match(r"\d{4}", str(v)).group()) if re.match(r"\d{4}", str(v)) else None
rows = []

with zipfile.ZipFile(ROOT / CFG["us_gss_zip"]) as z:
    get = lambda t: pd.read_excel(io.BytesIO(z.read(next(n for n in z.namelist() if n.endswith(t)))), header=None)
    t7 = get("tab001-007.xlsx")
    start = t7.index[t7[0].astype(str).str.strip() == "Doctoral students"][0]
    for _, r in t7.loc[start + 1:].iterrows():
        y = yr(r[0])
        if y is None: break
        rows += [("US", y, "US citizens & permanent residents", "doctoral students, SEH (fall headcount)", r[2]),
                 ("US", y, "Temporary visa holders", "doctoral students, SEH (fall headcount)", r[4]),
                 ("US", y, "All", "doctoral students, SEH (fall headcount)", r[1])]
    t10 = get("tab001-010.xlsx")
    for _, r in t10.iterrows():
        y = yr(r[0])
        if y is None or y < 2017 or str(r[8]).strip() in ("na", "nan"): continue
        rows += [("US", y, "All", "first-time full-time doctoral students, SEH", r[8]),
                 ("US", y, "All", "full-time doctoral students, SEH", r[7])]

nz = pd.read_excel(ROOT / CFG["nz_enrolments_file"], sheet_name="ENR.10", header=None)
years = [int(v) for v in nz.iloc[3, 4:14]]
qual = nz[1].ffill(); dom = nz[2].ffill()
for grp, lab in (("Domestic", "Domestic"), ("International", "International"), ("Total", "All")):
    r = nz[(qual.astype(str).str.startswith("Doctorates")) & (dom == grp) & (nz[3].astype(str).str.strip() == "Universities")]
    assert len(r) == 1, grp
    rows += [("NZ", y, lab, "doctoral students, all fields (enrolled in year)", v) for y, v in zip(years, r.iloc[0, 4:14])]

out = pd.DataFrame(rows, columns=["country", "year", "group", "measure", "value"])
out["value"] = pd.to_numeric(out["value"])
out.to_csv(ROOT / "data" / "processed" / "phd_students.csv", index=False)
print(f"phd_students: {len(out)} rows; US {out[out.country=='US'].year.min()}-{out[out.country=='US'].year.max()}, NZ {out[out.country=='NZ'].year.min()}-{out[out.country=='NZ'].year.max()}")
