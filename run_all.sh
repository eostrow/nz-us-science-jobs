#!/usr/bin/env bash
# Reproduce everything from raw inputs.
#   ./run_all.sh            use files already in data/raw, download anything missing
#   ./run_all.sh --offline  use only files already in data/raw (no network)
#   ./run_all.sh --refresh  re-download everything (new BLS vintage, revised IPEDS files)
#   SOURCES_OPTIONAL=1 ./run_all.sh --offline   public clone without data/raw/sources/ copies
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-}" in
  --offline) echo "== 0. offline: skipping downloads" ;;
  --refresh) python3 scripts/01_download.py --force ;;
  *)         python3 scripts/01_download.py ;;
esac
echo "== 0b. check every input is present and unchanged"; python3 scripts/00_check_inputs.py ${SOURCES_OPTIONAL:+--sources-optional}

echo "== 1a. NZ extraction";       python3 scripts/02_extract_nz.py
echo "== 1b. US IPEDS extraction"; python3 scripts/03_extract_us_ipeds.py
echo "== 2.  BLS extraction";      python3 scripts/04_extract_bls.py
echo "== 5-6. funding extraction (Treasury rows, OECD, Stats NZ, NCSES)"; python3 scripts/07a_filter_nz_budget.py && python3 scripts/06_extract_funding.py
echo "== 1-4. statistics + figures (R)"; Rscript scripts/05_analysis.R
echo "== 3b. OPM federal workforce, before vs now"; python3 scripts/09_extract_opm.py; Rscript scripts/10_opm_analysis.R
echo "== 3c. NZ public science workforce"; Rscript scripts/11_nz_workforce_analysis.R
echo "== 2b. where US private R&D-firm jobs grew (QCEW)"; python3 scripts/12_extract_qcew.py && Rscript scripts/13_rd_geography.R
echo "== 7.  NZ Budget appropriations (needs pdftotext)";  python3 scripts/07_extract_nz_budget.py
echo "== 5-8. funding statistics + figures (R)";          Rscript scripts/08_funding_analysis.R
echo "== 8b. funding composition (field / purpose; who pays)"; Rscript scripts/16_composition.R
echo "== 1d. science jobs lost, NZ vs US (Save Science definition)"; python3 scripts/17a_extract_save_science.py && Rscript scripts/17_job_loss_tally.R
echo "== 1c. PhD pipeline (US NCSES GSS; NZ Education Counts)"; python3 scripts/14_extract_phd.py && Rscript scripts/15_phd_pipeline.R
echo "== 9.  since January 2025 (indicators with confidence labels)"; Rscript scripts/18_since_2025.R
echo "== 11. part-time (fractional) appointments"; python3 scripts/20_extract_fractional.py && Rscript scripts/21_fractional_appointments.R
echo "== 12. R&D spending as % of GDP, NZ vs US vs peers (OECD MSTI)"; Rscript scripts/22_rd_intensity.R
echo "== 10. article figures and supplementary tables"; Rscript scripts/19_article_figures.R
echo; for f in outputs/supporting/validation_report*.txt; do echo "--- $f"; cat "$f"; done
