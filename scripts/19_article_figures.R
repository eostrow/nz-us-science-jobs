# Step 10: article figures (Figs 1-9, S1-S3) and supplementary source tables (S1-S4).
#
# Panels are built by the analysis scripts and saved as ggplot objects (data/processed/ggplot_*.rds);
# this script assembles them with one layout rule and reader-facing captions:
#   * panel letters A, B at 28 pt (2 x cowplot's 14 pt), on the line of each panel title (titles are
#     indented to make room; nothing is added above the titles)
#   * paired NZ/US panels: NZ first (left or top), equal plot areas, shared axis for the plotted measure
#   * caption for each figure (written to captions.md, not drawn on the image): what is plotted, definitions, source (agency, dataset, table, landing page)
# Outputs: outputs/article/figures/fig*.png, outputs/article/figures/captions.md,
#          outputs/article/tables/TableS1-S4*.csv
#
# Run from the repository root:  Rscript scripts/19_article_figures.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
OUT <- "outputs/article/figures"; TOUT <- "outputs/article/tables"
dir.create(OUT, showWarnings = FALSE, recursive = TRUE); dir.create(TOUT, showWarnings = FALSE, recursive = TRUE)
P <- function(f) readRDS(file.path("data/processed", f))
cfg <- jsonlite::fromJSON("config.json")
pop <- map_dbl(cfg$job_tally$population, "value")

LAB_PT <- 28                              # panel letters: 2 x cowplot default (14 pt)
indent <- strrep("\u2003", 3)             # em spaces on the title line: room for the panel letter
panel_theme <- theme(plot.title.position = "plot", plot.caption = element_blank(), plot.margin = margin(6, 8, 5, 8))
titled <- function(p, title) p + labs(title = paste0(indent, title), caption = NULL) + panel_theme
lettered <- function(plots, ncol, align = "hv", axis = "tblr", ...)
  plot_grid(plotlist = plots, ncol = ncol, align = align, axis = axis, labels = LETTERS[seq_along(plots)],
            label_size = LAB_PT, label_x = 0.004, hjust = 0, label_y = 1, vjust = 1.05, ...)

# rel_widths that give side-by-side panels equal plotting areas: total width minus each plot's fixed parts
# (axis labels, strips, margins), split equally between the panels
equal_widths <- function(plots, total_in) {
  pdf(NULL); on.exit(dev.off())
  fixed <- map_dbl(plots, function(p) {
    g <- ggplotGrob(p); w <- g$widths
    sum(map_dbl(seq_along(w), \(i) if (any(grid::unitType(w[i], recurse = TRUE)[[1]] == "null")) 0 else
      grid::convertWidth(w[i], "in", valueOnly = TRUE)))
  })
  panel <- (total_in - sum(fixed)) / length(plots)
  fixed + panel
}

captions <- list()
finish <- function(fig, name, caption, width, height) {
  # figure saved without its caption; captions go to captions.md
  ggsave(file.path(OUT, paste0(name, ".png")), fig, width = width, height = height, dpi = 300, bg = "white")
  captions[[name]] <<- caption
  message(sprintf("%s: %.1f x %.1f in", name, width, height))
}

# ---- source pages (pages that carry the download link) -------------------------------------------------
SRC <- list(
  moe_staff = "Ministry of Education, Tertiary education workforce statistics (educationcounts.govt.nz/statistics/tertiary-staffing)",
  moe_enrol = "Ministry of Education, Provider-based enrolments (educationcounts.govt.nz/statistics/tertiary-participation)",
  ipeds     = "National Center for Education Statistics, Integrated Postsecondary Education Data System (IPEDS), complete data files (nces.ed.gov/ipeds/datacenter)",
  gss       = "National Center for Science and Engineering Statistics (NCSES), Survey of Graduate Students and Postdoctorates in Science and Engineering: Fall 2025 (ncses.nsf.gov/surveys/graduate-students-postdoctorates-s-e/2025)",
  fedfunds  = "NCSES, Federal Funds for Research and Development: Fiscal Years 2024-25 (ncses.nsf.gov/surveys/federal-funds-research-development/2024-2025)",
  treasury  = "The Treasury, Budget 2023 and Budget 2026 Data from the Estimates of Appropriations, expenditure data workbooks (treasury.govt.nz/publications/data/budget-2023-data-estimates-appropriations-2023-24; treasury.govt.nz/publications/data/budget-2026-data-estimates-appropriations-2026-27)",
  msti      = "OECD, Main Science and Technology Indicators, GDP price index and purchasing power parities (data-explorer.oecd.org)",
  opm       = "US Office of Personnel Management, Federal Workforce Data, monthly employment files (https://data.opm.gov)",
  psc       = "Te Kawa Mataaho Public Service Commission, Workforce data: workforce size, Departmental FTE changes and Crown entity FTE changes (publicservice.govt.nz/data/workforce-data/public-sector-composition/workforce-size)",
  rdsurvey  = "Stats NZ, Research and development survey: 2024, Table 12 (stats.govt.nz/information-releases/research-and-development-survey-2024)",
  savesci   = "Save Science Coalition job-loss tables, July 2024 and February 2025 (scientists.org.nz/Save-Science-Coalition)",
  pop       = sprintf("Population: NZ %.2f million at 30 June 2025 (Stats NZ, National population estimates); US %.1f million at 1 July 2025 (US Census Bureau, Vintage 2025 national population totals, census.gov/data/datasets/time-series/demo/popest/2020s-national-total.html)",
                      pop["NZ"] / 1e6, pop["US"] / 1e6))

# ---- supplementary source tables ----------------------------------------------------------------------
nzl <- read_csv("data/processed/science_job_losses_nz.csv", show_col_types = FALSE)
usl <- read_csv("data/manual/science_job_losses_us_nonfederal.csv", show_col_types = FALSE)
tS1 <- bind_rows(
  nzl |> transmute(country, organisation, roles_low, roles_high, status, date = as.character(date), counted_in = recode(count_in, central = "strict", high = "broad only", excluded = "excluded"), source_title, source_url),
  usl |> transmute(country, organisation, roles_low, roles_high, status, date = as.character(announce_date), counted_in = recode(count_in, central = "strict", high = "broad only", excluded = "excluded"), source_title, source_url))
write_csv(tS1, file.path(TOUT, "TableS2_job_loss_sources.csv"))
captions[["TableS2_job_loss_sources"]] <- paste0(
  "Table S2. Science job losses from mid-2023 to 2026, one row per announcement, with its source (Fig 2). roles_low and roles_high, the ",
  "range of roles stated by the source; status, as reported (e.g. confirmed, proposed); counted_in: strict, counted in the strict and broad ",
  "definitions (confirmed losses in clearly identified science roles); broad only, counted in the broad definition only (proposed cuts, ",
  "university layoffs not broken down by role, research contractors); excluded, listed for completeness but not counted (e.g. overlaps ",
  "with another row). US federal agency staff changes are from OPM and are not listed row by row.")

s9 <- read_csv("outputs/supporting/tables/step9_since2025_fig.csv", show_col_types = FALSE)
man <- read_csv("data/manual/since2025_indicators.csv", show_col_types = FALSE) |> filter(!is.na(fig_key)) |>
  transmute(key = fig_key, country = recode(country, NZ = "New Zealand", US = "United States"), source_title, source_url)
computed_src <- c(
  gov_sci_staff = "US Office of Personnel Management, Federal Workforce Data (data.opm.gov)",
  uni_staff = "NZ: Ministry of Education, Tertiary education workforce statistics, HNR.2; US: Bureau of Labor Statistics, Current Employment Statistics, series CES6561130001 (bls.gov/ces)",
  rd_services = "NZ: Stats NZ, Business employment data (stats.govt.nz); US: Bureau of Labor Statistics, Current Employment Statistics, series CES6054170001 (bls.gov/ces)",
  gov_research = "NZ: The Treasury, Budget expenditure data; US: NCSES, Federal Funds for R&D, Table 77",
  health = "NZ: The Treasury, Budget expenditure data (Health Research Fund); US: NCSES, Federal Funds for R&D, Table 77 (NIH)",
  phd_domestic = "NZ: Ministry of Education, Provider-based enrolments, ENR.10; US: NCSES, Survey of Graduate Students and Postdoctorates, Fall 2025, Table 1-7",
  phd_intl = "NZ: Ministry of Education, Provider-based enrolments, ENR.10; US: NCSES, Survey of Graduate Students and Postdoctorates, Fall 2025, Table 1-7",
  phd_new = "NCSES, Survey of Graduate Students and Postdoctorates, Fall 2025, Table 1-10; domestic and international split from InfoBrief NSF 27-307, Table 1",
  phd_offers = "Association of American Universities data reported by the Washington Post")
tS2 <- s9 |> left_join(man, by = c("key", "country")) |>
  mutate(source = coalesce(source_title, computed_src[key])) |>
  transmute(group, indicator, country, pct_change = round(pct, 1), measure = what, status = confidence, source, source_url)
# indicators listed in Table S9 but not plotted (fig_key = s2_only)
s2x <- read_csv("data/manual/since2025_indicators.csv", show_col_types = FALSE) |> filter(fig_key == "s2_only") |>
  transmute(group = "Grants", measure = paste0(indicator, ", ", period, " vs ", comparison), indicator = paste0(indicator, " (not plotted)"),
            country = recode(country, NZ = "New Zealand", US = "United States"), pct_change = round(pct_change, 1), status = confidence,
            source = source_title, source_url)
tS2 <- bind_rows(tS2, s2x)
write_csv(tS2, file.path(TOUT, "TableS9_since2025_indicators.csv"))

