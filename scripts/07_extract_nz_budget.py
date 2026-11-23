"""Step 7 (NZ) CROSS-CHECK: research-fund amounts from Treasury's Estimates of Appropriations (PDF).

The analysis uses Treasury's Budget expenditure data (actuals; scripts/06). This script reads the
Estimates PDFs independently, so that 08 can compare each fund's estimated actual (forecast made
about one month before the year ends) with the audited actual (CHECK 4).

Input : data/raw/nzbudget/est{yy}-v1-buscin.pdf  (Vote Business, Science and Innovation, one per Budget)
        data/manual/nz_estimates_pdf_funds.csv    (research funds to pick out of the PDFs, and the
                                                   workbook lines each corresponds to)
Output: data/processed/nz_budget_appropriations_all.csv   every appropriation line parsed (for audit)
        data/processed/nz_estimates_pdf_funds.csv          the selected research funds only

What each Estimates document provides (columns of the "Titles and Scopes of Appropriations" table):
  Estimates for Budget year B (e.g. est26 = Budget 2026, published May 2026):
    col 1  final budgeted amount for fiscal year B-1/B   (e.g. 2025/26)
    col 2  ESTIMATED ACTUAL for fiscal year B-1/B        (Treasury's figure ~1 month before year end)
    col 3  budget for fiscal year B/B+1                  (e.g. 2026/27)
NZ fiscal years run 1 July - 30 June. Amounts are NZ$ thousands, nominal, GST exclusive.
This script keeps all three; the analysis uses the estimated actual for each completed or nearly
completed year and the budget only for the most recent (not yet started) year.

Text is extracted with `pdftotext -layout` (poppler). Lines are matched on their trailing three
numeric columns; an appropriation title that wraps onto two lines is joined. Components of a
multi-category appropriation (MCA) are recorded with their parent MCA.
"""
import csv, json, pathlib, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw" / "nzbudget"
OUT = ROOT / "data" / "processed"; OUT.mkdir(parents=True, exist_ok=True)

NUM = r"(?:\(?[\d,]+\)?|-|N/A)"
ROW = re.compile(rf"^(?P<name>\S.*?)\s{{2,}}(?P<a>{NUM})\s+(?P<b>{NUM})\s+(?P<c>{NUM})\s*$")
TITLE_HINT = re.compile(r"\((?:M|A)\d+\)|\bMCA\b|\bMYA\b")
PORTFOLIO = re.compile(r"^(Science, Innovation and Technology|Research, Science and Innovation|Economic Development|"
                       r"Business, Science and Innovation)\s*:")


def num(s):
    s = s.strip()
    if s in ("-", "N/A"): return 0.0 if s == "-" else None
    neg = s.startswith("(")
    v = float(s.strip("()").replace(",", ""))
    return -v if neg else v


def text_of(pdf):
    return subprocess.run(["pdftotext", "-layout", str(pdf), "-"], check=True,
                          capture_output=True, text=True).stdout.splitlines()


def parse(pdf):
    m = re.search(r"est(\d\d)", pdf.name); B = 2000 + int(m.group(1))
    lines = text_of(pdf)
    # the Titles-and-Scopes table runs from the first "$000" header to the line totalling annual appropriations
    start = next(i for i, l in enumerate(lines) if "Titles and Scopes of Appropriations" in l)
    end = next(i for i, l in enumerate(lines) if i > start and
               re.match(r"\s*Total Annual Appropriations", l))
    # multi-year appropriations follow in their own table; include up to the next part heading
    end_mya = next((i for i, l in enumerate(lines) if i > end and re.match(r"\s*Total (Multi-Year|Multi-year)", l)), end)
    rows, parent, prev_text = [], None, ""
    for i in range(start, max(end, end_mya) + 1):
        raw = lines[i].rstrip()
        line = raw.strip()
        if not line or line.startswith("The Estimates of Appropriations") or "$000" in line:
            continue
        mrow = ROW.match(line)
        if not mrow:
            prev_text = line
            continue
        name = re.sub(r"\s+", " ", mrow.group("name")).strip()
        # wrapped title: second half carries the (Mxx)(Axx) tag, first half is the previous line
        if (TITLE_HINT.search(name) and not PORTFOLIO.match(name) and PORTFOLIO.match(prev_text or "")):
            name = f"{prev_text} {name}"
        is_title = bool(TITLE_HINT.search(name)) or bool(PORTFOLIO.match(name))
        if name.startswith("Total"):
            parent = None; prev_text = ""; continue
        if is_title:
            parent = name if "MCA" in name else None
            kind = "MCA" if "MCA" in name else ("MYA" if "MYA" in name or "Multi-Year" in name else "appropriation")
        else:
            kind = "MCA component" if parent else "other"
        rows.append(dict(document=pdf.name, budget_year=B,
                         prev_fiscal=f"{B-1}/{str(B)[2:]}", new_fiscal=f"{B}/{str(B+1)[2:]}",
                         line=i + 1, kind=kind, parent_mca=parent if kind == "MCA component" else "",
                         appropriation=name,
                         final_budgeted_prev=num(mrow.group("a")), est_actual_prev=num(mrow.group("b")),
                         budget_new=num(mrow.group("c"))))
        prev_text = ""
    rows += parse_mya(lines, pdf.name, B, {r["appropriation"] for r in rows})
    return rows


