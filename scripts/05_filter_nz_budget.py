"""Step 7a: keep the Vote BSI science rows of the Treasury Budget expenditure workbooks.

Input   data/raw/nzbudget/<wb>-expenditure-data.xlsx  (full Treasury workbook, sheet "Raw Data")
Output  data/processed/<wb>_vote_bsi_science_rows.csv (+ .meta.json with the workbook SHA-256)

Filter: Vote = "Business, Science and Innovation" and Appropriation Name starting with one of
NZB_PREFIXES ("lnnovation" with a lower-case L is a typo in the B23 workbook).
"""
import datetime as dt, hashlib, json, pathlib, sys
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
CFG = json.loads((ROOT / "config.json").read_text())
RAW, OUT = ROOT / "data" / "raw" / "nzbudget", ROOT / "data" / "processed"
NZB_PREFIXES = ("Science, Innovation", "Science, lnnovation", "Research, Science", "Targeted Business")
KEEP = ["Vote", "App ID", "Parent ID", "Appropriation Name", "Category Name", "Appropriation or Category Type",
        "Amount $000", "Year", "Amount Type", "Portfolio Name"]

ok = True
for wb, url in CFG["funding"]["nz_budget_workbooks"].items():
    src = RAW / f"{wb}-expenditure-data.xlsx"
    if not src.exists():
        print(f"  MISSING {src.relative_to(ROOT)}", file=sys.stderr); ok = False; continue
    blob = src.read_bytes()
    d = pd.read_excel(src, sheet_name="Raw Data")
    d = d[(d.Vote == "Business, Science and Innovation") &
          d["Appropriation Name"].astype(str).str.startswith(NZB_PREFIXES)][KEEP]
    dest = OUT / f"{wb}_vote_bsi_science_rows.csv"
    d.to_csv(dest, index=False)
    meta = {"source": url, "file": str(src.relative_to(ROOT)), "sheet": "Raw Data",
            "sha256": hashlib.sha256(blob).hexdigest(), "bytes": len(blob), "n": len(d),
            "filter": "Vote = 'Business, Science and Innovation' and Appropriation Name starts with "
                      + ", ".join(f"'{p}'" for p in NZB_PREFIXES)}
    dest.with_suffix(".meta.json").write_text(json.dumps(meta, indent=1))
    print(f"  {dest.relative_to(ROOT)}: {len(d)} rows")
sys.exit(0 if ok else 1)