cri_src <- read_csv("data/manual/nz_cri_staff.csv", show_col_types = FALSE)
tS3 <- cri_src |> transmute(institute = entity, successor_2025, staff_measure = measure, before_period, before, after_period, after,
                            source_before, source_after, pages = page_before_after)
write_csv(tS3, file.path(TOUT, "TableS3_nz_research_institute_staff.csv"))
tS4 <- read_csv("data/manual/nz_fund_classification.csv", show_col_types = FALSE)
write_csv(tS4, file.path(TOUT, "TableS8_nz_fund_classes.csv"))

# =========================================================================================================
# Fig 2: science jobs lost per million people, by sector (A) and by period (B); shared x axis
# =========================================================================================================
jl <- P("ggplot_job_losses.rds")
xmax <- ceiling(max(jl$wk$per_million_high) * 1.32 / 10) * 10
xs <- scale_x_continuous(limits = c(0, xmax), expand = expansion(mult = c(0, 0)))
f1a <- titled(jl$by_sector + xs, "Science jobs lost, mid-2023 to 2026, by sector")
f1b <- titled(jl$by_period + xs, "Science jobs lost, by period")
fig2 <- lettered(list(f1a, f1b), ncol = 1, align = "v", axis = "lr", rel_heights = c(1.15, 0.95))
finish(fig2, "fig2_job_losses", paste0(
  "Science jobs lost from mid-2023 to 2026 per million people. (A) By sector; bars, strict definition; whiskers, broad definition ",
  "(adds proposed cuts, university layoffs not broken down by role, research contractors, and STEM occupations ",
  "outside the 12 US federal science agencies). (B) Strict definition, by period of loss. Science jobs follow the Save Science Coalition ",
  "definition: all roles at government science agencies and research institutes, all roles in university science faculties, and ",
  "science roles elsewhere in government. NZ: announced cuts. ", SRC$savesci, "; later cuts from news reports and union statements. ",
  "US: change in federal staff, 31 December 2024 to 31 August 2026 (", SRC$opm, "); university and laboratory layoffs announced from ",
  "July 2023, from news reports. Sources for every row: Table S2. ", SRC$pop, "."), width = 9, height = 6.4)

# =========================================================================================================
# Fig 3: net staff change, all government science organisations (A) and research-performing only (B)
# =========================================================================================================
both <- bind_rows(jl$s1$data |> mutate(fig = "A"), jl$s2$data |> mutate(fig = "B"))
fs1a <- titled(jl$s1 + labs(subtitle = NULL), "Government science organisations")
fs1b <- titled(jl$s2 + labs(subtitle = NULL) + theme(legend.position = "none"), "Research-performing organisations only")
# same x range per measure in A and B
tot1 <- jl$s1$layers[[3]]$data; tot2 <- jl$s2$layers[[3]]$data
lim <- bind_rows(tot1, tot2) |> summarise(value = max(value) * 1.22, .by = metric) |> mutate(lab = factor("New Zealand", levels = levels(tot1$lab)))
fs1a <- fs1a + geom_blank(data = lim, aes(value, lab), inherit.aes = FALSE)
fs1b <- fs1b + geom_blank(data = lim, aes(value, lab), inherit.aes = FALSE)
figS2 <- lettered(list(fs1a, fs1b), ncol = 1, align = "v", axis = "lr", rel_heights = c(1.18, 1))
finish(figS2, "fig3_government_science_jobs", paste0(
  "Decrease in official staff counts at government science organisations, per million people and as a percentage of staff before the cuts. ",
  "Dark segments, change in official staff counts; pale segments, cuts announced since the last NZ count (Bioeconomy Science Institute ",
  "voluntary redundancies, confirmed February 2026; Callaghan Innovation staff without a confirmed transfer, proposed June 2026). ",
  "(A) NZ: six Crown research institutes and Callaghan Innovation, 30 June 2023 to 30 June 2025, from annual reports (Table S3), and ",
  "Callaghan Innovation to 31 March 2026 (", SRC$psc, "). US: 12 federal science agencies (NIH, CDC, FDA, NSF, NASA, NOAA, NIST, USGS, ",
  "EPA, DOE, USDA Agricultural Research Service, USDA National Institute of Food and Agriculture), 30 June 2023 to 31 August 2026 (", SRC$opm, "). ",
  "(B) Organisations that mainly perform research: NZ, the six Crown research institutes; US, USDA Agricultural Research Service, USGS, NOAA, ",
  "NIST, NIH and CDC. NIWA publishes no staff total. Staff counts are full-time equivalents or headcounts, as each institute reports them; ",
  "AgResearch from 30 June 2022. ", SRC$pop, "."), width = 9, height = 6.6)

# =========================================================================================================
# Fig 4: university staff, NZ (A) and US (B)
# =========================================================================================================
theme_set(theme_cowplot(11) + background_grid(major = "y", colour.major = "grey92"))
uni <- P("ggplot_university_staff_panels.rds")
ucol <- setNames(unique(ggplot_build(uni$nz_staff)$data[[2]][, c("colour", "group")])$colour, NULL)
cat_lv <- levels(uni$nz_staff$data$category)
pal2 <- setNames(uni$nz_staff$scales$get_scales("colour")$palette(length(cat_lv)), cat_lv)
lab_nz <- setNames(c("Lecturers + senior lecturers", "Professors + associate professors", "Research-only staff", "Other teaching staff (incl. tutors)"), cat_lv)
lab_us <- setNames(c("Full-time assistant professors", "Full-time professors + associate professors", "Research staff", "Part-time instructional staff"), cat_lv)
relab <- function(p, labs) suppressMessages(p + scale_colour_manual(values = pal2, labels = labs, name = NULL, drop = FALSE))
# Fig 4: headcounts in both countries (no FTE conversion; full-time status is Fig 5), with a total line
# (NZ: all academic staff excl. research-only; US: all instructional staff) and each line's absolute change since 2016
TOT <- "Total"
nzh <- read_csv("data/processed/nz_staff_by_designation.csv", show_col_types = FALSE) |> filter(subsector == "Universities", measure == "headcount")
map_nz4 <- setNames(cat_lv[c(1, 1, 2, 2, 3, 4)], c("Lecturers", "Senior Lecturers", "Professors", "Readers/Associate Professors",
                                                  "Research-only staff", "Other teaching staff (includes tutors)"))
nz4 <- nzh |> filter(designation %in% names(map_nz4), broad %in% c("Academic staff", "Research staff")) |>
  mutate(category = map_nz4[designation]) |> summarise(v = sum(value), .by = c(category, year))
nz4 <- bind_rows(nz4, nzh |> filter(broad == "Academic staff", designation == "Total") |> transmute(category = TOT, year, v = value))
map_us4 <- setNames(c(cat_lv, TOT), c("FT assistant professors", "FT professors + associate professors", "Research staff",
                                       "PT instructional staff", "All instructional staff"))
us4 <- read_csv("outputs/supporting/tables/step1b_us_r1r2_staff.csv", show_col_types = FALSE) |> filter(row %in% names(map_us4)) |>
  pivot_longer(starts_with("y"), names_to = "year", values_to = "v") |>
  transmute(category = map_us4[row], year = as.integer(sub("y", "", year)), v)
rel4 <- function(d) d |> group_by(category) |> mutate(pct = 100 * (v / v[year == 2016] - 1), chg = v - v[year == 2016]) |> ungroup()
nz4 <- rel4(nz4); us4 <- rel4(us4)
y4 <- range(c(nz4$pct, us4$pct)); y4 <- c(floor(y4[1] / 5) * 5, ceiling(y4[2] / 5) * 5 + 5)
panel4 <- function(d, labs, unit, tot_lab, digits) {
  d <- d |> mutate(category = factor(category, c(cat_lv, TOT)))
  end <- d |> slice_max(year, by = category) |> arrange(pct) |>
    mutate(y = accumulate(pct, \(p, c) max(c, p + 4.2)),
           lab = sprintf("%s%s%s", if_else(chg > 0, "+", "-"), scales::comma(abs(round(chg, digits))), unit))
  ggplot(d, aes(year, pct, colour = category)) +
    geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
    geom_line(aes(linewidth = category == TOT)) + geom_point(size = 1.7) +
    geom_text(data = end, aes(year, y, label = lab), hjust = -0.12, size = 3.2, show.legend = FALSE) +
    scale_linewidth_manual(values = c(`FALSE` = 0.9, `TRUE` = 1.6), guide = "none") +
    scale_colour_manual(values = c(pal2, Total = "black"), labels = c(labs, Total = tot_lab), name = NULL) +
    scale_y_continuous(labels = \(x) sprintf("%+.0f%%", x), limits = y4) +
    scale_x_continuous(breaks = 2016:2025, limits = c(2016, 2027.6)) +
    labs(x = NULL, y = "% change since 2016") +
    theme(legend.position = "bottom", legend.direction = "vertical", axis.text.x = element_text(angle = 45, hjust = 1))
}
f2a <- titled(panel4(nz4, lab_nz, "", "All academic staff (excl. research-only)", 0), "New Zealand universities: staff headcount")
f2b <- titled(panel4(us4, lab_us, "", "All instructional staff", -1), "US R1 and R2 universities: staff headcount")
fig3 <- lettered(list(f2a, f2b), ncol = 2, rel_widths = equal_widths(list(f2a, f2b), 13))
finish(fig3, "fig4_university_staff", paste0(
  "Change in university staff since 2016, all fields. (A) NZ, all eight universities, full-time equivalent (FTE) staff. Other teaching ",
  "staff = other teaching or combined teaching/research staff (senior tutors, tutors, visiting academics, teaching ",
  "fellows). ", SRC$moe_staff, ", Table HNR.2. (B) US R1 and R2 research universities reporting in every year (N = 277), staff on 1 November; ",
  "research staff = full-time plus one-third of part-time research staff; 2024 provisional. ", SRC$ipeds, ", Human Resources component ",
  "(Employees by Assigned Position, EAP; Fall Staff, S). Thick lines: all academic staff excluding research-only staff (A) and all ",
  "instructional staff, full-time plus one-third of part-time (B). Numbers at the end of each line: change since 2016 in FTE (A) and in ",
  "the line's own unit (B: full-time headcount for professorial ranks, part-time headcount, FTE for research staff and all instructional ",
  "staff; rounded to the nearest 10)."), width = 13, height = 5.8)

