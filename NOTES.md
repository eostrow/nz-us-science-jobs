# Methods notes

These notes cover definitions, counting rules and checks that are too detailed for the figure legends.
Figure and table numbers are the article's. Data sources for each figure are in `outputs/article/data_sources.md`,
and the input files and scripts behind each figure are in `docs/DATA_BY_ARTICLE_FIGURE.md`.

## R&D spending as a percentage of GDP (Fig 1, Fig S1, Table S1)

- **Measures.** Total R&D is gross domestic expenditure on R&D (GERD) from all sources (OECD measure G). Panel B splits it by
  source of funds: business (G_FB), government (G_FG), rest of the world (G_FA), and higher education plus private non-profit
  (G_FON). All values are percentages of GDP. The sources sum to the total within 0.03 percentage points, and bar labels use the
  published totals. Australia does not report a breakdown by source to the OECD for these years.
- **Change in source of funds (Table S1).** For each member, the business- and government-financed shares of GERD are compared
  between the first year from 2010 with a breakdown by source of funds and the latest such year. Start years are 2010 for most
  members (2011–2012 for six, 2014 for Costa Rica); latest years range from 2017 (Mexico) to 2025. The business-financed share rose in
  27 of 37 members (median change +2.9 percentage points). In NZ it rose from 40.0% (2011) to 51.2% (2023), the 8th-largest increase,
  while the government-financed share fell from 41.4% to 27.2%. UK changes include two series breaks (2014 and 2018) in business R&D.
- **Data query.** OECD Main Science and Technology Indicators, dataflow `DSD_MSTI@DF_MSTI` (version 1.3), in the OECD Data
  Explorer (data-explorer.oecd.org). The SDMX query used is in `config.json` under `funding.oecd.oecd_msti_members.csv`. It
  covers the 38 members plus the OECD total, measures G, G_FB, G_FG, G_FA and G_FON, unit PT_B1GQ (% of GDP), from 2010.
- **OECD median.** For each year, this is the unweighted median of the members' values. Gaps between a member's survey
  years are filled by linear interpolation, with no extrapolation past the last reported year. The median is plotted only for years
  in which at least 30 members reported. The OECD total is the OECD's own aggregate (combined R&D spending divided by combined
  GDP). Because it is weighted by economy size, it closely tracks the US, so it is given in Table S1 but not plotted.
- **Ireland.** Irish GDP is inflated by the accounts of multinational companies, mainly profits booked in Ireland on intellectual
  property held there. As a result, R&D as a percentage of GDP understates Ireland's research effort relative to its domestic
  economy. Ireland's Central Statistics Office publishes modified gross national income (GNI*) to correct for this. Fig 1 uses GDP for all countries
  so that the comparison follows the OECD's standard measure.

## Science job losses (Fig 2, Table S2)

- **Window and scaling.** Both countries are counted from mid-2023 to 2026 and scaled per million people. The populations are
  5.32 million for NZ (Stats NZ, 30 June 2025) and 341.8 million for the US (US Census Bureau Vintage 2025, 1 July 2025).
- **What counts as a science job.** This follows the Save Science Coalition's definition: all roles at government science agencies
  and research institutes, all roles in university science faculties, and science roles elsewhere in government. The US equivalents
  are the 12 federal science agencies, federally funded laboratories, science occupations at other federal agencies, and university
  research units.
- **Narrow definition (bars).** Confirmed losses in clearly identified science roles. Where a source gives a range, the narrow count
  uses the low end. US federal losses are the change in staff at the 12 science agencies from 31 December 2024 to 31 August 2026
  (OPM). The agencies grew in 2023–24, so counting from December 2024 does not offset 2025–26 losses against earlier hiring.
- **Broad definition (whiskers).** This adds proposed cuts not yet carried out, university layoffs not broken down by role, research
  contractors, and staff in STEM occupations at federal agencies outside the 12 science agencies.
