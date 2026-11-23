"""Step 2: flatten the saved BLS API response into a tidy monthly CSV.

Input : data/raw/bls/bls_ces_2019_2026.json  (written by 01_download.py)
        data/raw/bls/bls_ces_rd_detail_2019_2026.json  (NAICS 5417 by detailed industry)
Output: data/processed/bls_ces_monthly.csv, data/processed/bls_ces_rd_detail.csv
        columns: series_id, label, date (first of month), value (thousands, SA), preliminary
"""
import json, pathlib
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())["bls"]
def flatten(raw_file, labels, out_name):
    raw = json.loads((ROOT / raw_file).read_text())
    rows = []
    for s in raw["Results"]["series"]:
        for o in s["data"]:
            if not o["period"].startswith("M") or o["period"] == "M13": continue
            rows.append(dict(series_id=s["seriesID"], label=labels.get(s["seriesID"], s["seriesID"]),
                             date=f'{o["year"]}-{o["period"][1:]}-01', value=float(o["value"]),
                             preliminary=any(f.get("code") == "P" for f in o.get("footnotes", []))))
    d = pd.DataFrame(rows).sort_values(["series_id", "date"])
    d.to_csv(ROOT / "data" / "processed" / out_name, index=False)
    print(f"{out_name}: {len(d)} rows, retrieved {raw.get('retrieved_utc', 'unknown')}")

flatten(CFG["raw_file"], CFG["series"], "bls_ces_monthly.csv")
# Breakdown of scientific R&D services (NAICS 5417) by detailed industry, to explain its 2019-2023 rise
flatten(CFG["rd_detail"]["raw_file"], CFG["rd_detail"]["series"], "bls_ces_rd_detail.csv")

# ---- NZ counterpart: Stats NZ Business Employment Data (BED), filled jobs by industry, quarterly ----------
# Source: Stats NZ "Business employment data: June 2026 quarter" (machine-readable CSV inside the zip).
# Filled jobs = jobs held by employees, from tax (PAYE) records; ANZSIC06 industry divisions; seasonally adjusted.
import io, zipfile
NZ = json.loads((ROOT / "config.json").read_text())["nz_bed"]
with zipfile.ZipFile(ROOT / NZ["raw_file"]) as z:
    name = next(n for n in z.namelist() if n.endswith(".csv"))
    b = pd.read_csv(io.BytesIO(z.read(name)))
b = b[(b.Group == "Industry by employment variable") & (b.Series_title_1 == "Filled jobs") &
      (b.Series_title_3 == "Seasonally adjusted") & (b.Series_title_2.isin(NZ["industries"]))]
per = b.Period.map(lambda p: f"{p:.2f}")
b = pd.DataFrame({"series_ref": b.Series_reference, "industry": b.Series_title_2,
                  "date": pd.to_datetime(per.str[:4] + "-" + per.str[5:7] + "-01"),   # quarter-end month
                  "filled_jobs": b.Data_value, "status": b.STATUS})
b.sort_values(["industry", "date"]).to_csv(ROOT / "data" / "processed" / "nz_bed_filled_jobs.csv", index=False)
print(f"nz_bed_filled_jobs: {len(b)} rows, {b.date.min():%Y-%m} to {b.date.max():%Y-%m}")