# =========================================================================================================
# Fig S2: US university staff (Fig 4B) with and without institutions flagged for possible reclassification
# =========================================================================================================
ss <- read_csv("outputs/supporting/tables/step1b_us_sensitivity_series.csv", show_col_types = FALSE) |>
  mutate(category = factor(category, levels = levels(uni$us_staff$data$category)))
flg <- read_csv("outputs/supporting/tables/step1b_us_category_breaks.csv", show_col_types = FALSE)
ylim4 <- range(ss$pct)
s4 <- function(d, title) titled(relab(uni$us_staff %+% (d |> select(category, year, v, pct)), lab_us), title) +
  coord_cartesian(ylim = ylim4)
fs4a <- s4(ss |> filter(version == "All institutions"), "All 277 universities (as Fig 4B)")
fs4b <- s4(ss |> filter(version == "Flagged institutions excluded"), "Flagged universities excluded")
n4 <- ss |> filter(version == "Flagged institutions excluded", year == 2016) |> arrange(category) |> mutate(lab = setNames(lab_us, cat_lv)[as.character(category)])
ch4 <- ss |> filter(year == max(year)) |> select(category, version, pct) |> pivot_wider(names_from = version, values_from = pct) |> arrange(category) |>
  mutate(lab = setNames(lab_us, cat_lv)[as.character(category)])
figS4 <- lettered(list(fs4a, fs4b), ncol = 2, rel_widths = equal_widths(list(fs4a, fs4b), 13))
finish(figS4, "figS2_us_staff_reclassification_check", paste0(
  "Sensitivity of US university staff trends (Fig 4B) to possible reclassification of staff. For each university and staff category, the ",
  "series was flagged if the number of staff changed by more than 100 people and by more than 50% between consecutive years (or rose from ",
  "zero by more than 100). Such jumps are consistent with staff being moved between IPEDS categories or reporting units being merged, but ",
  "also with genuine large-scale hiring. A flagged university was removed from that category only and retained in the others. ",
  "(A) All 277 R1 and R2 universities reporting in every year, as Fig 4B. (B) Flagged universities excluded; universities retained: ",
  paste(sprintf("%s, %d of 277", str_to_lower(str_sub(n4$lab, 1, 1)) |> paste0(str_sub(n4$lab, 2)), n4$n_inst), collapse = "; "),
  " (", n_distinct(flg$UNITID), " universities flagged in at least one category). Change 2016 to ", max(ss$year), ", A versus B: ",
  paste(sprintf("%s %+.0f%% vs %+.0f%%", str_to_lower(str_sub(ch4$lab, 1, 1)) |> paste0(str_sub(ch4$lab, 2)),
                ch4$`All institutions`, ch4$`Flagged institutions excluded`), collapse = "; "),
  ". Headcounts. ", SRC$ipeds,
  ", Human Resources component (Employees by Assigned Position, EAP; Fall Staff, S)."), width = 13, height = 5.4)

# =========================================================================================================
# Fig 6: doctoral students, NZ (A) and US (B)
# =========================================================================================================
phd <- P("ggplot_phd_panels.rds")
f3a <- titled(phd$nz + labs(subtitle = NULL), "New Zealand doctoral students")
f3b <- titled(phd$us + labs(subtitle = NULL), "US doctoral students")
fig4 <- lettered(list(f3a, f3b), ncol = 2, rel_widths = equal_widths(list(f3a, f3b), 13))
finish(fig4, "fig6_phd_students", paste0(
  "Change in doctoral students since 2017, domestic and international; thick line, total. (A) NZ: doctoral students enrolled at ",
  "universities at any time in the year, all fields. ", SRC$moe_enrol, ", Table ENR.10. The NZ border was closed to most new international ",
  "students from 2020 until 31 July 2022. (B) US: doctoral students in science, engineering and health, fall headcount; domestic = US ",
  "citizens and permanent residents, international = temporary visa holders. ", SRC$gss, ", Table 1-7."), width = 13, height = 5.2)

# =========================================================================================================
# Fig 7: government research funding, NZ (A) and US (B)
# =========================================================================================================
theme_set(theme_cowplot(11) + background_grid(major = "y", colour.major = "grey92"))
fun <- P("ggplot_funding_panels.rds")
f4a <- titled(fun$nz, "New Zealand government science funding") + theme(legend.box = "vertical", legend.box.just = "left")
f4b <- titled(fun$us, "US federal research funding") + theme(legend.box = "vertical", legend.box.just = "left", legend.box.margin = margin(b = 24))   # B has one legend row fewer than A: keeps the titles level
fig5 <- lettered(list(f4a, f4b), ncol = 2, rel_widths = equal_widths(list(f4a, f4b), 14))
finish(fig5, "fig7_research_funding", paste0(
  "Change in government research funding, constant 2020 US dollars at purchasing power parity (PPP). (A) NZ Budget science ",
  "appropriations, Vote Business, Science and Innovation, by fiscal year (1 July to 30 June), grouped into classes of fund (Table S8); ",
  "thick line, total research funding, the sum of all classes except business R&D support (dashed), so larger classes move it more; ",
  "talent, international and promotion was 4% of the total in 2018/19. Filled circles, actual; squares, estimated actual; open circles, Budget. ", SRC$treasury, ". ",
  "(B) US federal obligations for research (basic and applied), by fiscal year (1 October to 30 September), by funding agency and by ",
  "performer; the two breakdowns are of the same total and overlap; thick line, all federal research (the total of all agencies, including those not shown). Mission agencies = DoD, DOE, NASA, USDA and Commerce. Open circles, ",
  "FY2025 preliminary. ", SRC$fedfunds, ", Tables 77 (by agency) and 85 (by performer). Each country's spending is converted to 2020 prices ",
  "with its own GDP price index, then to US dollars at 2020 PPP: ", SRC$msti, "."), width = 14, height = 6.6)

# =========================================================================================================
# Fig 8: since January 2025
# =========================================================================================================
f9 <- P("ggplot_since2025.rds")
fig6 <- f9 + labs(title = "Change since January 2025, New Zealand and United States", subtitle = NULL, caption = NULL) + panel_theme
finish(fig6, "fig8_since_2025", paste0(
  "Percentage change since January 2025 (or since the last comparable funding round) in jobs, funding, grants and the doctoral pipeline. ",
  "Markers show how firm each number is. Official: the agency's or funder's final figure. Preliminary: its figure, subject to revision. ",
  "Announced: a plan not yet carried out, such as a budget, an expected number of grants or a planned cut. Estimate: data obtained from a ",
  "university association, a grant tracker, or a news report, or calculated from their figures. The 2026 Marsden round is the last under the Marsden Fund ",
  "Council, and the Health Research Council is to be disestablished by 2028, with both funds moving to Research Funding New Zealand; NZ ",
  "grant figures may not indicate future rounds. Annual funding is in real terms (adjusted for inflation), whereas money for new ",
  "grants is not. Details for each point are provided in Table S9."),
  width = 11, height = 7)

# =========================================================================================================
# Fig 9: staff of government science organisations, all staff; NZ (A) and US (B), same x scale
# =========================================================================================================
nzw <- P("ggplot_nz_workforce.rds"); usw <- P("ggplot_us_workforce.rds")
lv_nz <- levels(nzw$fd$group)
strip_nz <- c("Government\ndepartments\n(FTE, Jun 2023\nto Mar 2026)", "Crown research\ninstitutes\n(Jun 2023 to\nJun 2025)",
              "Stats NZ R&D\nsurvey, govt\nsector (FTE,\n2022 to 2024)")
nz_fd <- nzw$fd |> mutate(group = factor(strip_nz[match(as.character(group), lv_nz)], levels = strip_nz))
XL <- c(-62, 22)
lolli <- function(d, colour_by, cols) ggplot(d, aes(.data$x, .data$unit, colour = .data[[colour_by]])) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = .data$x, yend = .data$unit, linewidth = .data$is_total)) + geom_point(aes(size = .data$is_total)) +
  geom_text(data = \(z) filter(z, is_total), aes(label = sprintf("%+.1f%%", .data$x), hjust = if_else(.data$x < 0, 1.3, -0.3)),
            size = 2.9, show.legend = FALSE) +
  scale_linewidth_manual(values = c(`FALSE` = 0.6, `TRUE` = 1.6), guide = "none") +
  scale_size_manual(values = c(`FALSE` = 2.6, `TRUE` = 3.6), guide = "none") +
  scale_colour_manual(values = cols, guide = "none") +
  scale_x_continuous(labels = \(x) sprintf("%+.0f%%", x), breaks = seq(-60, 20, 20), limits = XL, expand = c(0, 0)) +
  theme_cowplot(10) + background_grid(major = "x", colour.major = "grey92") +
  theme(strip.text.y = element_text(angle = 0, hjust = 0, size = 9), strip.background = element_blank(),
        strip.clip = "off", plot.title.position = "plot", plot.caption = element_blank(), plot.margin = margin(6, 18, 5, 8))