- **Scope rule.** Whether a loss is counted, and under which definition, depends on the jobs affected, not on the cause of the cut.
  A university layoff that names research units or research staff counts under the narrow definition. A layoff across a whole
  institution that is not broken down by role counts under the broad definition only. This holds whether the layoff followed federal
  grant cuts or a university's own budget shortfall. Research centres outside science as commonly defined (for example, social-science
  centres) are excluded.
- **Table S2 `counted_in` values.**
  - `narrow` rows are counted under both definitions.
  - `broad only` rows are counted under the broad definition only.
  - `excluded` rows are listed but not counted, for example because they overlap another row or fall outside the scope rule.
- **NZ counts.** The Save Science Coalition's tables (July 2024 report and 12 February 2025 update) are parsed from the archived
  PDFs by `17a_extract_save_science.py`, and the parsed totals are checked against the totals printed in the PDFs. Cuts announced
  after 12 February 2025 are in `data/manual/science_job_losses_nz.csv`. The Save Science counts are cuts announced and are not
  net of hiring, so the US university and laboratory counts are not netted either.
- **Periods (Fig 2B).** The Save Science lines are undated, so they are assigned to mid-2023 to 2024. US federal losses are split
  at the December 2025 OPM snapshot, and the other cuts are dated by announcement.

## Government science jobs (Figs 3, 9, S3; Table S3)

- **Fig 3** uses official staff counts in both countries from 30 June 2023. Panel A compares the six Crown research institutes (CRIs)
  plus Callaghan Innovation with the 12 US federal science agencies. Panel B compares the six CRIs with the six federal agencies that
  carry out intramural research (USDA Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC). Regulators, funders, DOE and
  NASA are left out of panel B.
- **NZ dates.** CRI counts are from annual reports to 30 June 2025. Callaghan Innovation's count is from the Public Service Commission
  to 31 March 2026. Cuts announced since then are shown in a lighter colour: Bioeconomy Science Institute voluntary redundancies
  (confirmed February 2026) and Callaghan Innovation staff without a confirmed transfer (proposed June 2026). Two NZ items whose
  timing was unclear were left out, because they may already be in the June 2025 counts.
- **Staff measures.** Each CRI reports staff differently: full-time equivalents, permanent full-time equivalents, or headcounts that
  include contractors, research associates or subsidiaries (Table S3). Levels cannot be compared between institutes, but the
  percentage change within an institute can. AgResearch data begin on 30 June 2022. NIWA does not publish a staff total.
- **US.** Headcounts come from OPM Federal Workforce Data monthly employment files (snapshots June 2023, December 2024, December
  2025 and August 2026). STEM occupations (Fig S4) are OPM's science, engineering, technology and mathematics occupation groups.
  NZ does not publish agency-level counts of STEM occupations or doctorate holders.

## University staff (Fig 4, Table S4, Fig S2)

- **NZ.** Ministry of Education tertiary workforce statistics, Table HNR.2, all eight universities, all fields of study. The
  Ministry rounds every cell to the nearest 5, and notes that the boundary between senior lecturers and lecturers is reported
  inconsistently. Other teaching staff (assistant lecturers, senior tutors, tutors, visiting academics and teaching fellows) are
  defined by role. The Ministry does not record contract type, so this group includes some permanent posts.
- **US.** IPEDS Human Resources files, counted on 1 November of each year. Institutions are R1 and R2 universities in the 2021
  Carnegie classification (`C21BASIC` 15 or 16). The panel is balanced: 277 of 279 universities reported staff in every year from 2016
  to 2024. The Air Force Institute of Technology never reports staff. Penn State Main Campus has no records for 2020–2021, and its
  2019 record consolidates the branch campuses. Revised IPEDS files are used where available, and 2024 files are provisional. Rank
  is collected for full-time staff only. The EAP "All staff" total excludes graduate assistants.
- **Headcount, not FTE.** Fig 4 plots headcounts in both countries. The NCES convention for FTE (full-time plus one-third of
  part-time) is an assumption, not a measured value, so it was not used. NZ full-time equivalents, which the Ministry reports
  directly, are given in Table S4.
