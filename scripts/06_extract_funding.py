"""Steps 5-6: reshape R&D funding sources into tidy CSVs. No statistics here (done in R).

Inputs (data/raw/)
  oecd/oecd_gerd_sof_nzl_usa.csv    OECD GERD by sector of performance x source of funds (SDMX, labelled CSV)
  oecd/oecd_gerd_tord_nzl_usa.csv   OECD GERD by sector of performance x type of R&D
  oecd/oecd_msti_nzl_usa.csv        OECD Main Science and Technology Indicators (incl. GDP deflator, PPP)
  ncses/nsf26313-tab006..009.xlsx   NCSES National Patterns: US R&D (total, basic, applied, development)
                                    by source of funds x performer, 1953-2024 (current and constant 2017 $)
  ncses/nsf26316-tab001.xlsx        NCSES Federal Funds: federal R&D obligations by type, FY1951-2025
  ncses/nsf26316-tab005/006.xlsx    NCSES Federal Funds: obligations by agency x type, FY2024 / FY2025 prelim.
  statsnz/research-and-development-survey-2024.xlsx  Stats NZ R&D survey, tables 6 (source) and 7 (type)

Outputs (data/processed/)
  oecd_gerd.csv, oecd_msti.csv, us_np_type_source.csv, us_fed_oblig_type.csv,
  us_fed_oblig_agency.csv, nz_rd_source.csv, nz_rd_type.csv
"""
import json, pathlib, re, sys, warnings
import openpyxl, pandas as pd

warnings.filterwarnings("ignore", category=UserWarning)
ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"; OUT = ROOT / "data" / "processed"; OUT.mkdir(parents=True, exist_ok=True)


def year(v):
    """NCSES marks provisional years '2023a', '2024b', '2025 (preliminary)'."""
    m = re.match(r"^\s*(\d{4})", str(v)); return int(m.group(1)) if m else None


# ---- OECD -----------------------------------------------------------------------------
keep = ["REF_AREA", "SECT_PERF", "Sector of performance", "SECT_FUND", "Sources of funds", "TYPE_RD",
        "Type of R&D", "UNIT_MEASURE", "PRICE_BASE", "BASE_PER", "TIME_PERIOD", "OBS_VALUE", "OBS_STATUS",
        "Observation status", "UNIT_MULT"]
g = pd.concat([pd.read_csv(RAW / "oecd" / f, low_memory=False).assign(dataset=f.split("_nzl")[0])
               for f in ["oecd_gerd_sof_nzl_usa.csv", "oecd_gerd_tord_nzl_usa.csv"]])
g[["dataset"] + keep].to_csv(OUT / "oecd_gerd.csv", index=False)
m = pd.read_csv(RAW / "oecd" / "oecd_msti_nzl_usa.csv", low_memory=False)
m[["REF_AREA", "MEASURE", "Measure", "UNIT_MEASURE", "PRICE_BASE", "BASE_PER", "TIME_PERIOD", "OBS_VALUE",
   "UNIT_MULT"]].to_csv(OUT / "oecd_msti.csv", index=False)
print("oecd_gerd:", len(g), "rows; oecd_msti:", len(m), "rows")

# ---- NCSES National Patterns: type x source x performer -------------------------------
rows = []
for tab, rd_type in [(6, "All R&D"), (7, "Basic research"), (8, "Applied research"), (9, "Experimental development")]:
    ws = openpyxl.load_workbook(RAW / "ncses" / f"nsf26313-tab{tab:03d}.xlsx", read_only=True).worksheets[0]
    r = [list(x) for x in ws.iter_rows(values_only=True)]
    src, perf = r[3], r[4]
    srcs, cur = [], None
    for c in range(len(perf)):
        if src[c]: cur = src[c]
        srcs.append(cur)
    block = None
    for x in r[5:]:
        if x[0] in ("Current $millions",) or (isinstance(x[0], str) and "current" in x[0].lower()):
            block = "current"; continue
        if isinstance(x[0], str) and "constant" in x[0].lower():
            block = "constant_2017"; continue
        y = year(x[0])
        if y is None or block is None: continue
        status = "estimate" if str(x[0]).endswith("b") else ("preliminary" if str(x[0]).endswith("a") else "final")
        for c in range(1, len(perf)):
            v = x[c]
            if v in (None, "", "NA", "na", "D", "i"): continue
            rows.append(dict(rd_type=rd_type, source=srcs[c], performer=perf[c], prices=block, year=y,
                             status=status, usd_millions=float(v)))