nz6 <- nz_fd |> filter(group != strip_nz[3]) |> mutate(x = pct, group = droplevels(group))
f6a <- lolli(nz6, "group", setNames(rep("#2a78d6", 2), levels(nz6$group))) + facet_grid(group ~ ., scales = "free_y", space = "free_y") +
  labs(title = paste0(indent, "New Zealand"), x = "% change in staff", y = NULL)
us6 <- usw$fd |> filter(measure == "All staff") |> mutate(x = pct_change, unit = droplevels(unit))
f6b <- lolli(us6, "measure", c(`All staff` = "#2a78d6")) +
  labs(title = paste0(indent, "United States"), x = "% change in headcount", y = NULL)
fig7 <- lettered(list(f6a, f6b), ncol = 2, align = "h", axis = "tb", rel_widths = equal_widths(list(f6a, f6b), 12))
finish(fig7, "fig9_government_science_workforce", paste0(
  "Change in staff at government science organisations; thick lines, totals. (A) NZ government departments, full-time equivalent ",
  "staff, 30 June 2023 to 31 March 2026, and Crown research institutes, 30 June 2023 to 30 June 2025 (", SRC$psc, "; institute annual ",
  "reports, Table S3). * Staff measure differs from the other institutes (headcount including contractors, research associates or ",
  "subsidiaries). AgResearch from 30 June 2022. NIWA publishes no staff total. (B) US federal civilian staff and the 12 federal science ",
  "agencies, headcount, 31 December 2024 to 31 August 2026 (", SRC$opm, ")."), width = 12, height = 5.8)

# =========================================================================================================
# Fig S4: fuller workforce figures, NZ (A, adds the R&D survey) and US (B, adds STEM occupations, doctorates)
# =========================================================================================================
nzfull <- nzw$fig %+% nz_fd
nzfull <- nzfull + scale_colour_manual(values = setNames(c("#2a78d6", "#2a78d6", "#8c8c8c"), strip_nz), guide = "none")
fs2a <- titled(suppressMessages(nzfull) + labs(subtitle = NULL, x = "% change in staff"), "New Zealand") +
  theme(strip.text.y = element_text(size = 9), strip.clip = "off", plot.margin = margin(6, 30, 5, 8))
fs2b <- titled(usw$fig + labs(subtitle = NULL), "United States")
figS3 <- lettered(list(fs2a, fs2b), ncol = 1, align = "v", axis = "l", rel_heights = c(1.15, 1))
finish(figS3, "figS4_government_science_workforce_full", paste0(
  "Change in staff at government science organisations; thick lines, totals. (A) NZ: as Fig 9A, with government-sector R&D personnel ",
  "and researchers (FTE) from the Stats NZ R&D survey, survey years 2022 to 2024 (grey): ", SRC$rdsurvey, ". (B) US: all staff, staff in STEM ",
  "occupations (OPM science, engineering, technology and mathematics occupation groups) and staff whose highest degree is a doctorate, ",
  "31 December 2024 to 31 August 2026; the top row of the STEM panel is all STEM-occupation staff across the federal government. ", SRC$opm,
  ". NZ publishes no agency-level counts of STEM occupations or doctorate holders."), width = 12, height = 10)

# =========================================================================================================
# Fig S3: full-time employment by job category, NZ (A) and US (B); same x scale, same bar thickness
# =========================================================================================================
fr <- P("ggplot_fractional.rds")
m7 <- theme(plot.margin = margin(6, 14, 5, 40))
f7a <- titled(fr$nz, "New Zealand") + m7; f7b <- titled(fr$us, "United States") + m7
fig8 <- lettered(list(f7a, f7b), ncol = 1, align = "v", axis = "lr",
                 rel_heights = fr$n_rows + 0.9 * fr$n_groups + 3.2)
finish(fig8, "figS3_full_time_employment", paste0(
  "Staff employed full-time, by job category. (A) NZ universities, 2025 (headcount): full-time staff are those employed full-time for the ",
  "whole year; staff who worked part-time, and staff employed full-time for only part of the year (for example, those who started or left ",
  "during the year), are not counted as full-time, so the shares are lower limits on full-time employment. Mean FTE of staff not employed ",
  "full-time, 2025: professors 0.50, senior lecturers 0.48, research staff 0.39. ", SRC$moe_staff, ", Tables HNR.2, HNR.3 and HNR.4. ",
  "Government research organisations: the part-time share each reports in its latest annual report giving one; GNS Science, ",
  "30 June 2025 (annual report 2025, p. 22); ESR, 30 June 2023 (annual report 2022/23, p. 36: 17% of staff); Plant & Food Research, ",
  "30 June 2023 (annual report 2023, p. 69: 17% of salaried staff); the other Crown research institutes do not report it. ",
  "(B) US: 277 R1 and R2 universities, 1 November 2024, full-time as defined by each institution; NTT, not on tenure track, by contract length (", SRC$ipeds,
  ", Human Resources component, Employees by Assigned Position, EAP); federal research agencies (USDA Agricultural Research Service, USGS, ",
  "NOAA, NIST, NIH, CDC), full-time work schedules, 31 December 2024 (", SRC$opm, ")."), width = 9.5, height = 9)

# =========================================================================================================
# Fig 5: full-time share, four comparable staff groups, NZ vs US
# =========================================================================================================
t2 <- read_csv("outputs/supporting/tables/step11_fig5_full_time_comparison.csv", show_col_types = FALSE)
grp_lab <- c("Academic staff, lecturer to professor" = "Academic staff,\nlecturer to professor\n(US: tenured and tenure-track)",
             "Other teaching staff" = "Other teaching staff\n(US: not on tenure track)",
             "Research-only staff" = "Research-only staff",
             "Government research organisations" = "Government research\norganisations")
ft <- bind_rows(t2 |> transmute(staff_group, country = "New Zealand", pct = pct_full_time_nz, n = n_nz),
                t2 |> transmute(staff_group, country = "United States", pct = pct_full_time_us, n = n_us)) |>
  mutate(group = factor(grp_lab[staff_group], rev(grp_lab)), country = factor(country, c("United States", "New Zealand")))
pT2 <- ggplot(ft, aes(pct, group, fill = country)) +
  geom_col(position = position_dodge(width = 0.78), width = 0.72) +
  geom_text(aes(label = sprintf("%.0f%%  (n = %s)", pct, scales::comma(n)), group = country), position = position_dodge(width = 0.78),
            hjust = -0.06, size = 3.3) +
  scale_fill_manual(values = c("New Zealand" = "#2a78d6", "United States" = "#6b6b66"), breaks = c("New Zealand", "United States"), name = NULL) +
  scale_x_continuous(limits = c(0, 128), breaks = seq(0, 100, 20), labels = \(x) paste0(x, "%"), expand = c(0, 0)) +
  labs(x = "Staff employed full-time", y = NULL) +
  theme(legend.position = "top", legend.justification = "left", panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = "grey92"), axis.ticks.y = element_blank(), plot.margin = margin(6, 14, 5, 8))
finish(pT2, "fig5_full_time_comparison", paste0(
  "Percentage of staff employed full-time in comparable staff groups in New Zealand (blue) and the United States (grey); n, headcount. ",
  "New Zealand: universities, 2025, full-time for the whole year (staff who started or left during the year are not counted as full-time, ",
  "so these are lower limits); government research organisations: GNS Science (30 June 2025), ESR and Plant & Food Research (30 June 2023), ",
  "the three Crown research institutes that report a full-time or part-time figure (ESR and Plant & Food Research give a rounded percentage, ",
  "from which full-time counts are estimated; Table S7). United States: R1 and R2 research universities (N = 277), full-time on 1 November ",
  "2024; USDA Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC, 31 December 2024. Categories differ between countries; ",
  "category-level counts and sources are in Tables S5-S7."), width = 8, height = 4.6)

# =========================================================================================================
# Fig 1: R&D spending as a share of GDP (A, over time; B, by source of funds), NZ, US, OECD, small economies
# =========================================================================================================
ri <- P("ggplot_rd_intensity.rds")
f8a <- titled(ri$total, "R&D spending, all sources")
f8b <- titled(ri$split, paste0("Who pays for R&D, ", ri$split_year))
fig1 <- lettered(list(f8a, f8b), ncol = 2, align = "h", axis = "tb", rel_widths = c(1, 1.05))
finish(fig1, "fig1_rd_share_of_gdp", paste0(
  "(A) Total R&D spending as a percentage of gross domestic product (GDP), 2010 to the latest available year. New Zealand and the ",
  "United States are shown with thick lines. The other countries are small advanced economies with populations similar to New ",
  "Zealand's (Denmark, Finland, Ireland), plus Australia. The dashed line is the median of the OECD member countries, shown ",
  "for years in which at least ", ri$min_n, " members reported. Data for all ", ri$n_members, " OECD members are in Table S1. (B) R&D ",
  "spending in ", ri$split_year, ", by source of funds. Labels give total R&D and the part paid for by government, both as a ",
  "percentage of GDP. Sources of funds are not available for Australia. Data: OECD, Main Science and Technology Indicators ",
  "(data-explorer.oecd.org); measures G, G_FB, G_FG, G_FA and G_FON, percentage of GDP."), width = 13, height = 6)