- **Reclassification check (Fig S2).** For each university and staff category, a series is flagged if staff change by more than 100
  people and more than 50% between consecutive years, or rise from zero by more than 100. Such jumps are consistent with staff being
  moved between IPEDS categories or with reporting units being merged. They are also consistent with genuine large-scale hiring, so
  the flag cannot separate the two, and the thresholds are a choice. A flagged university is removed from that category only. All
  277 universities are kept in Fig 4B. NZ publishes national totals only, so the check cannot be run there.

## Full-time employment (Fig 5, Fig S3, Tables S5–S7)

- **NZ universities.** The Ministry counts staff as full-time only if they were employed full-time for the whole year. Staff who
  joined or left during the year are therefore counted as not full-time, so NZ full-time percentages are lower limits. The mean FTE of
  staff not counted as full-time is (total FTE − full-time headcount) / (total headcount − full-time headcount). Full-time staff are
  1.0 FTE.
- **NZ government research organisations.** Only GNS Science, ESR and Plant & Food Research report a full-time or part-time figure.
  ESR and Plant & Food Research report a rounded part-time percentage (17%), so their full-time counts are estimated from it. The
  Plant & Food Research percentage refers to salaried staff and is applied to its total headcount of 975.
- **US.** IPEDS full-time status on 1 November 2024 is defined by each institution. For the six federal research agencies, full-time
  staff are those on full-time work schedules on 31 December 2024 (OPM).
- **Category equivalences (Table S7, Fig 5).** The pairings are the closest available matches, not identical categories.

  | Comparison | New Zealand | United States |
  |---|---|---|
  | Senior academic staff | Professors, associate professors, senior lecturers | Tenured faculty |
  | Entry-level academic staff | Lecturers | Tenure-track faculty |
  | Other teaching staff | Other teaching staff (including tutors) | Staff not on the tenure track (all contract lengths) and without faculty status |
  | All academic / instructional staff | All academic staff | All instructional staff |
  | Research-only staff | Research staff | Research staff |
  | Government research organisations | GNS Science, ESR, Plant & Food Research | Six federal research agencies |

  NZ lecturers include fixed-term as well as continuing appointments. US tenure-track faculty exclude assistant professors who are
  not on the tenure track. Percentages are weighted by headcount (total full-time staff divided by total staff).

## Doctoral students (Fig 6)

NZ counts are students enrolled at any time in the year (Ministry of Education, Table ENR.10, all fields). US counts are fall
headcounts of doctoral students in science, engineering and health (NCSES Survey of Graduate Students and Postdoctorates,
Table 1-7). Domestic students are US citizens and permanent residents. International students hold temporary visas. The NZ border
was closed to most new international students from 2020 until 31 July 2022.

## Research funding (Fig 7, Table S8)

- **Unit.** All money is in constant 2020 US dollars at purchasing power parity:
  V(2020 PPP) = V(t) / (P(t) / P(2020)) / PPP(2020). Here P is the country's GDP price deflator (OECD, 2020 = 1) and PPP(2020) is
  NZ$1.423 per US$ (1 for the US). This reproduces the OECD's constant-PPP GERD exactly. It does not capture research-specific cost
  growth. Deflators are published to 2025, so NZ 2026/27 uses the 2025 deflator.
- **Year conventions.** NZ fiscal years run 1 July to 30 June and are labelled by both years (2025/26). NZ year J−1/J is deflated
  with the price index of year J−1, as the OECD does for NZ GERD. US federal fiscal years end on 30 September and carry the end year.
- **NZ amounts.** These come from the Treasury's Budget expenditure data workbooks (Budget 2023 and Budget 2026), Vote Business,
  Science and Innovation. They use audited actuals for 2018/19–2024/25, the estimated actual for 2025/26 and the Budget for 2026/27.
  The Estimates of Appropriations PDFs are used only as a cross-check. Their estimated actuals differ from the audited actuals by a
  median of 0.7% (largest difference 18.6%).
