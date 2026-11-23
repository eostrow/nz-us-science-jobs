"""Step 1d input: parse the Save Science Coalition job-loss tables from the archived PDFs (no hand transcription).

Inputs : data/raw/nz/save_science/save_science_report_2024-07.pdf          Table 1 (p12): roles cut 2023/24
         data/raw/nz/save_science/save_science_job_loss_update_20250212.pdf  update table: cuts Jul 2024-12 Feb 2025
         data/manual/science_job_losses_nz.csv   cuts announced after 12 Feb 2025 (researched, one source per row)
Output : data/processed/science_job_losses_nz.csv   all NZ rows (Save Science lines parsed here + later cuts)
Checks : parsed totals equal the totals printed in the PDFs (349-359 roles; 211 roles).
Requires pdftotext (poppler). Run from the repository root:  python3 scripts/17a_extract_save_science.py
"""
import pathlib, re, subprocess, sys
import pandas as pd

ROOT = pathlib.Path(__file__).resolve().parents[1]
SS = ROOT / "data" / "raw" / "nz" / "save_science"
R1, R2 = SS / "save_science_report_2024-07.pdf", SS / "save_science_job_loss_update_20250212.pdf"
U1 = "https://scientists.org.nz/resources/Documents/PressReleases/(For%20print%20-%20updated)%20Save%20Science%20Report.pdf"
U2 = "https://scientists.org.nz/resources/Documents/Save%20Science/20250212%20-%20FINAL%20-%20Update%20to%20Science%20Under%20Threat%20job%20loss%20table.pdf"

def text(pdf):
    return subprocess.run(["pdftotext", "-layout", str(pdf), "-"], capture_output=True, text=True, check=True).stdout

# first line of each organisation's cell in the PDF table -> (organisation, sector)
ORG1 = {"Callaghan Innovation": ("Callaghan Innovation", "callaghan"), "National Institute of": ("NIWA", "cri_pro"),
        "Scion": ("Scion", "cri_pro"), "Department of": ("Department of Conservation", "ministry"),
        "Ministry for Primary": ("Ministry for Primary Industries", "ministry"), "Ministry of Business,": ("MBIE", "ministry"),
        "Ministry for the": ("Ministry for the Environment", "ministry"), "Waka Kotahi New": ("NZ Transport Agency", "ministry"),
        "Massey University": ("Massey University", "university"), "Otago University": ("University of Otago", "university"),
        "Victoria University": ("Victoria University of Wellington", "university")}
ORG2 = {"Callaghan": ("Callaghan Innovation", "callaghan"), "Manaaki Whenua": ("Manaaki Whenua Landcare Research", "cri_pro"),
        "Institute of": ("ESR", "cri_pro"), "GNS Science": ("GNS Science", "cri_pro"), "AgResearch": ("AgResearch", "cri_pro")}

rows = []
t1 = text(R1)
tab = t1[t1.index("Table 1. Science-related"):t1.index("* See Appendix 1")]
for line in tab.splitlines():
    m = re.match(r"^\s(\S.*?)\s{2,}(\d+)\s*(?:[-–]\s*(\d+))?\s*(?:or more\s+)?roles\b", line)
    if m and m.group(1).strip() in ORG1:
        org, sec = ORG1[m.group(1).strip()]
        lo = int(m.group(2)); hi = int(m.group(3)) if m.group(3) else lo
        rows.append(dict(organisation=org, sector=sec, roles_low=lo, roles_high=hi, date="2023/24", tranche="save_science_2024",
                         source_title="Save Science Coalition (2024) Science Under Threat, Table 1 (p12)", source_url=U1,
                         note="'or more'" if "or more" in line else ""))
tot1 = re.search(r"approximately\s+(\d+)\s*-\s*(\d+)\s+science roles", t1)

t2 = text(R2)
for line in t2.splitlines():
    m = re.match(r"^\s(\S.*?)\s{2,}(\d+)\b", line)
    if m and m.group(1).strip() in ORG2:
        org, sec = ORG2[m.group(1).strip()]
        n = int(m.group(2))
        rows.append(dict(organisation=org, sector=sec, roles_low=n, roles_high=n, date="2024-07 to 2025-02",
                         tranche="save_science_2025_update", source_title="Save Science Coalition (12 Feb 2025) Update on job losses",
                         source_url=U2, note=line[m.end():].strip()[:60]))
tot2 = re.search(r"further\s+(\d+)\s+job cuts", t2)

ss = pd.DataFrame(rows).assign(country="NZ", status="proposed_or_confirmed", count_in="central", scope="Save Science definition",
                               verified="parsed from archived PDF")
a = ss[ss.tranche == "save_science_2024"]; b = ss[ss.tranche == "save_science_2025_update"]
ok1 = (a.roles_low.sum(), a.roles_high.sum()) == (int(tot1.group(1)), int(tot1.group(2)))
ok2 = b.roles_low.sum() == int(tot2.group(1))
print(f"Save Science 2024 table: {len(a)} lines, {a.roles_low.sum()}-{a.roles_high.sum()} roles (PDF says {tot1.group(1)}-{tot1.group(2)}) {'OK' if ok1 else 'MISMATCH'}")
print(f"Save Science Feb 2025 update: {len(b)} lines, {b.roles_low.sum()} roles (PDF says {tot2.group(1)}) {'OK' if ok2 else 'MISMATCH'}")
if not (ok1 and ok2 and len(a) == len(ORG1) and len(b) == len(ORG2)):
    sys.exit("Save Science parse failed: check the PDF layout")

later = pd.read_csv(ROOT / "data" / "manual" / "science_job_losses_nz.csv")
later = later[later.tranche == "post_feb2025"]
out = pd.concat([ss, later], ignore_index=True)[later.columns.tolist()]
out.to_csv(ROOT / "data" / "processed" / "science_job_losses_nz.csv", index=False)
print(f"wrote data/processed/science_job_losses_nz.csv: {len(ss)} Save Science lines + {len(later)} later rows")
