# Data behind each figure and table in the manuscript

Figure and table numbers are the repository's article numbers (`outputs/article/figures/`, `outputs/article/tables/`).

## Where the files are

| What | Where |
|---|---|
| Downloaded data files, as downloaded | `data/raw/<source>/…`; one row per file in `data/raw/MANIFEST.csv` (source URL, date retrieved, size, SHA-256) |
| Tables built by hand from reports and web pages (one source per row) | `data/manual/*.csv` |
| Copies of the reports and web pages those tables cite | `data/raw/sources/`; one row per cited URL in `data/raw/sources/SOURCES.csv` (file, how and when it was captured, SHA-256) |
| Scripts | `scripts/NN_*.py` (extraction), `scripts/NN_*.R` (statistics and figures); run in order by `run_all.sh` |

`scripts/00_check_inputs.py` stops a run if any file listed in the manifests is missing or altered.

## Figures and tables

| Figure / table | Country | Dataset (publisher, landing page) | Table / variables | Period | Files | Scripts |
|---|---|---|---|---|---|---|
| **Fig 1** R&D spending as % of GDP (A over time; B by source of funds) | NZ, US, AUS, DNK, FIN, IRL; OECD median from all 38 members (Israel in Table S1 only) | OECD, Main Science and Technology Indicators (data-explorer.oecd.org) | G (total GERD), G_FB, G_FG, G_FA, G_FON; % of GDP | 2010–2024 (split year 2023) | `data/raw/oecd/oecd_msti_members.csv` | 22 |
| **Fig S1** Government-funded R&D as % of GDP | NZ, US, DNK, FIN, IRL; OECD median from all 38 members | OECD, Main Science and Technology Indicators (data-explorer.oecd.org) | G_FG (government-financed GERD); % of GDP | 2010–2024 | `data/raw/oecd/oecd_msti_members.csv` | 22 |
| **Fig 2** Job losses per million (A by sector, B by period) | NZ | Save Science Coalition job-loss tables (scientists.org.nz/Save-Science-Coalition) | Every row of the July 2024 report and the Feb 2025 update | mid-2023 to Feb 2025 | `data/raw/nz/save_science/save_science_report_2024-07.pdf`, `data/raw/nz/save_science/save_science_job_loss_update_20250212.pdf` | 17a, 17 |
| | NZ | Cuts announced after 12 Feb 2025 (news and union statements) | Roles cut, status | Feb 2025 to 2026 | `data/manual/science_job_losses_nz.csv` (sources in `data/raw/sources/`) | 17 |
| | US | Office of Personnel Management, Federal Workforce Data (data.opm.gov/explore-data/data/data-downloads) | Headcount, 12 federal science agencies; science occupations elsewhere | Jun 2023, Dec 2024, Dec 2025, Aug 2026 | `data/raw/opm/employment_202306_4.parquet`, `…202412_4`, `…202512_4`, `…202608_1` | 09, 17 |
| | US | University, laboratory and contractor layoffs (news, WARN notices) | Roles cut, status | Jul 2023 to 2026 | `data/manual/science_job_losses_us_nonfederal.csv` | 17 |
| | both | Population: Stats NZ; US Census Bureau Vintage 2025 | 30 Jun 2025; 1 Jul 2025 | — | `config.json` (`job_tally.population`, with source) | 17 |
| **Fig 3** Government science jobs lost (per million, % of workforce) | NZ | Crown research institute annual reports; Public Service Commission (Callaghan Innovation); announced cuts | Staff count as each reports it | 30 Jun 2023 to 2026 | `data/manual/nz_cri_staff.csv`, `data/raw/nzpsc/Crown-entity-FTE-changes-v3.csv`, `data/manual/science_job_losses_nz.csv` | 17 |
| | US | OPM Federal Workforce Data | Headcount, 12 science agencies (A); 6 research agencies (B) | 30 Jun 2023 to 31 Aug 2026 | `data/raw/opm/employment_202306_4.parquet`, `data/raw/opm/employment_202608_1.parquet` | 09, 17 |
| **Fig 4** University staff, headcount | NZ | Ministry of Education, Tertiary education workforce statistics (educationcounts.govt.nz/statistics/tertiary-staffing) | HNR.2, headcount by designation, 8 universities | 2016–2025 | `data/raw/nz/2025-Human-Resources-July-2026.xlsx` | 02, 05, 19 |
| | US | NCES, IPEDS (nces.ed.gov/ipeds/datacenter) | Human Resources: EAP (staff by occupation, tenure, FT/PT), S_IS (full-time instructional staff by rank); HD2024 (Carnegie class) | Fall 2016–2024; 277 R1/R2 universities | `data/raw/ipeds/EAP2016.zip` … `EAP2024.zip`, `S2016_IS.zip` … `S2024_IS.zip`, `HD2024.zip` | 03, 05 |
| **Fig 5** Full-time employment, comparable staff groups | both | as Fig S3 | Headcount-weighted % full-time for four paired groups (from Table S7; data in `outputs/supporting/tables/step11_fig5_full_time_comparison.csv`) | as Fig S3 | as Fig S3 | 21, 19 |
| **Fig 6** Doctoral students | NZ | Ministry of Education, Provider-based enrolments (educationcounts.govt.nz/statistics/tertiary-participation) | ENR.10, doctorates at universities, domestic vs international | 2017–2025 | `data/raw/nz/nz_provider_based_enrolments_2025.xlsx` | 14, 15 |
| | US | NCSES, Survey of Graduate Students and Postdoctorates, Fall 2025 (ncses.nsf.gov/surveys/graduate-students-postdoctorates-s-e/2025) | Table 1-7, SEH doctoral students by citizenship | 2017–2025 | `data/raw/ncses/nsf27303-data-tables-tables-excels.zip` | 14, 15 |
| **Fig 7** Government research funding | NZ | The Treasury, Budget 2023 and Budget 2026 expenditure data (treasury.govt.nz/publications/data/…) | Vote Business, Science and Innovation, sheet "Raw Data"; fund classes in Table S8 | 2018/19–2026/27 | `data/raw/nzbudget/b23-expenditure-data.xlsx`, `data/raw/nzbudget/b26-expenditure-data.xlsx`; cross-check `data/raw/nzbudget/est19-v1-buscin.pdf` … `est26-…` | 07a, 06, 07, 08 |
| | NZ | Fund classification (author) | Class per appropriation | — | `data/manual/nz_fund_classification.csv` | 08 |
| | US | NCSES, Federal Funds for R&D FY2024–25 (ncses.nsf.gov/surveys/federal-funds-research-development/2024-2025) | Table 77 (research by agency), Table 85 (by performer) | FY2016–2025 | `data/raw/ncses/nsf26316-tab077.xlsx`, `data/raw/ncses/nsf26316-tab085.xlsx` | 06, 08 |
| | both | OECD, Main Science and Technology Indicators (data-explorer.oecd.org) | GDP price index; 2020 PPP | 2016–2026 | `data/raw/oecd/oecd_msti_nzl_usa.csv` | 06, 08 |
| **Fig 8** Change since January 2025 | both | One indicator per row; measure, period, status and source for each in **Table S9** | | 2024–2026 | `data/manual/since2025_indicators.csv`, `data/manual/us_phd_recent_indicators.csv` (sources in `data/raw/sources/`); computed rows from `data/raw/opm/`, `data/raw/bls/bls_ces_2019_2026.json`, `data/raw/statsnz/business-employment-data-june-2026-quarter.zip`, `data/raw/nzbudget/`, `data/raw/ncses/nsf26316-tab077.xlsx`, `data/raw/nz/` | 18 |
| **Fig 9** Government science workforce | NZ | Te Kawa Mataaho Public Service Commission, Workforce data: workforce size (publicservice.govt.nz/data/workforce-data/public-sector-composition/workforce-size) | Departmental FTE; Crown entity FTE (Callaghan Innovation) | 30 Jun 2023 to 31 Mar 2026 | `data/raw/nzpsc/*.csv` | 11 |
| | NZ | Crown research institute annual reports | Staff count as each reports it (Table S3) | 30 Jun 2023 to 30 Jun 2025 | `data/manual/nz_cri_staff.csv` (reports in `data/raw/sources/`) | 11 |
| | US | OPM Federal Workforce Data | Headcount, all federal staff, 12 science agencies | 31 Dec 2024 to 31 Aug 2026 | `data/raw/opm/employment_202412_4.parquet`, `data/raw/opm/employment_202608_1.parquet` | 09, 10 |
| **Fig S4** Government science workforce, full | NZ | as Fig 9A, plus Stats NZ Research and development survey 2024 (stats.govt.nz/information-releases/research-and-development-survey-2024) | Table 12, government-sector R&D personnel | 2022–2024 | as Fig 9A; `data/raw/statsnz/research-and-development-survey-2024.xlsx` | 06, 11 |
| | US | OPM Federal Workforce Data | All staff, STEM occupations, doctorate holders | 31 Dec 2024 to 31 Aug 2026 | as Fig 9B | 09, 10 |
| **Fig S2** US staff, reclassification check | US | as Fig 4B | Same series, flagged university-categories removed | Fall 2016–2024 | as Fig 4B | 05, 19 |
| **Fig S3** Full-time employment by job category | NZ | Ministry of Education (as Fig 4A) | HNR.4 (academic FT/PT by designation), HNR.3 (research and general staff FT/PT, FTE), HNR.2 | 2025 | `data/raw/nz/2025-Human-Resources-July-2026.xlsx` | 20, 21 |
| | NZ | GNS Science, ESR and Plant & Food Research annual reports | GNS: full-time and part-time headcount; ESR, Plant & Food: part-time % | GNS 30 Jun 2023, 2025; ESR, Plant & Food 30 Jun 2023 | `data/manual/nz_cri_parttime.csv` (reports in `data/raw/sources/`) | 21 |
| | US | NCES IPEDS EAP | FT/PT by tenure status, contract length, occupation | 1 Nov 2024; 277 universities | `data/raw/ipeds/EAP2024.zip` | 20, 21 |
| | US | OPM Federal Workforce Data | Work schedule, ARS, USGS, NOAA, NIST, NIH, CDC | 31 Dec 2024 | `data/raw/opm/employment_202412_4.parquet` | 20, 21 |
| **Table S2** Job-loss rows and sources (Fig 2) | both | as Fig 2 | One row per cut, with source title and URL | | `data/manual/science_job_losses_nz.csv`, `data/manual/science_job_losses_us_nonfederal.csv`, Save Science PDFs (as Fig 2) | 17a, 19 |
| **Table S9** Since-2025 indicators (Fig 8) | both | as Fig 8 | Measure, period, status, source per point | | as Fig 8 | 18, 19 |
| **Table S3** Crown research institute staff counts (Figs 9, 3) | NZ | Institute annual reports | Before and after counts, measure, page | 2023–2025 | `data/manual/nz_cri_staff.csv` (reports in `data/raw/sources/`) | 19 |
| **Table S8** NZ fund classes (Fig 7) | NZ | Author's classification of Vote BSI appropriations | Class, rationale | | `data/manual/nz_fund_classification.csv` | 19 |
| **Table S1** R&D spending, all OECD members (Fig 1) | 38 members | OECD MSTI | G, G_FG; % of GDP; latest year per country | 2017–2025 (latest per country) | `data/raw/oecd/oecd_msti_members.csv` | 22 |
| **Table S5** US instructional staff by tenure status and contract length (Fig S3B, Fig 5) | US | as Fig S3 | Headcount, full-time, subtotals | 1 Nov 2024; 277 universities | `data/raw/ipeds/EAP2024.zip` | 20, 21 |
| **Table S6** NZ university staff by designation (Fig S3A, Fig 5) | NZ | as Fig S3 | Headcount, full-time, mean FTE of staff not full-time | 2025 | `data/raw/nz/2025-Human-Resources-July-2026.xlsx` | 20, 21 |
| **Table S7** Full-time share, closest equivalent categories (Fig 5) | both | as Fig S3 | Headcount-weighted % full-time; ESR and Plant & Food full-time counts estimated from their reported part-time % | as Fig S3 | as Fig S3 | 21 |
| **Table S4** NZ university staff, headcount and FTE, 2016 and 2025 (groups of Fig 4A; replaces former Table 1) | NZ | as Fig 4A | HNR.2, headcount and FTE by designation | 2016, 2025 | as Fig 4A | 19 |