# Fig S1: government-funded R&D as a share of GDP, same countries as Fig 1A (Australia reports no split by funder)
figS1 <- titled(ri$gov, "Government-funded R&D")
finish(figS1, "figS1_government_funded_rd", "Government-funded R&D as a percentage of GDP.", width = 6.8, height = 6)

captions[["TableS5_us_instructional_staff_full_time"]] <- paste0(
  "Table S5. Instructional staff at US R1 and R2 research universities (N = 277), by tenure status and contract length, 1 November 2024 ",
  "(headcount). Full-time as defined by each institution. % full-time: full-time staff as a percentage of the row total; % of all: ",
  "the row total as a percentage of all instructional staff. ", SRC$ipeds, ", Human Resources component, Employees by Assigned Position (EAP).")
captions[["TableS6_nz_university_staff_full_time"]] <- paste0(
  "Table S6. Staff at New Zealand universities, by designation, 2025 (headcount). Full-time staff are those employed full-time for the ",
  "whole year; staff employed part-time or for part of the year are not counted as full-time, so the full-time percentage is a lower limit. ",
  "% of all: the row total as a percentage of all university staff. Mean FTE: full-time equivalents per person among staff ",
  "not counted as full-time ((FTE - full-time headcount) / (total - full-time headcount)). Counts are rounded by the Ministry to the ",
  "nearest 5. ", SRC$moe_staff, ", Tables HNR.2 and HNR.4.")
captions[["TableS7_full_time_nz_vs_us"]] <- paste0(
  "Table S7. Percentage of staff employed full-time in the closest equivalent categories in New Zealand and the United States, weighted by ",
  "headcount (total full-time staff divided by total staff). n, headcount. New Zealand: universities 2025 (Table S6; full-time for the whole ",
  "year) and government research organisations (GNS Science, 30 June 2025, annual report 2025, p. 22; ESR, 30 June 2023, annual report ",
  "2022/23, p. 36; Plant & Food Research, 30 June 2023, annual report 2023, p. 69; ESR and Plant & Food Research report only a rounded ",
  "part-time percentage (17%), so their full-time counts are estimated from it, and Plant & Food Research's percentage, which refers to ",
  "salaried staff, is applied to its total headcount of 975). United States: R1 and R2 universities, 1 November 2024 (Table S5; ",
  "full-time on that date) and the USDA Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC, 31 December 2024 (", SRC$opm, "). ",
  "New Zealand lecturers include fixed-term as well as continuing appointments; US tenure-track faculty exclude assistant professors not on ",
  "the tenure track. New Zealand other teaching staff include teaching fellows, senior tutors, tutors and visiting academics.")
# Table S4: NZ university staff, headcount and FTE, 2016 and 2025 (the headcount groups of Fig 4A)
grp9 <- c("Lecturers + senior lecturers", "Professors + associate professors", "Other teaching staff (incl. tutors)", "Research-only staff",
          "All academic staff (excl. research-only)")
map9 <- c("Lecturers" = grp9[1], "Senior Lecturers" = grp9[1], "Professors" = grp9[2], "Readers/Associate Professors" = grp9[2],
          "Other teaching staff (includes tutors)" = grp9[3], "Research-only staff" = grp9[4])
nz9 <- read_csv("data/processed/nz_staff_by_designation.csv", show_col_types = FALSE) |>
  filter(subsector == "Universities", year %in% c(2016, 2025), broad %in% c("Academic staff", "Research staff"), measure %in% c("headcount", "FTE"))
s9 <- bind_rows(nz9 |> filter(designation %in% names(map9)) |> mutate(group = map9[designation]),
                nz9 |> filter(broad == "Academic staff", designation == "Total") |> mutate(group = grp9[5])) |>
  summarise(v = sum(value), .by = c(group, measure, year)) |>
  pivot_wider(names_from = c(measure, year), values_from = v) |>
  mutate(group = factor(group, grp9), headcount_change = headcount_2025 - headcount_2016,
         headcount_pct_change = round(100 * headcount_change / headcount_2016, 1),
         fte_change = FTE_2025 - FTE_2016, fte_pct_change = round(100 * fte_change / FTE_2016, 1)) |>
  arrange(group) |>
  select(group, headcount_2016, headcount_2025, headcount_change, headcount_pct_change, fte_2016 = FTE_2016, fte_2025 = FTE_2025, fte_change, fte_pct_change)
write_csv(s9, file.path(TOUT, "TableS4_nz_university_staff_headcount_fte.csv"))
captions[["TableS4_nz_university_staff_headcount_fte"]] <- paste0(
  "Table S4. Staff at New Zealand universities, headcount and full-time equivalents (FTE), 2016 and 2025, all fields (not science staff only); ",
  "the groups of Fig 4A. change, 2025 minus 2016; pct_change, change as a percentage of 2016. Other teaching staff include assistant ",
  "lecturers, senior tutors, tutors, visiting academics and teaching fellows. Counts are rounded by the Ministry to the nearest 5. ",
  SRC$moe_staff, ", Table HNR.2.")
captions[["TableS9_since2025_indicators"]] <- paste0(
  "Table S9. Indicators of change since January 2025 (Fig 8), with one row per country and indicator. pct_change, percentage change ",
  "over the period in measure; measure, what was compared, the period and the numbers used; status: official, the agency's or funder's ",
  "final figure; preliminary, its figure, subject to revision; announced, a plan not yet carried out; estimate, compiled by a third party ",
  "or calculated from such figures. Rows marked (not plotted) are listed for completeness and do not appear in Fig 8. source and source_url, the page ",
  "the number is taken from; rows without a URL are computed from the datasets listed for Figs 3, 4, 6 and 7.")
captions[["TableS3_nz_research_institute_staff"]] <- paste0(
  "Table S3. Staff at New Zealand Crown research institutes and Callaghan Innovation before and after the 2023-2025 cuts (Figs 3 and 9). ",
  "staff_measure, the count each institute reports (full-time equivalents, permanent FTE, or headcount including contractors, research ",
  "associates or subsidiaries), so levels are not comparable between institutes; the percentage change within each institute is. ",
  "before and after, staff at the dates given; successor_2025, the organisation the institute became part of in 2025. Sources: annual ",
  "reports (source_before, source_after; page numbers in pages). NIWA publishes no staff total.")
captions[["TableS8_nz_fund_classes"]] <- paste0(
  "Table S8. Classification of New Zealand Budget science appropriations (Vote Business, Science and Innovation) into classes of fund ",
  "(Fig 7A). One row per appropriation or category; class, the class used in Fig 7A; oecd_type_proxy, the OECD research type (basic, ",
  "applied, experimental development) the class most resembles; main_recipients and rationale, who receives the money and why it is ",
  "classed as it is. Business R&D support is outside the Fig 7A total.")
captions[["TableS1_oecd_rd_intensity"]] <- paste0(
  "Table S1. R&D spending as a percentage of GDP, all ", ri$n_members, " OECD member countries, latest year available for each country ",
  "(years differ). country_code, ISO 3166 three-letter country code; gerd_pct_gdp, gross domestic expenditure on R&D (all sources); gov_financed_pct_gdp, the part financed by ",
  "government; gov_share_of_gerd_pct, government-financed share of GERD in the same year; ranks among members (1 = highest). The OECD ",
  "total is the OECD's aggregate (combined R&D spending divided by combined GDP); the median is the unweighted median of the members' ",
  "latest values. OECD, Main Science and Technology Indicators (data-explorer.oecd.org): measures G and G_FG, percentage of GDP.")

# ---- captions file ------------------------------------------------------------------------------------
# =========================================================================================================
# Figure legends (what is plotted only) and data sources (for the Methods section)
#   captions.md     legends for figures; supplementary-table captions keep their sources
#   data_sources.md one entry per figure and table: agency, dataset, table, landing page
# =========================================================================================================
popsrc <- paste0("Population: NZ ", sprintf("%.2f", pop[["NZ"]] / 1e6), " million at 30 June 2025 (Stats NZ, National population estimates); ",
                 "US ", sprintf("%.1f", pop[["US"]] / 1e6), " million at 1 July 2025 (US Census Bureau, Vintage 2025 national population totals, ",
                 "census.gov/data/datasets/time-series/demo/popest/2020s-national-total.html).")
captions[["fig1_rd_share_of_gdp"]] <- paste0(
  "GDP, gross domestic product. (A) The comparison countries are small advanced economies with populations similar to New Zealand's, ",
  "plus Australia. OECD median: median of the member countries' values, shown for years in which at least ", ri$min_n, " members reported; ",
  "all ", ri$n_members, " members are in Table S1. (B) Sources of funds are not available for Australia.")
captions[["fig2_job_losses"]] <- paste0(
  "Science sector job losses in the US and NZ from mid-2023 to 2026. Bars, strict definition: confirmed losses in clearly identified ",
  "science roles. Whiskers, broad definition: adds proposed cuts, university layoffs not broken down by role, research contractors, and ",
  "STEM occupations outside the 12 US federal science agencies. University losses: NZ, all roles in university science faculties (Save ",
  "Science definition); US, layoffs in university research units and centres, mostly grant-funded research staff. (B) Strict ",
  "definition, by period of loss.")