np_ = pd.DataFrame(rows)
np_.to_csv(OUT / "us_np_type_source.csv", index=False)
print("us_np_type_source:", len(np_), "rows;", np_.year.min(), "-", np_.year.max())

# ---- NCSES Federal Funds: obligations by type, FY ------------------------------------
ws = openpyxl.load_workbook(RAW / "ncses" / "nsf26316-tab001.xlsx", read_only=True).worksheets[0]
r = [list(x) for x in ws.iter_rows(values_only=True)]
hdr = r[3]; out = []
for x in r[4:]:
    y = year(x[0])
    if y is None: continue
    for c in range(1, len(hdr)):
        if x[c] in (None, "", "NA"): continue
        out.append(dict(fiscal_year=y, preliminary="prelim" in str(x[0]), measure=hdr[c], usd_thousands=float(x[c])))
pd.DataFrame(out).to_csv(OUT / "us_fed_oblig_type.csv", index=False)

# ---- NCSES Federal Funds: obligations by agency x type, FY2024 and FY2025 --------------
out = []
for tab, fy in [(5, 2024), (6, 2025)]:
    ws = openpyxl.load_workbook(RAW / "ncses" / f"nsf26316-tab{tab:03d}.xlsx", read_only=True).worksheets[0]
    r = [list(x) for x in ws.iter_rows(values_only=True)]
    start = next(i for i, x in enumerate(r) if x[0] == "All agencies")
    dept = None
    for x in r[start:]:
        if not x[0] or str(x[0]).startswith(("Note", "Source", "na =", "Key")): continue
        if all(v in (None, "") for v in x[1:5]):  # section label (e.g. 'Departments')
            continue
        name = str(x[0]).strip()
        if name.startswith("Department of") or name in ("All agencies",): dept = name
        try:
            vals = [float(v) for v in x[1:5]]
        except (TypeError, ValueError):
            continue
        out.append(dict(fiscal_year=fy, preliminary=fy == 2025, agency=name, is_department_total=name == dept,
                        total_rd=vals[0], basic=vals[1], applied=vals[2], development=vals[3]))
pd.DataFrame(out).to_csv(OUT / "us_fed_oblig_agency.csv", index=False)

# ---- NCSES Federal Funds table 2: obligations by type of R&D x field of R&D, FYs 2023-25 -------------
t2 = pd.read_excel(RAW / "ncses" / "nsf26316-tab002.xlsx", header=None)
hdr = t2.index[t2[0].astype(str).str.startswith("Type of R&D")][0]
fys = [year(v) for v in t2.iloc[hdr, 1:4]]
rows, rtype, block = [], None, None
for _, r in t2.iloc[hdr + 1:].iterrows():
    name = str(r[0]).strip()
    if name in ("Research", "Basic research", "Applied research", "Experimental development"): rtype = name; block = None; continue
    if name in ("Performer", "Field of R&D"): block = name; continue
    if rtype and block == "Field of R&D" and pd.notna(r[1]):
        rows += [dict(rd_type=rtype, field=name, fiscal_year=fy, usd_millions=float(v)) for fy, v in zip(fys, r[1:4])]
pd.DataFrame(rows).to_csv(OUT / "us_fed_oblig_field.csv", index=False)
print("us_fed_oblig_field:", len(rows), "rows")

# ---- NCSES Federal Funds historical tables: research obligations FY2016-25 -------------------------------
#   table 77 research by agency; 79 basic research by agency; 81 applied research by agency;
#   table 85 research by performer (all agencies), FY1967-2025. FY2025 preliminary. $ millions, current.
def num(v):
    if isinstance(v, (int, float)) and pd.notna(v): return float(v)
    return 0.0 if str(v).strip() == "*" else None   # "*" = < $500,000; "na"/blank = not applicable


rows = []
for tab, rtype in ((77, "Research"), (79, "Basic research"), (81, "Applied research")):
    d = pd.read_excel(RAW / "ncses" / f"nsf26316-tab{tab:03d}.xlsx", header=None)
    hdr = d.index[d[0].astype(str).str.strip() == "Agency"][0]
    fys = [year(v) for v in d.iloc[hdr, 1:] if pd.notna(v)]
    for _, r in d.iloc[hdr + 1:].iterrows():
        name = str(r[0]).strip()
        if name in ("nan", "Departments", "Other agencies") or name.startswith(("a ", "b ", "NOTE", "SOURCE", "*", "na ")): continue
        for fy, v in zip(fys, r[1:1 + len(fys)]):
            rows.append(dict(rd_type=rtype, agency=name, fiscal_year=fy, preliminary=fy == max(fys), usd_millions=num(v)))