## Numbers quoted in the text, and where they come from

| Text | Source |
|---|---|
| 146 vs 153 jobs per million | Fig 2 (`outputs/supporting/tables/step1d_job_loss_tally.csv`) |
| NZ academic staff +2% headcount, −3% FTE; lecturers + senior lecturers −21% (headcount and FTE) | Table S4 (MoE HNR.2) |
| Domestic PhD students 1% above 2017; US +15% since 2017 | Fig 6 (`outputs/supporting/tables/step1c_phd_students.csv`) |
| NSF the only agency with a real decline since 2016 | Fig 7B (NCSES Table 77) |
| −24% government scientists, −6% NZ, −29%/−20% new awards, −30%/−23% basic research, −10%/−3% health, −5%/+14% NZ PhD, US PhD changes | Fig 8 (Table S9) |
| NIH −41% / NSF −57% proposed; 2026 enacted −3% / +1%; 2027 request −55% / −12% | Requests: `data/manual/since2025_indicators.csv` (FY2026 from FABBS, Jun 2025; FY2027 from Harvard Office of Federal Relations). Enacted FY2026: `data/manual/us_appropriations_nih_nsf.csv` (CRS R43341 for NIH; AAS for NSF) |
| 24% and 25% of NIH and NSF grants cancelled | News sources cited in the manuscript; not in the repository |