captions[["fig3_government_science_jobs"]] <- paste0(
  "Definite, change in official staff counts; announced or proposed, cuts announced since the last NZ count (Bioeconomy Science ",
  "Institute voluntary redundancies, confirmed February 2026; Callaghan Innovation staff without a confirmed transfer, proposed June 2026). ",
  "(A) NZ, six Crown research institutes and Callaghan Innovation, 30 June 2023 to 30 June 2025 (Callaghan Innovation to 31 March 2026); ",
  "US, 12 federal science agencies (NIH, CDC, FDA, NSF, NASA, NOAA, NIST, USGS, EPA, DOE, USDA Agricultural Research Service, USDA National ",
  "Institute of Food and Agriculture), 30 June 2023 to 31 August 2026. (B) NZ, the six Crown research institutes; US, USDA Agricultural ",
  "Research Service, USGS, NOAA, NIST, NIH and CDC. Staff counts are full-time equivalents or headcounts, as each institute reports them ",
  "(Table S3); AgResearch from 30 June 2022; NIWA publishes no staff total.")
captions[["fig4_university_staff"]] <- paste0(
  "All fields of study. (A) Other teaching staff = senior tutors, tutors, visiting academics and teaching fellows. ",
  "(B) R1 and R2 research universities reporting in every year (N = 277), 1 November; 2024 provisional. Numbers at the end of each line: ",
  "change in number of staff since 2016 (US rounded to the nearest 10). Full-time equivalents for NZ: Table S4.")
captions[["fig5_full_time_comparison"]] <- paste0(
  "n, headcount. NZ universities, 2025: staff count as full-time only if employed full-time for the whole year, so these are lower ",
  "limits. NZ government research organisations: GNS Science (June 2025), ESR and Plant & Food Research (June 2023), the three Crown ",
  "research institutes that report a full-time or part-time figure. US: R1 and R2 research universities (N = 277), 1 November 2024; federal ",
  "research agencies (USDA Agricultural Research Service, USGS, NOAA, NIST, NIH, CDC), 31 December 2024. Categories differ between ",
  "countries; category-level counts are in Tables S5-S7.")
captions[["fig6_phd_students"]] <- paste0(
  "(A) Doctoral students enrolled at NZ universities at any time in the year, all fields; the NZ border was closed to most new ",
  "international students from 2020 until 31 July 2022. (B) Doctoral students in science, engineering and health, fall headcount; ",
  "domestic = US citizens and permanent residents, international = temporary visa holders.")
captions[["fig7_research_funding"]] <- paste0(
  "Constant 2020 US dollars at purchasing power parity (PPP). (A) NZ Budget science appropriations (Vote Business, Science and ",
  "Innovation), grouped into classes of fund (Table S8); the total is the sum of all classes except business R&D support, so larger classes ",
  "move it more; talent, international and promotion was 4% of the total in 2018/19. (B) US federal obligations for research (basic and ",
  "applied); the agency and performer breakdowns are of the same total and overlap; the total includes agencies not shown. Mission ",
  "agencies = DoD, DOE, NASA, USDA and Commerce.")
captions[["fig9_government_science_workforce"]] <- paste0(
  "(A) Crown research institute staff counts are in Table S3. * Staff measure differs from the other institutes (headcount including ",
  "contractors, research associates or subsidiaries). AgResearch from 30 June 2022; NIWA publishes no staff total. (B) 31 December 2024 ",
  "to 31 August 2026.")
captions[["figS4_government_science_workforce_full"]] <- paste0(
  "(A) As Fig 9A, with government-sector R&D personnel and researchers (FTE) from the R&D survey, survey years 2022 to 2024 (grey). ",
  "(B) 31 December 2024 to 31 August 2026; STEM occupations = science, engineering, technology and mathematics occupation groups; the top ",
  "row of the STEM panel is all STEM-occupation staff across the federal government. NZ publishes no agency-level counts of STEM ",
  "occupations or doctorate holders.")
captions[["figS2_us_staff_reclassification_check"]] <- sub(paste0(" ", SRC$ipeds, ", Human Resources component (Employees by Assigned Position, EAP; Fall Staff, S)."),
                                                           "", captions[["figS2_us_staff_reclassification_check"]], fixed = TRUE)
captions[["figS2_us_staff_reclassification_check"]] <- sub("(A) All 277 R1 and R2 universities reporting in every year, as Fig 4B. (B) Flagged universities excluded; universities retained: ",
                                                           "(B) Universities retained: ", captions[["figS2_us_staff_reclassification_check"]], fixed = TRUE)
captions[["figS3_full_time_employment"]] <- paste0(
  "(A) NZ universities, 2025 (headcount): staff count as full-time only if employed full-time for the whole year, so the shares are ",
  "lower limits. Mean FTE of staff not employed full-time, 2025: professors 0.50, senior lecturers 0.48, research staff 0.39. Government ",
  "research organisations: the part-time share each reports in its latest annual report giving one (GNS Science, June 2025; ESR and Plant ",
  "& Food Research, June 2023; Plant & Food Research's share is of salaried staff); the other Crown research institutes do not report it. ",
  "(B) US: R1 and R2 universities (N = 277), 1 November 2024, full-time as defined by each institution; NTT, not on tenure track; federal ",
  "research agencies (USDA Agricultural Research Service, USGS, NOAA, NIST, NIH, CDC), full-time work schedules, 31 December 2024.")
stopifnot(!grepl("ipeds/datacenter", captions[["figS2_us_staff_reclassification_check"]], fixed = TRUE))

msti <- paste0("OECD, Main Science and Technology Indicators, March 2026 edition (Excel workbook; also in the OECD Data Explorer, ",
               "data-explorer.oecd.org, dataflow DSD_MSTI@DF_MSTI)")
sources <- list(
  fig1_rd_share_of_gdp = paste0("Investment in research and development (Fig. 1, Fig. S1 and Table S1): Data were obtained from the OECD Main ",
    "Science and Technology Indicators (MSTI) database (https://data-explorer.oecd.org), retrieved on 2 November 2026. The metrics used were ",
    "gross domestic expenditure on R&D (GERD) as a percentage of GDP (measure G), and GERD financed by business (G_FB), government (G_FG), ",
    "the rest of the world (G_FA) or the higher education and private non-profit sectors (G_FON), also as percentages of GDP. The exact query ",
    "used is provided in the code repository (config.json, rd_intensity.source_url)."),
  fig2_job_losses = paste0("Recent job losses (Fig. 2): NZ data are from the Save Science Coalition's job-loss report (July 2024) and its ",
    "update (February 2025) (https://scientists.org.nz/Save-Science-Coalition). Cuts announced after February 2025 were added from news ",
    "reports and union statements. US federal job losses are from the Office of Personnel Management (OPM) Federal Workforce Data, employment ",
    "files for 31 December 2024, 31 December 2025 and 31 August 2026 (https://data.opm.gov). US university job losses are from news reports and ",
    "institution statements. Each announcement and its source are provided in Table S2. Population sizes were obtained from Stats NZ ",
    "(estimate at 30 June 2025; https://stats.govt.nz/topics/population-estimates-and-projections) and the US Census Bureau (estimate at 1 July ",
    "2025, Vintage 2025; https://www.census.gov/data/datasets/time-series/demo/popest/2020s-national-total.html)."),
  fig3_government_science_jobs = paste0("Job losses in government science organisations (Fig. 3): NZ staff counts were obtained from the ",
    "research institutes' annual reports. Callaghan Innovation's count is from the Public Service Commission's workforce data ",
    "(https://www.publicservice.govt.nz/data/workforce-data/public-sector-composition/workforce-size). US staff counts are from OPM's Federal ",
    "Workforce Data, employment files for 30 June 2023 and 31 August 2026 (https://data.opm.gov). Staff counts for each institute, with links ",
    "to the annual reports, are provided in Table S3. Population sizes are as for Fig. 2."),
  fig4_university_staff = paste0("Academic workforce (Fig. 4, Fig. S2 and Table S4): NZ data were obtained from the Ministry of Education's ",
    "tertiary education workforce statistics (https://www.educationcounts.govt.nz/statistics/tertiary-staffing), Table HNR.2 (headcount by ",
    "designation). US data were obtained from the National Center for Education Statistics (NCES) Integrated Postsecondary Education Data ",
    "System (IPEDS), complete data files (https://nces.ed.gov/ipeds/datacenter), Human Resources component (Employees by Assigned Position, ",
    "EAP; Fall Staff, S), 2016-2024 (headcount)."),
  fig5_full_time_comparison = paste0("Full-time employment (Fig. 5, Fig. S3 and Tables S5-S7): NZ university data were obtained from the ",
    "Ministry of Education's tertiary education workforce statistics (see above), Tables HNR.2, HNR.3 and HNR.4. NZ data for government ",
    "research organisations were obtained from the GNS Science annual report 2025 (p. 22), the ESR annual report 2022/23 (p. 36) and the Plant & ",
    "Food Research annual report 2023 (p. 69, with headcount from p. 3). US university data were obtained from NCES IPEDS, Employees by ",
    "Assigned Position (EAP), 2024. US federal agency data are from OPM's Federal Workforce Data, employment file for 31 December 2024 (work ",
    "schedule; https://data.opm.gov)."),
  fig6_phd_students = paste0("PhD students (Fig. 6): NZ PhD enrolments were obtained from the Ministry of Education's provider-based ",
    "enrolments (https://www.educationcounts.govt.nz/statistics/tertiary-participation), Table ENR.10. US doctoral enrolments were obtained ",
    "from the National Center for Science and Engineering Statistics (NCSES) Survey of Graduate Students and Postdoctorates in Science and ",
    "Engineering, Fall 2025, Table 1-7 (https://ncses.nsf.gov/surveys/graduate-students-postdoctorates-s-e/2025)."),
  fig7_research_funding = paste0("Research funding (Fig. 7 and Table S8): NZ government science appropriations were obtained from the ",
    "Treasury's Budget 2023 and Budget 2026 expenditure data workbooks (Data from the Estimates of Appropriations; ",
    "https://www.treasury.govt.nz/publications/data/budget-2023-data-estimates-appropriations-2023-24 and ",
    "https://www.treasury.govt.nz/publications/data/budget-2026-data-estimates-appropriations-2026-27). US data were obtained from the NCSES ",
    "survey of Federal Funds for Research and Development, Fiscal Years 2024-25, Tables 77 (by agency) and 85 (by performer) ",
    "(https://ncses.nsf.gov/surveys/federal-funds-research-development/2024-2025). Each country's spending was converted to constant 2020 US ",
    "dollars at purchasing power parity (PPP), using the OECD's GDP price indices and purchasing power parities (https://data-explorer.oecd.org)."),
  fig8_since_2025 = paste0("Recent changes (Fig. 8 and Table S9): Diverse sources were compiled to analyse recent changes. Each data point ",
    "and its source are listed in Table S9. Each is assigned to a confidence category: \"official\": the final figure from the agency or ",
    "funder, \"preliminary\": the agency's or funder's own figure, which may still be revised, \"announced\": a plan announced by the agency ",
    "or funder that has not yet taken effect, \"estimated\": data obtained from a university association, a ",
    "grant tracker, or a news report, or calculated from their figures."),
  fig9_government_science_workforce = paste0("Government workforce (Fig. 9 and Fig. S4): NZ data are from the Public Service Commission's ",
    "workforce data (see above) and the research institutes' annual reports (Table S3). Fig. S4 adds government-sector R&D personnel from the ",
    "Stats NZ Research and Development Survey 2024, Table 12 (https://www.stats.govt.nz/information-releases/research-and-development-survey-2024). ",
    "US data are from OPM's Federal Workforce Data, employment files for 31 December 2024 and 31 August 2026 (https://data.opm.gov)."),
  figS1_government_funded_rd = "See Fig. 1.",
  figS2_us_staff_reclassification_check = "See Fig. 4.",
  figS3_full_time_employment = "See Fig. 5.",
  figS4_government_science_workforce_full = "See Fig. 9.")
