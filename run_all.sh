#!/usr/bin/env bash
# Reproduce everything from raw inputs.
#   ./run_all.sh            use files already in data/raw, download anything missing
#   ./run_all.sh --offline  use only files already in data/raw (no network)
#   ./run_all.sh --refresh  re-download everything (new BLS vintage, revised IPEDS files) and record the new checksums
#   ./run_all.sh --accept-changed  continue when downloaded data differ from the recorded versions (results may differ)
#   SOURCES_OPTIONAL=1 ./run_all.sh --offline   public clone without data/raw/sources/ copies
set -euo pipefail
cd "$(dirname "$0")"

MODE=download; CHECK_ARGS=""
for arg in "$@"; do
  case "$arg" in
    --offline)        MODE=offline ;;
    --refresh)        MODE=refresh ;;
    --accept-changed) CHECK_ARGS="$CHECK_ARGS --accept-changed" ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done
case "$MODE" in
  offline) echo "== 00. offline: skipping downloads" ;;
  refresh) python3 scripts/00_download.py --force --update-manifest ;;
  *)       python3 scripts/00_download.py ;;
esac
echo "== 01. check every input is present and unchanged"; python3 scripts/01_check_inputs.py ${SOURCES_OPTIONAL:+--sources-optional} $CHECK_ARGS

echo "== 02. NZ extraction"; python3 scripts/02_extract_nz.py
echo "== 03. US IPEDS extraction"; python3 scripts/03_extract_us_ipeds.py
echo "== 04. BLS extraction"; python3 scripts/04_extract_bls.py
echo "== 05-06. funding extraction (Treasury rows, OECD, Stats NZ, NCSES)"; python3 scripts/05_filter_nz_budget.py && python3 scripts/06_extract_funding.py
echo "== 07. university staff statistics + figures (R)"; Rscript scripts/07_staff_analysis.R
echo "== 08-09. OPM federal workforce, before vs now"; python3 scripts/08_extract_opm.py; Rscript scripts/09_opm_analysis.R
echo "== 10. NZ public science workforce"; Rscript scripts/10_nz_workforce_analysis.R
echo "== 11-12. where US private R&D-firm jobs grew (QCEW)"; python3 scripts/11_extract_qcew.py && Rscript scripts/12_rd_geography.R
echo "== 13. NZ Budget appropriations (needs pdftotext)"; python3 scripts/13_extract_nz_budget.py
echo "== 14. funding statistics + figures (R)"; Rscript scripts/14_funding_analysis.R
echo "== 15. funding composition (field / purpose; who pays)"; Rscript scripts/15_composition.R
echo "== 16-17. science jobs lost, NZ vs US (Save Science definition)"; python3 scripts/16_extract_save_science.py && Rscript scripts/17_job_loss_tally.R
echo "== 18-19. PhD pipeline (US NCSES GSS; NZ Education Counts)"; python3 scripts/18_extract_phd.py && Rscript scripts/19_phd_pipeline.R
echo "== 20. since January 2025 (indicators with confidence labels)"; Rscript scripts/20_since_2025.R
echo "== 21-22. part-time (fractional) appointments"; python3 scripts/21_extract_fractional.py && Rscript scripts/22_fractional_appointments.R
echo "== 23. R&D spending as % of GDP, NZ vs US vs peers (OECD MSTI)"; Rscript scripts/23_rd_intensity.R
echo "== 24. article figures and supplementary tables"; Rscript scripts/24_article_figures.R
echo; for f in outputs/supporting/validation_report*.txt; do echo "--- $f"; cat "$f"; done