pd.DataFrame(rows).to_csv(OUT / "us_fed_research_by_agency.csv", index=False)
print("us_fed_research_by_agency:", len(rows), "rows")

d = pd.read_excel(RAW / "ncses" / "nsf26316-tab085.xlsx", header=None)
cols = ["fiscal_year", "Total", "Federal agencies (intramural)", "FFRDCs", "Businesses", "Higher education",
        "Nonprofit organizations", "State and local governments", "Non-U.S. performers"]
perf = d[d[0].astype(str).str.match(r"^(19|20)\d\d")].iloc[:, :9].copy(); perf.columns = cols
perf["preliminary"] = perf.fiscal_year.astype(str).str.contains("prelim")
perf["fiscal_year"] = perf.fiscal_year.astype(str).str[:4].astype(int)
perf = perf.melt(id_vars=["fiscal_year", "preliminary"], var_name="performer", value_name="usd_millions")
perf["usd_millions"] = perf.usd_millions.map(num)
perf.to_csv(OUT / "us_fed_research_by_performer.csv", index=False)
print("us_fed_research_by_performer:", len(perf), "rows")

# ---- NCSES HERD FY2024 table 9: university R&D expenditures by field, FYs 2010-24 (all funders) -------------
t9 = pd.read_excel(RAW / "ncses" / "nsf26304-tab009.xlsx", header=None)
hdr = t9.index[t9[0].astype(str).str.strip() == "Field"][0]
yrs = [int(float(v)) for v in t9.iloc[hdr, 1:]]
broad = {"All R&D fields", "Science", "Computer and information sciences", "Geosciences, atmospheric sciences, and ocean sciences",
         "Life sciences", "Mathematics and statistics", "Physical sciences", "Psychology", "Social sciences", "Sciences nec",
         "Engineering", "Non-S&E"}
rows = []
for _, r in t9.iloc[hdr + 1:].iterrows():
    name = str(r[0]).strip()
    if name == "nan" or not any(isinstance(v, (int, float)) and pd.notna(v) for v in r[1:]): continue
    name = re.sub(r"[a-d]$", "", name) if name.endswith(("sciencea", "conservationa", "Anthropologya", "engineeringa")) else name
    for y, v in zip(yrs, r[1:]):
        rows.append(dict(field=name, level="broad" if name in broad else "detailed", year=y,
                         usd_thousands=float(v) if isinstance(v, (int, float)) and pd.notna(v) else None))
pd.DataFrame(rows).to_csv(OUT / "us_herd_field.csv", index=False)
print("us_herd_field:", len(rows), "rows")

# ---- Stats NZ R&D survey 2024, tables 6 (source of funds) and 7 (type of research) ------
wb = openpyxl.load_workbook(RAW / "statsnz" / "research-and-development-survey-2024.xlsx", read_only=True, data_only=True)


def statsnz_table(sheet, label):
    r = [list(x) for x in wb[sheet].iter_rows(values_only=True)]
    hdr_i = next(i for i, x in enumerate(r) if x and isinstance(x[0], str) and x[0].startswith(label))
    hdr = r[hdr_i]
    # year columns: '2018(4)', 2020, '2021(5)'...; a revision flag 'R' may sit in the next column
    ycols = {j: year(v) for j, v in enumerate(hdr) if year(v) and year(v) >= 2000 and "Change" not in str(v)}
    out, sector = [], None
    for x in r[hdr_i + 2:]:
        if not x or x[0] is None: continue
        name = str(x[0]).strip()
        if re.match(r"^\d+\.$", name) or name.startswith(("Note", "Source", "Symbols", "Figures", "Relative")): break
        vals = [v for v in x[1:] if v not in (None, "", "R")]
        if not vals:
            sector = name; continue
        # values appear in year order once 'R' flags and blanks are removed; Stats NZ marks
        # not-collected years with '...' and confidential cells with 'C'
        row = [v for v in x[1:] if v not in (None, "", "R")]
        for (j, y), v in zip(sorted(ycols.items()), row):
            out.append(dict(sector=sector, item=re.sub(r"\(\d+\)", "", name).strip(), year=y,
                            nzd_millions=float(v) if isinstance(v, (int, float)) else None,
                            flag=None if isinstance(v, (int, float)) else str(v)))
    return pd.DataFrame(out)