# ---- legends in house style: full sentences with verbs, few commas; these replace the drafts above ----------------
captions[["fig1_rd_share_of_gdp"]] <- paste0(
  "Figure 1. Government share of R&D as a percentage of gross domestic product (GDP). (A) Total R&D spending as a percentage of ",
  "GDP from 2010 to the latest available year. New Zealand and the United States are shown with thick lines. The other countries ",
  "are small advanced economies with populations of similar size to New Zealand (Denmark, Finland, and Ireland), plus Australia. ",
  "The dashed line is the median percentage for OECD member countries. It is shown for years in which at least ", ri$min_n, " ",
  "members reported. Data for all ", ri$n_members, " OECD countries are provided in Table S1. A median is used in lieu of the ",
  "OECD's total or a mean, because the latter metrics are heavily influenced by a few countries with large GDPs, such as the US. ",
  "(B) R&D spending for these countries in ", ri$split_year, ", broken down by source of funds. Labels to the right of the ",
  "bars give the total (top) and the government-funded share (bottom) as percentages of GDP. The breakdown by source of funds ",
  "was not available for Australia.")
captions[["fig2_job_losses"]] <- paste0(
  "Figure 2. Science sector job losses in the US and NZ from mid-2023 to 2026. (A) The coloured bars indicate the number of ",
  "confirmed losses (per million) under a strict definition of science jobs, while whiskers show losses under a broader ",
  "definition. The broader definition includes proposed cuts, university layoffs not broken down by role, research contractors, ",
  "and STEM occupations outside the 12 US federal science agencies. University losses for NZ are all roles in university science ",
  "faculties (the Save Science Coalition's definition). University losses for the US are layoffs in university research units ",
  "and centres, mostly of grant-funded research staff. (B) Losses under the strict definition of a science job, coloured ",
  "according to the time period in which they occurred.")
captions[["fig3_government_science_jobs"]] <- paste0(
  "Figure 3. Changes in government science jobs. Job losses are shown per million people (left) or as a percentage of the ",
  "starting workforce (right). Lighter colours indicate cuts that have been announced but are not yet reflected in staff counts. ",
  "The US has no announced cuts of this type, so its bars are fully dark. (A) The six Crown research institutes (CRIs) plus ",
  "Callaghan Innovation are compared with the 12 US federal science agencies. (B) The six CRIs are compared with the six federal ",
  "agencies that carry out intramural research (USDA Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC).")
captions[["fig4_university_staff"]] <- paste0(
  "Figure 4. Change in university staff headcount since 2016, all fields of study. (A) All eight NZ universities. Other teaching staff ",
  "include senior tutors, tutors, visiting academics and teaching fellows. The thick line shows all academic staff and ",
  "excludes research-only staff. (B) US R1 and R2 research universities that reported in every year (N = 277). Staff were counted on 1 ",
  "November, and data for 2024 are provisional. The black line shows all instructional staff. Numbers at the end of each line give the ",
  "change in headcount since 2016. US values are rounded to the nearest 10. NZ full-time equivalents are given in Table S4.")
captions[["fig5_full_time_comparison"]] <- paste0(
  "Figure 5. Percentage of staff employed full-time. The n values are headcounts. Data for NZ universities are from 2025. In the ",
  "NZ data, staff are counted as full-time only if they are employed full-time for the whole year, whereas in the US data, staff ",
  "are counted as full-time if they are in a full-time position on 1 November. The NZ government research organisations are GNS ",
  "Science (June 2025), ESR and Plant & Food Research (June 2023), the only three Crown research institutes that reported ",
  "full-time versus part-time employment. US data are from R1 and R2 research universities (N = 277) on 1 November 2024 and from ",
  "six federal research agencies (USDA Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC) on 31 December 2024. ",
  "Categories differ between the two countries. Tables S5-S7 break down the data within each category.")
captions[["fig6_phd_students"]] <- paste0(
  "Figure 6. Change in doctoral students since 2017. (A) NZ PhD students enrolled at universities at any time in the year, all fields. The ",
  "NZ border was closed to most new international students from 2020 until 31 July 2022. (B) US doctoral students in science, engineering ",
  "and health, counted in the fall. Domestic students are US citizens and permanent residents. International students hold temporary visas.")
captions[["fig7_research_funding"]] <- paste0(
  "Figure 7. Changes in government research funding. National currencies were converted to constant 2020 US dollars at purchasing power ",
  "parity (PPP). (A) NZ Budget science appropriations for fiscal years 2018/19 to 2026/27, grouped into classes of fund (Table S8). Values ",
  "for 2026/27 are from the Budget. (B) US federal obligations for basic and applied research in fiscal years 2016 to 2025. Obligations are ",
  "broken down by funding agency and by type of organisation that performs the research, so the same funds can appear in both breakdowns. ",
  "Date ranges differ because of data availability.")
captions[["fig8_since_2025"]] <- paste0(
  "Figure 8. Recent changes. Percentage change since January 2025 (or since the last comparable funding round) in jobs, funding, grants and ",
  "the doctoral pipeline. Marker shape and colour indicate the degree of uncertainty. Official numbers are the agency's or funder's final ",
  "figures. Preliminary numbers are the agency's or funder's own figures and may be revised. Announced numbers are plans not yet carried ",
  "out, such as a budget, an expected number of grants or a planned cut. Estimates are data obtained from a university association, a ",
  "grant tracker, or a news report, or calculated from their figures. Annual funding is in real terms (adjusted for inflation), whereas money for new grants is ",
  "not. Details for each point are provided in Table S9.")
captions[["fig9_government_science_workforce"]] <- paste0(
  "Figure 9. Recent changes in staffing at government science institutes, agencies and departments. (A) New Zealand. Changes for ",
  "government departments run from 30 June 2023 to 31 March 2026, and changes for Crown research institutes run from 30 June 2023 to 30 ",
  "June 2025. Asterisks mark institutes whose staff counts include contractors, research associates or subsidiaries. AgResearch data begin ",
  "on 30 June 2022, and NIWA does not publish a staff total. Staff counts for each institute are given in Table S3. (B) United States. ",
  "Changes run from 31 December 2024 to 31 August 2026.")
captions[["figS1_government_funded_rd"]] <- paste0(
  "Figure S1. Government-funded R&D as a percentage of GDP. Values are the part of total R&D spending (Fig. 1A) that is financed by ",
  "government. New Zealand and the United States are shown with thick lines. The dashed line is the median of the OECD member countries. ",
  "It is shown for years in which at least ", ri$min_n, " members reported. Gaps in a line mark years in which a country did not report a ",
  "breakdown by source of funds. Australia is not shown because it did not report this breakdown. Data for all ", ri$n_members,
  " OECD countries are presented in Table S1.")
captions[["figS2_us_staff_reclassification_check"]] <- paste0(
  "Figure S2. Sensitivity of US university staff trends (Fig. 4B) to possible reclassification of staff. (A) All 277 universities are ",
  "included, as in Fig. 4B. (B) Universities whose staff numbers jumped in a category were removed from that category only. A jump was ",
  "defined as a change of more than 100 people and more than 50% between consecutive years, or a rise from zero of more than 100 people. ",
  "Such jumps are consistent with staff being moved between IPEDS categories or with reporting units being merged. They are also ",
  "consistent with genuine large-scale hiring. Panel B retains 260 of 277 universities for full-time assistant professors, 274 for ",
  "full-time professors and associate professors, 257 for research staff and 251 for part-time instructional staff. In total, 52 ",
  "universities were flagged in at least one category. From 2016 to 2024, research staff grew by 23% in A and by 13% in B. Part-time ",
  "instructional staff grew by 12% in A and by 3% in B. The other two categories differed by one percentage point. All values are headcounts.")