MYA_TITLE = re.compile(r"^(?P<name>(?:Research, Science and Innovation|Science, Innovation and Technology|"
                       r"Business, Science and Innovation)\s*:.*?\(M\d+\))\s{2,}Original Appropriation\s+[\d,]+\s*$")
MYA_ITEM = re.compile(r"(Estimated Actual for|Estimate for)\s+(\d{4})/\d{2}\s+(" + NUM + r")\s*$")


def parse_mya(lines, doc, B, seen):
    """Multi-year appropriations (e.g. National Science Challenges, 2019/20-2023/24) are not rows of
    the annual table; each has its own block: Original Appropriation, ..., 'Estimated Actual for
    B-1/B' and 'Estimate for B/B+1'. The first block per title is used (the same block is repeated
    in the detail section)."""
    out, done = [], set()
    for i, l in enumerate(lines):
        m = MYA_TITLE.match(l.strip())
        if not m: continue
        name = re.sub(r"\s+", " ", m.group("name")).strip()
        if name in done or name in seen: continue
        vals = {}
        for l2 in lines[i + 1:i + 25]:
            if MYA_TITLE.match(l2.strip()) or "Estimated Appropriation Remaining" in l2: break
            m2 = MYA_ITEM.search(l2)
            if m2: vals.setdefault((m2.group(1), int(m2.group(2))), num(m2.group(3)))
        done.add(name)
        out.append(dict(document=doc, budget_year=B, prev_fiscal=f"{B-1}/{str(B)[2:]}",
                        new_fiscal=f"{B}/{str(B+1)[2:]}", line=i + 1, kind="MYA", parent_mca="",
                        appropriation=name, final_budgeted_prev=None,
                        est_actual_prev=vals.get(("Estimated Actual for", B - 1)),
                        budget_new=vals.get(("Estimate for", B))))
    return out


def main():
    pdfs = sorted(RAW.glob("est*-v1-buscin.pdf"))
    if not pdfs: sys.exit(f"no Estimates PDFs in {RAW}")
    allrows = [r for p in pdfs for r in parse(p)]
    cols = list(allrows[0])
    with open(OUT / "nz_budget_appropriations_all.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols); w.writeheader(); w.writerows(allrows)

    cls = list(csv.DictReader(open(ROOT / "data" / "manual" / "nz_estimates_pdf_funds.csv")))
    out, unmatched = [], {c["fund"] for c in cls}
    for r in allrows:
        for c in cls:
            if re.search(c["match_regex"], r["appropriation"]) and (
                    not c["parent_regex"] or re.search(c["parent_regex"], r["parent_mca"] or "")) and (
                    not c["kind"] or c["kind"] == r["kind"]):
                out.append({**r, "fund": c["fund"], "workbook_regex": c["workbook_regex"]})
                unmatched.discard(c["fund"])
                break
    # A fund can appear on more than one line of one document when the Vote is restructured
    # (e.g. Budget 2026: the old Health Research Fund appropriation carries 2025/26, the new MCA
    # component carries 2026/27). Lines are summed per fund x document; regexes are written so an
    # MCA total and its own components are never both matched.
    agg = {}
    for r in out:
        k = (r["fund"], r["document"])
        if k not in agg:
            agg[k] = {**r, "line": str(r["line"])}
        else:
            a = agg[k]; a["line"] += f";{r['line']}"; a["appropriation"] += f" + {r['appropriation']}"
            for c in ("final_budgeted_prev", "est_actual_prev", "budget_new"):
                a[c] = (a[c] or 0) + (r[c] or 0)
    out = list(agg.values())
    with open(OUT / "nz_estimates_pdf_funds.csv", "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols + ["fund", "workbook_regex"]); w.writeheader(); w.writerows(out)
    print(f"{len(pdfs)} Estimates documents; {len(allrows)} appropriation lines; {len(out)} classified fund-years")
    for p in pdfs:
        got = sorted({r['fund'] for r in out if r['document'] == p.name})
        print(f"  {p.name}: {len(got)} funds: {', '.join(got)}")
    if unmatched: print("  never matched:", sorted(unmatched))


if __name__ == "__main__":
    main()