- **NZ fund classes.** Every Vote BSI science line is assigned to a class in `data/manual/nz_fund_classification.csv` (Table S8). Only
  the Marsden Fund is unambiguously basic research. The other assignments are judgements. The total in Fig 7A is the sum of all classes
  except business R&D support. From 2026/27, Endeavour and part of SSIF become Priority Research for NZ, and the Partnered Research
  Fund moves into Commercialisation and Partnership. Class shares are therefore not comparable between 2025/26 and 2026/27, but the
  total is. Vote BSI does not include the R&D Tax Incentive, university PBRF and tuition funding, or Vote Health.
- **US.** NCSES Federal Funds for R&D, federal obligations for basic plus applied research, by funding agency (Table 77) and by
  performer (Table 85). These are two breakdowns of the same total, so the series overlap. FY2026 NIH and NSF appropriations are
  budget authority, not obligations, so they are not plotted.

## Changes since January 2025 (Fig 8, Table S9)

- **Status labels** describe the number, not the source:
  - Official: the agency's or funder's final figure.
  - Preliminary: the agency's or funder's own figure, which may be revised.
  - Announced: a plan not yet carried out, such as a budget, an expected number of grants or a planned cut.
  - Estimate: data obtained from a university association, an education data organisation, a grant tracker, or a news report, or calculated from their figures.
- **Funding versus grants.** Annual funding is in real terms (adjusted for inflation), whereas money for new grants is nominal. A new
  grant round can therefore fall more steeply than the annual appropriation that pays for several overlapping rounds.
- **NZ grant rounds.** The 2026 Marsden round is the last under the Marsden Fund Council, and the Health Research Council is to be
  disestablished by 2028, so the NZ grant figures may not predict future rounds.
- **Rows not plotted.** Rows marked (not plotted) in Table S9 are kept for reference.

## Validation checks

Each script writes its checks to `outputs/supporting/validation_report*.txt` and stops if one fails. The main checks are:

- **NZ.** University totals for 2025 equal the Ministry's published headline (headcount 30,950; FTE 21,245).
- **US instructional staff.** Full-time instructional staff are identical in the IPEDS EAP and S_IS files in every year from 2016 to 2024.
- **US IPEDS national totals.** National Fall 2023 counts (50 states and DC) are compared with NCES Digest Table 314.10.

  | Staff group | Difference from Digest |
  |---|---|
  | Faculty (instruction, research and public service) | +0.27% |
  | Graduate assistants | +0.02% |
  | Other staff (everyone outside the faculty group) | +15.7% |

  Other staff does not reconcile. It is calculated as EAP "All staff" minus the faculty group. "All staff" excludes graduate
  assistants, so they are not counted twice. The cause of the difference has not been identified. No article figure or table uses
  this group: every US university number in the article comes from inside the faculty group, which reconciles.
- **Funding.**
  - The PPP conversion reproduces OECD constant-PPP GERD (maximum difference 0.00%).
  - Stats NZ total R&D equals OECD NZ GERD for 2018–2024.
  - The two Treasury workbooks agree on the 2021/22 actuals.
  - Every NZ Budget line is classified.
- **Inputs.** `scripts/00_check_inputs.py` confirms that every downloaded file and every archived source matches its recorded
  SHA-256 checksum, and that every URL cited in `data/manual/` has an archived copy.

## Hand-built inputs (`data/manual/`)

These tables were built by hand from reports and web pages, so they are where judgement enters. Each row has a source. The rows that
reach a figure or a number in the article were checked by reopening the source. The results are recorded in the `verified`,
`verified_date` and `verification_note` columns:

- `verified`: the value was seen in the source.
- `corrected`: the value was fixed.
- `partly_verified`: the value was derived or comes from a secondary source.

## Limitations

- NZ and US staff categories are not identical. The comparisons are of the closest matches, and differences in definitions are noted
  where they matter.
- Neither the NZ nor the US university staff data separate science from other fields.
- US IPEDS staff data end on 1 November 2024, before the 2025 federal grant terminations. US university losses since then come from
  announced layoffs.
- IPEDS 2024 files are provisional and BLS series are revised monthly. `data/raw/MANIFEST.csv` records which versions produced
  these outputs.