captions[["figS3_full_time_employment"]] <- paste0(
  "Figure S3. Percentage of staff employed full-time, by job category. (A) NZ universities in 2025 (headcount). Staff were counted as ",
  "full-time only if they were employed full-time for the whole year, so these percentages are lower limits. Among staff not employed ",
  "full-time, the mean FTE was 0.50 for professors, 0.48 for senior lecturers and 0.39 for research staff. Percentages for government ",
  "research organisations are based on the part-time share each reported in its most recent annual report that gave one (GNS Science, June ",
  "2025; ESR and Plant & Food Research, June 2023). The share for Plant & Food Research refers to salaried staff. The other Crown research ",
  "institutes do not report this figure. (B) US R1 and R2 universities (N = 277) on 1 November 2024. Each institution defines full-time ",
  "status. NTT stands for not on the tenure track. For the federal research agencies (USDA Agricultural Research Service, USGS, NOAA, ",
  "NIST, NIH and CDC), full-time staff are those on full-time work schedules on 31 December 2024.")
captions[["figS4_government_science_workforce_full"]] <- paste0(
  "Figure S4. Full version of Fig. 9. (A) The panel repeats Fig. 9A and adds government-sector R&D personnel and researchers (full-time ",
  "equivalents) from the Stats NZ R&D survey for survey years 2022 to 2024 (grey). (B) Changes run from 31 December 2024 to 31 August ",
  "2026. STEM occupations are the science, engineering, technology and mathematics occupation groups. The top row of the STEM panel shows ",
  "all STEM-occupation staff across the federal government. NZ does not publish agency-level counts of STEM occupations or doctorate holders.")
captions[["TableS1_oecd_rd_intensity"]] <- paste0(
  "Table S1. R&D spending as a percentage of GDP for all ", ri$n_members, " OECD member countries. Values are for the latest year available ",
  "for each country, so years differ. Country codes follow ISO 3166. The gerd_pct_gdp column gives gross domestic expenditure on R&D (GERD) ",
  "from all sources. The gov_financed_pct_gdp column gives the part financed by government, and gov_share_of_gerd_pct gives the ",
  "government-financed share of GERD in the same year. Six further columns show how the source of funds changed since 2010. The ",
  "share_start_year column gives the first year from 2010 in which the country reported R&D spending by source of funds. ",
  "The business_share columns give the business-financed share of GERD in that year and in the latest year (gov_year), and the change in ",
  "percentage points. The gov_share columns give the government-financed share in the first year and its change to the latest year. ",
  "First and latest years differ between countries. Australia did not report R&D spending by source of funds. ",
  "Ranks are among members (1 = highest). The OECD total is the OECD's own aggregate ",
  "(combined R&D spending divided by combined GDP). The median is the unweighted median of the members' latest values or changes. Data are from the ",
  "OECD Main Science and Technology Indicators (data-explorer.oecd.org), measures G, G_FB and G_FG, as percentages of GDP.")
captions[["TableS2_job_loss_sources"]] <- paste0(
  "Table S2. Science job losses from mid-2023 to 2026 (Fig. 2). Each row is one announcement with its source. The roles_low and roles_high ",
  "columns give the range of roles stated by the source. The status column gives the status reported, such as confirmed or proposed. The ",
  "counted_in column shows how each row was used. Strict rows are confirmed losses in clearly identified science roles and are counted ",
  "under both definitions. Broad-only rows are proposed cuts, university layoffs not broken down by role and research contractors. They ",
  "are counted under the broad definition only. Excluded rows are listed for completeness but are not counted, for example because they ",
  "overlap another row. Changes in US federal agency staff are from the US Office of Personnel Management and are not listed row by row.")
captions[["TableS3_nz_research_institute_staff"]] <- paste0(
  "Table S3. Staff at NZ Crown research institutes and Callaghan Innovation before and after the 2023-2025 cuts (Figs. 3 and 9). The ",
  "staff_measure column gives the count each institute reports (full-time equivalents, permanent full-time equivalents, or headcounts that ",
  "include contractors, research associates or subsidiaries). Staff levels therefore cannot be compared between institutes, but the ",
  "percentage change within each institute can. The before and after columns give staff on the dates shown. The successor_2025 column ",
  "gives the organisation each institute joined in 2025. Staff numbers are from annual reports (source_before and source_after), with page ",
  "numbers in the pages column. NIWA does not publish a staff total.")
captions[["TableS4_nz_university_staff_headcount_fte"]] <- paste0(
  "Table S4. Staff at NZ universities in 2016 and 2025 as headcounts and full-time equivalents (FTE). Staff groups match Fig. 4A, and all ",
  "fields are included, not only science. The change columns give the 2025 value minus the 2016 value. The pct_change columns give the ",
  "change as a percentage of the 2016 value. Other teaching staff include senior tutors, tutors, visiting academics ",
  "and teaching fellows. The Ministry of Education rounds counts to the nearest 5. Data are from the ", SRC$moe_staff, ", Table HNR.2.")
captions[["TableS5_us_instructional_staff_full_time"]] <- paste0(
  "Table S5. Instructional staff at US R1 and R2 research universities (N = 277) on 1 November 2024, by tenure status and contract length ",
  "(headcount). Each institution defines full-time status. The % full-time column gives full-time staff as a percentage of the row total. ",
  "The % of all column gives the row total as a percentage of all instructional staff. Data are from the ", SRC$ipeds, ", Human ",
  "Resources component, Employees by Assigned Position (EAP).")
captions[["TableS6_nz_university_staff_full_time"]] <- paste0(
  "Table S6. Staff at NZ universities in 2025, by designation (headcount). Staff were counted as full-time only if they were employed ",
  "full-time for the whole year, so the full-time percentage is a lower limit. The % of all column gives the row total as a percentage of ",
  "all university staff. Mean FTE is the full-time equivalent per person among staff not counted as full-time. It was calculated as (FTE ",
  "minus full-time headcount) divided by (total minus full-time headcount). The Ministry of Education rounds counts to the nearest 5. Data ",
  "are from the ", SRC$moe_staff, ", Tables HNR.2 and HNR.4.")
captions[["TableS7_full_time_nz_vs_us"]] <- paste0(
  "Table S7. Percentage of staff employed full-time in the closest equivalent categories in NZ and the US. Percentages are weighted by ",
  "headcount (total full-time staff divided by total staff), and the n columns give headcounts. NZ university data are from 2025 (Table ",
  "S6), and staff were counted as full-time only if they were employed full-time for the whole year. The NZ government research ",
  "organisations are GNS Science (30 June 2025; annual report 2025, p. 22), ESR (30 June 2023; annual report 2022/23, p. 36) and Plant & ",
  "Food Research (30 June 2023; annual report 2023, p. 69). ESR and Plant & Food Research report only a rounded part-time percentage ",
  "(17%), so their full-time counts were estimated from it. The percentage for Plant & Food Research refers to salaried staff and was ",
  "applied to its total headcount of 975. US university data are from 1 November 2024 (Table S5). US federal data cover the USDA ",
  "Agricultural Research Service, USGS, NOAA, NIST, NIH and CDC on 31 December 2024 (", SRC$opm, "). NZ lecturers include fixed-term as ",
  "well as continuing appointments. US tenure-track faculty exclude assistant professors who are not on the tenure track. NZ other ",
  "teaching staff include teaching fellows, senior tutors, tutors and visiting academics.")
captions[["TableS8_nz_fund_classes"]] <- paste0(
  "Table S8. Classification of NZ Budget science appropriations (Vote Business, Science and Innovation) into the classes of fund used in ",
  "Fig. 7A. Each row is one appropriation or category. The oecd_type_proxy column gives the OECD research type (basic, applied or ",
  "experimental development) that each class most resembles. The main_recipients and rationale columns describe who receives the money ",
  "and why it was assigned to its class. Business R&D support is not included in the Fig. 7A total.")
captions[["TableS9_since2025_indicators"]] <- paste0(
  "Table S9. Indicators of change since January 2025 (Fig. 8). Each row is one country and indicator. The pct_change column gives the ",
  "percentage change, and the measure column describes what was compared, the period and the numbers used. The status column gives the ",
  "certainty of each number, using the categories defined for Fig. 8. Rows marked (not plotted) are listed for completeness but do not ",
  "appear in Fig. 8. The source and source_url columns give the page each number comes from. Rows without a URL were computed from the ",
  "datasets used for Figs. 3, 4, 6 and 7.")
missing_src <- setdiff(grep("^fig", names(captions), value = TRUE), names(sources))
if (length(missing_src)) stop("no data source entry for: ", paste(missing_src, collapse = ", "))
writeLines(unlist(imap(captions[c(sort(grep("^fig", names(captions), value = TRUE)), sort(grep("^fig", names(captions), value = TRUE, invert = TRUE)))], \(t, n) c(paste0("## ", n), "", t, ""))), "outputs/article/captions.md")
writeLines(c("# Data sources, by figure and table", "",
             unlist(imap(sources[sort(names(sources))], \(t, n) c(paste0("## ", n), "", t, ""))),
             unlist(imap(captions[sort(grep("^Table", names(captions), value = TRUE))], \(t, n) c(paste0("## ", n), "", "See the table caption in captions.md.", "")))),
           "outputs/article/data_sources.md")
message("Done (article figures).")
