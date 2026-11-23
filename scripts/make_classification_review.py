"""Utility (not part of run_all.sh): build a review workbook for the NZ Budget fund classification.

Input : data/processed/nz_budget_lines.csv (06_extract_funding.py), data/manual/nz_fund_classification.csv
Output: docs/nz_fund_classification_review.xlsx
  sheet 'Review'  one row per Budget line: current class, rationale, NZ$m by fiscal year, total, and two blank
                  columns for the reviewer ('Reviewer class' with a drop-down of classes; 'Comment')
  sheet 'Classes' totals by class and definition
Run from the repository root:  python3 scripts/make_classification_review.py
"""
import pathlib
import pandas as pd
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

ROOT = pathlib.Path(__file__).resolve().parents[1]
B = pd.read_csv(ROOT / "data" / "processed" / "nz_budget_lines.csv")
C = pd.read_csv(ROOT / "data" / "manual" / "nz_fund_classification.csv")

def rule(a, c):
    for key in ((a, c), (a, "*"), (a, "=appropriation") if a == c else (None, None)):
        m = C[(C.appropriation == key[0]) & (C.category == key[1])]
        if len(m): return m.iloc[0]
    return None

B["fiscal"] = B.june_year.map(lambda y: f"{y-1}/{str(y)[2:]}")
basis = B.groupby("june_year").amount_type.first().map({"Actuals": "actual", "Estimated Actual": "est. actual", "Main Estimates": "Budget"})
wide = B.pivot_table(index=["appropriation", "category", "class"], columns="fiscal", values="nzd_m", aggfunc="sum").reset_index()
years = [c for c in wide.columns if "/" in str(c)]
wide["total"] = wide[years].sum(axis=1)
r = [rule(a, c) for a, c in zip(wide.appropriation, wide.category)]
for col in ("oecd_type_proxy", "main_recipients", "rationale"):
    wide[col] = [x[col] if x is not None else "" for x in r]
order = ["Investigator-led (basic)", "Health research (mixed)", "Mission-led / applied (contestable)", "Institutional / platform",
         "Business R&D support", "Talent, international & promotion", "Excluded"]
wide["k"] = wide["class"].map({c: i for i, c in enumerate(order)})
wide = wide.sort_values(["k", "total"], ascending=[True, False])

wb = Workbook(); ws = wb.active; ws.title = "Review"
hdr = ["Appropriation", "Category", "Current class", "Reviewer class", "Comment", "Main recipients", "Rationale (why this class)",
       "OECD type proxy"] + [f"{y} NZ$m ({basis[int('20' + y[-2:])]})" for y in years] + ["Total NZ$m"]
ws.append(hdr)
for _, x in wide.iterrows():
    ws.append([x.appropriation, x.category, x["class"], "", "", x.main_recipients, x.rationale, x.oecd_type_proxy] +
              [round(x[y], 2) if pd.notna(x[y]) else None for y in years] + [round(x.total, 2)])
bold = Font(bold=True); fill = PatternFill("solid", fgColor="FFF2CC")
for c in ws[1]: c.font = bold; c.alignment = Alignment(wrap_text=True, vertical="top")
for row in ws.iter_rows(min_row=2, min_col=4, max_col=5):
    for c in row: c.fill = fill
dv = DataValidation(type="list", formula1='"' + ",".join(order) + '"', allow_blank=True)
ws.add_data_validation(dv); dv.add(f"D2:D{ws.max_row}")
widths = [34, 34, 26, 26, 30, 22, 60, 12] + [11] * len(years) + [11]
for i, w in enumerate(widths, 1): ws.column_dimensions[get_column_letter(i)].width = w
for row in ws.iter_rows(min_row=2, min_col=7, max_col=7):
    for c in row: c.alignment = Alignment(wrap_text=True, vertical="top")
ws.freeze_panes = "D2"; ws.auto_filter.ref = ws.dimensions

cs = wb.create_sheet("Classes")
cs.append(["Class", "Budget lines", f"{years[0]} NZ$m", f"{years[-1]} NZ$m (Budget)", "Used in"])
for c in order:
    g = wide[wide["class"] == c]
    cs.append([c, len(g), round(g[years[0]].sum(), 1), round(g[years[-1]].sum(), 1),
               "excluded from all totals (administration, capital, non-research)" if c == "Excluded"
               else "research total (classes 1-5); not drawn as its own line" if c == "Talent, international & promotion"
               else "business R&D support line (fig 7a), not in research total" if c == "Business R&D support"
               else "research total (classes 1-5) and its own line in fig 7a"])
for c in cs[1]: c.font = bold
for i, w in enumerate([36, 14, 16, 22, 60], 1): cs.column_dimensions[get_column_letter(i)].width = w
cs.append([]); cs.append(["How to review: in 'Review', pick a class in the yellow 'Reviewer class' column only where you disagree, and say why in 'Comment'."])
out = ROOT / "docs" / "nz_fund_classification_review.xlsx"
wb.save(out); print(f"wrote {out.relative_to(ROOT)}: {len(wide)} lines")
