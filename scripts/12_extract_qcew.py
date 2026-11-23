"""Step 2b: where did US private R&D-firm jobs grow? Reshape QCEW annual averages by area.

Input : data/raw/qcew/qcew_{year}_a_{naics}.csv   BLS QCEW open-data API, annual averages, one file per
                                                  year x NAICS industry (541714 biotech R&D; 541715 other
                                                  physical, engineering & life-sciences R&D)
        data/raw/qcew/qcew_area_titles.csv        area code -> name
Output: data/processed/qcew_rd_by_area.csv
        columns: year, naics, level (national / state / msa / county), area_fips, area_title, emp, disclosed
2025 annual files (first release) have no MSA rows, so 2024->2025 is by state only.
Private ownership only (own_code 5), matching the CES private series. Suppressed cells (disclosure_code N)
are kept with emp = NA so they are counted, not silently dropped.
"""
import json, pathlib
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())["qcew"]
R = ROOT / "data" / "raw" / "qcew"
titles = pd.read_csv(R / "qcew_area_titles.csv", dtype=str).drop_duplicates("area_fips")   # the published file repeats every row
lvl = {18: "national", 58: "state", 48: "msa", 78: "county"}
out = []
for y in CFG["years"]:
    for n in CFG["industries"]:
        d = pd.read_csv(R / f"qcew_{y}_a_{n}.csv", dtype={"area_fips": str, "industry_code": str})
        d = d[(d.own_code == 5) & d.agglvl_code.isin(list(lvl))]
        out.append(pd.DataFrame({"year": y, "naics": n, "level": d.agglvl_code.map(lvl), "area_fips": d.area_fips,
                                 "emp": d.annual_avg_emplvl.where(d.disclosure_code.ne("N")),
                                 "disclosed": d.disclosure_code.ne("N")}))
out = pd.concat(out).merge(titles, on="area_fips", how="left")
out.to_csv(ROOT / "data" / "processed" / "qcew_rd_by_area.csv", index=False)
print(f"qcew_rd_by_area: {len(out)} rows; suppressed {int((~out.disclosed).sum())}")