src = statsnz_table("6", "Source of funds"); typ = statsnz_table("7", "Type of research")
src.to_csv(OUT / "nz_rd_source.csv", index=False); typ.to_csv(OUT / "nz_rd_type.csv", index=False)
# tables 11-12: R&D personnel (headcount, FTE) by sector and occupation; used in Step 3c (NZ workforce)
per = pd.concat([statsnz_table("11", "Occupation").assign(measure="headcount"),
                 statsnz_table("12", "Occupation").assign(measure="FTE")])
per.rename(columns={"nzd_millions": "value"}).to_csv(OUT / "nz_rd_personnel.csv", index=False)
print("nz_rd_source:", len(src), "rows; nz_rd_type:", len(typ), "rows")
# tables 5 and 16: R&D by purpose of research (the sector expected to benefit; Stats NZ's nearest
# equivalent to a field breakdown). Table 5 = all sectors, detailed; table 16 = broad purpose by sector.
pur = pd.concat([statsnz_table("5", "Purpose of research").assign(table=5),
                 statsnz_table("16", "Broad purpose of research").assign(table=16)])
pur.to_csv(OUT / "nz_rd_purpose.csv", index=False)
print("nz_rd_purpose:", len(pur), "rows")


# ---- Step 7 (NZ): Treasury Budget expenditure data, Vote BSI science lines, classified ----------
# One row per appropriation line (or MCA category) x June year x amount type. Each workbook gives
# Actuals for completed years, the Estimated Actual for the year ending and Main Estimates for the
# next. Vintages are spliced (config: funding.nz_budget_vintages); the later vintage wins on overlap.
def strip(s):
    """Normalise whitespace (source uses non-breaking spaces) and drop the portfolio prefix."""
    s = re.sub(r"\s+", " ", str(s).replace("\xa0", " ")).strip()
    return re.sub(r"^(Science, .nnovation and Technology|Research, Science and Innovation): ", "", s)


CFG = json.loads((ROOT / "config.json").read_text())["funding"]
parts = []
for wb, first, last in CFG["nz_budget_vintages"]:
    d = pd.read_csv(ROOT / "data" / "processed" / f"{wb}_vote_bsi_science_rows.csv")
    parts.append(d[(d.Year >= first) & (d.Year <= last)].assign(vintage=wb))
B = pd.concat(parts)
B = pd.DataFrame({"vintage": B.vintage, "june_year": B.Year, "amount_type": B["Amount Type"],
                  "appropriation": B["Appropriation Name"].map(strip), "category": B["Category Name"].map(strip),
                  "approp_type": B["Appropriation or Category Type"], "nzd_m": B["Amount $000"] / 1000})
C = pd.read_csv(ROOT / "data" / "manual" / "nz_fund_classification.csv")
exact = {(a, c): k for a, c, k in zip(C.appropriation, C.category, C["class"])}


def classify(a, c):
    return exact.get((a, c)) or exact.get((a, "*")) or (exact.get((a, "=appropriation")) if a == c else None)


B["class"] = [classify(a, c) for a, c in zip(B.appropriation, B.category)]
un = B[B["class"].isna()][["appropriation", "category"]].drop_duplicates()
if len(un): sys.exit(f"unclassified NZ budget lines (add them to data/manual/nz_fund_classification.csv):\n{un.to_string()}")
B.to_csv(OUT / "nz_budget_lines.csv", index=False)

# overlap check: the same lines' actuals for the year both vintages report
ov = CFG["nz_budget_overlap_year"]; both = []
for wb in ("b23", "b26"):
    d = pd.read_csv(ROOT / "data" / "processed" / f"{wb}_vote_bsi_science_rows.csv")
    both.append(d[d.Year == ov].groupby("App ID")["Amount $000"].sum().rename(wb))
pd.concat(both, axis=1).reset_index().to_csv(OUT / "nz_budget_vintage_overlap.csv", index=False)
print(f"nz_budget_lines: {len(B)} rows, {B[['appropriation','category']].drop_duplicates().shape[0]} distinct lines, "
      f"{B['class'].nunique()} classes")
