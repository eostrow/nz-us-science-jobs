"""Step 3b: federal workforce before vs now (OPM Federal Workforce Data).

Input : data/raw/opm/employment_{yyyymm}_{version}.parquet  (config: opm.snapshots)
        OPM EHRI "status" snapshot: every active federal civilian employee on the last day of the month,
        one row per person (column `count` is always 1). Downloaded from data.opm.gov (01_download.py).
Output: data/processed/opm_workforce_counts.csv
        headcount by snapshot x department x agency_subelement x occupation type x education bracket
Requires pyarrow. Aggregation only; percentages are computed in R (10_opm_analysis.R).
"""
import json, pathlib
import pandas as pd, pyarrow.parquet as pq

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())["opm"]
COLS = ["snapshot_yyyymm", "department", "department_code", "agency_subelement", "agency_subelement_code",
        "stem_occupation", "stem_occupation_type", "education_level_bracket", "count"]
out = []
for label, (y, m, v) in CFG["snapshots"].items():
    f = ROOT / "data" / "raw" / "opm" / f"employment_{y}{m}_{v}.parquet"
    d = pq.read_table(f, columns=COLS).to_pandas()
    assert (d["count"].astype(int) == 1).all(), "expected one row per employee"
    g = (d.groupby(COLS[:-1], dropna=False).size().rename("headcount").reset_index())
    g.insert(0, "snapshot", label)
    out.append(g)
    print(f"{f.name}: {len(d):,} employees")
pd.concat(out).to_csv(ROOT / "data" / "processed" / "opm_workforce_counts.csv", index=False)
