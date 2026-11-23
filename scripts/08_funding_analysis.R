# Steps 5-8: R&D funding, NZ vs US. All statistics and figures.
#
# UNIT: constant 2020 US dollars at purchasing power parity ("2020 PPP $"). For a value V_t in national
# currency of year t:   V_PPP2020 = V_t / (P_t / P_2020) / PPP_2020
#   P_t      = the country's own GDP implicit price index (OECD MSTI measure PI, 2020 = 1)
#   PPP_2020 = OECD GDP purchasing power parity for 2020, national currency per US$ (NZ: 1.423; US: 1)
# i.e. remove each country's own inflation, then convert at the exchange rate that equalises the
# price of the whole GDP basket. This is the OECD's own method for its "constant prices, PPP" R&D
# series; check 1 below reproduces OECD's published NZ and US values from national currency.
#
# YEARS: OECD labels a NZ fiscal year (1 July - 30 June) by the calendar year in which it STARTS
# (OECD 2023 = Stats NZ survey year ended June 2024; check 2). NZ Budget years are mapped the same way
# (2025/26 -> 2025). US federal fiscal years (1 Oct - 30 Sep) are labelled by the year they END and
# are deflated with that calendar year's price index.
#
# Run from the repository root:  Rscript scripts/08_funding_analysis.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot); library(jsonlite); library(scales) })
P   <- function(f) file.path("data/processed", f)
TAB <- function(d, f) write_csv(d, file.path("outputs/supporting/tables", f))
dir.create("outputs/supporting/tables", recursive = TRUE, showWarnings = FALSE)
dir.create("outputs/supporting/figures", recursive = TRUE, showWarnings = FALSE)
log_lines <- character()
note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
pct  <- function(new, old) 100 * (new / old - 1)
pal  <- c("#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4")
ctry <- c(NZL = "New Zealand", USA = "United States")
theme_set(theme_cowplot(11) + background_grid(major = "y", colour.major = "grey92"))

# ---- conversion factors -------------------------------------------------------------------------
msti <- read_csv(P("oecd_msti.csv"), show_col_types = FALSE)
conv <- msti |> filter(MEASURE %in% c("PI", "PPP")) |>
  select(REF_AREA, MEASURE, year = TIME_PERIOD, OBS_VALUE) |>
  pivot_wider(names_from = MEASURE, values_from = OBS_VALUE) |>
  group_by(REF_AREA) |> mutate(ppp2020 = PPP[year == 2020], pi2020 = PI[year == 2020]) |> ungroup() |>
  mutate(factor = 1 / (PI / pi2020) / ppp2020)    # multiply national currency by this
last_pi <- conv |> filter(!is.na(PI)) |> summarise(y = max(year), .by = REF_AREA)
to_ppp <- function(value, area, yr) {
  # years beyond the last published deflator use the last one (flagged where used)
  f <- conv |> select(REF_AREA, year, factor)
  tibble(REF_AREA = area, year = yr, value = value) |>
    left_join(last_pi, by = "REF_AREA") |> mutate(year_used = pmin(year, y)) |>
    left_join(f, by = c("REF_AREA", "year_used" = "year")) |> mutate(v = value * factor) |> pull(v)
}
TAB(conv |> select(REF_AREA, year, gdp_price_index_2020eq1 = PI, ppp_ncu_per_usd = PPP, factor_to_2020ppp = factor),
    "step5_conversion_factors.csv")
note("UNIT: constant 2020 PPP US$; NZ PPP(2020) = ", round(conv$ppp2020[conv$REF_AREA == "NZL"][1], 3),
     " NZ$ per US$; deflator last year: ", paste(last_pi$REF_AREA, last_pi$y, collapse = ", "))

# =============================================================================================
# STEP 5  Comparable totals (OECD)
# =============================================================================================
g <- read_csv(P("oecd_gerd.csv"), show_col_types = FALSE)
sof <- g |> filter(dataset == "oecd_gerd_sof", SECT_PERF == "_T", SECT_FUND %in% c("_T", "GOV", "BES", "HES", "PNP", "ROW"))
# Check 1: our conversion reproduces OECD's constant-PPP values
chk <- sof |> filter(SECT_FUND == "_T", UNIT_MEASURE %in% c("XDC", "USD_PPP")) |>
  mutate(k = paste(UNIT_MEASURE, PRICE_BASE)) |> select(REF_AREA, year = TIME_PERIOD, k, OBS_VALUE) |>
  pivot_wider(names_from = k, values_from = OBS_VALUE) |> filter(!is.na(`XDC V`), !is.na(`USD_PPP Q`)) |>
  mutate(ours = to_ppp(`XDC V`, REF_AREA, year), diff_pct = pct(ours, `USD_PPP Q`))
TAB(chk, "step5_check_ppp_conversion.csv")
note("CHECK 1 conversion vs OECD constant-PPP GERD: max |diff| = ", sprintf("%.2f%%", max(abs(chk$diff_pct))),
     " over ", nrow(chk), " country-years")
stopifnot(max(abs(chk$diff_pct)) < 0.5)

gerd <- sof |> filter(UNIT_MEASURE == "USD_PPP", PRICE_BASE == "Q") |>
  transmute(area = REF_AREA, year = TIME_PERIOD, funder = recode(SECT_FUND, `_T` = "Total", GOV = "Government",
            BES = "Business", HES = "Higher education", PNP = "Private non-profit", ROW = "Overseas"),
            usd_ppp_m = OBS_VALUE)
tord <- g |> filter(dataset == "oecd_gerd_tord", SECT_PERF == "_T", UNIT_MEASURE == "USD_PPP", PRICE_BASE == "Q") |>
  transmute(area = REF_AREA, year = TIME_PERIOD, type = recode(TYPE_RD, `_T` = "Total", BR = "Basic research",
            AR = "Applied research", ED = "Experimental development", .default = TYPE_RD), usd_ppp_m = OBS_VALUE)
gdp <- msti |> filter(MEASURE == "GDP", UNIT_MEASURE == "XDC") |>
  transmute(area = REF_AREA, year = TIME_PERIOD, gdp_xdc = OBS_VALUE * 10^(UNIT_MULT - 6))
gerd_xdc <- sof |> filter(UNIT_MEASURE == "XDC") |>
  transmute(area = REF_AREA, year = TIME_PERIOD, funder = recode(SECT_FUND, `_T` = "Total", GOV = "Government",
            BES = "Business", HES = "Higher education", PNP = "Private non-profit", ROW = "Overseas"), xdc_m = OBS_VALUE)
step5 <- gerd |> left_join(gerd_xdc, by = c("area", "year", "funder")) |> left_join(gdp, by = c("area", "year")) |>
  mutate(pct_gdp = 100 * xdc_m / gdp_xdc) |>
  left_join(gerd |> filter(funder == "Total") |> select(area, year, total = usd_ppp_m), by = c("area", "year")) |>
  mutate(share_of_gerd = 100 * usd_ppp_m / total) |> select(-total, -gdp_xdc)
TAB(step5, "step5_oecd_gerd_by_funder.csv")
# Check 5: our government-funded share of GDP equals OECD's published MSTI indicator G_FG (% GDP)
c5 <- step5 |> filter(funder == "Government", !is.na(pct_gdp)) |>
  inner_join(msti |> filter(MEASURE == "G_FG", UNIT_MEASURE == "PT_B1GQ") |> select(area = REF_AREA, year = TIME_PERIOD, oecd = OBS_VALUE),
             by = c("area", "year")) |> mutate(diff_pp = pct_gdp - oecd)
note("CHECK 5 government-funded R&D % GDP vs OECD MSTI G_FG: max |diff| = ", sprintf("%.4f", max(abs(c5$diff_pp))), " percentage points")
stopifnot(max(abs(c5$diff_pp)) < 0.005)
basic <- tord |> filter(type %in% c("Total", "Basic research", "Applied research", "Experimental development")) |>
  group_by(area, year) |> mutate(share = 100 * usd_ppp_m / usd_ppp_m[type == "Total"]) |> ungroup()
TAB(basic, "step5_oecd_gerd_by_type.csv")
# Summary: change from the first year shown in the funding figures (f5_base, below) to the latest NZ survey
# year (2023) and the latest US year. Basic research performed by universities = OECD GERD by type, HES performer.
s5_first <- 2015
hes_basic <- g |> filter(dataset == "oecd_gerd_tord", SECT_PERF == "HES", TYPE_RD == "BR", UNIT_MEASURE == "USD_PPP", PRICE_BASE == "Q") |>
  transmute(area = REF_AREA, year = TIME_PERIOD, measure = "Basic research performed by universities", usd_ppp_m = OBS_VALUE)
s5 <- bind_rows(gerd |> filter(funder %in% c("Total", "Government", "Business", "Overseas")) |> transmute(area, year, measure = paste("GERD funded by:", funder), usd_ppp_m),
                tord |> filter(type %in% c("Basic research", "Applied research", "Experimental development")) |> transmute(area, year, measure = type, usd_ppp_m),
                hes_basic) |>
  filter(!is.na(usd_ppp_m)) |> group_by(area, measure) |>
  summarise(first = s5_first, v_first = usd_ppp_m[year == s5_first], v_2023 = usd_ppp_m[year == 2023],
            latest = max(year), v_latest = usd_ppp_m[year == max(year)], .groups = "drop") |>
  mutate(pct_first_2023 = pct(v_2023, v_first), pct_first_latest = pct(v_latest, v_first))
TAB(s5, "step5_summary_first_to_latest.csv")
for (i in seq_len(nrow(s5))) note(sprintf("  STEP 5 %s %-45s %d->2023 %+.1f%%; ->%d %+.1f%%", s5$area[i], s5$measure[i], s5_first,
                                          s5$pct_first_2023[i], s5$latest[i], s5$pct_first_latest[i]))
yrs_nz <- sort(unique(gerd$year[gerd$area == "NZL"]))
note("STEP 5 OECD years: NZ ", paste(yrs_nz, collapse = ","), " (biennial full survey); US ",
     min(gerd$year[gerd$area == "USA"]), "-", max(gerd$year[gerd$area == "USA"]))

# =============================================================================================
# STEP 6  National detail
# =============================================================================================
# NZ (Stats NZ, NZ$ million nominal; survey year = year ended June)
nz_src <- read_csv(P("nz_rd_source.csv"), show_col_types = FALSE)
nz_typ <- read_csv(P("nz_rd_type.csv"), show_col_types = FALSE)
# Check 2: Stats NZ survey year Y equals OECD year Y-1 (all-sector totals, NZ$)
c2 <- nz_src |> filter(sector == "All sectors", item == "Total all sectors", !is.na(nzd_millions)) |>
  mutate(oecd_year = year - 1) |>
  left_join(gerd_xdc |> filter(area == "NZL", funder == "Total"), by = c("oecd_year" = "year"))
note("CHECK 2 Stats NZ total (survey year Y) vs OECD NZ GERD (year Y-1), NZ$m: ",
     paste0(c2$year, ": ", c2$nzd_millions, " vs ", round(c2$xdc_m), collapse = "; "))
stopifnot(all(abs(c2$nzd_millions - c2$xdc_m) / c2$xdc_m < 0.005, na.rm = TRUE))
nz6 <- nz_typ |> filter(!is.na(nzd_millions), !str_detect(item, "^Total")) |>
  mutate(sector = str_remove(sector, " \\(excluding higher education\\)"), oecd_year = year - 1,
         usd_ppp_m = to_ppp(nzd_millions, "NZL", oecd_year)) |>
  group_by(sector, year) |> mutate(share = 100 * nzd_millions / sum(nzd_millions)) |> ungroup()
TAB(nz6, "step6_nz_rd_by_sector_and_type.csv")

# US (NCSES National Patterns, current $ -> 2020 PPP $ = 2020 US$)
np <- read_csv(P("us_np_type_source.csv"), show_col_types = FALSE) |> filter(prices == "current")
us6 <- np |> filter(performer %in% c("Total", "All performers")) |>
  mutate(source = if_else(source == "All funding sources", "All sources", source),
         usd_ppp_m = to_ppp(usd_millions, "USA", year))
TAB(us6, "step6_us_rd_by_type_and_source.csv")
# Check 3: NCSES type components sum to total; NCSES total vs OECD US GERD
c3 <- us6 |> filter(source == "All sources") |> select(rd_type, year, usd_millions) |>
  pivot_wider(names_from = rd_type, values_from = usd_millions) |>
  mutate(gap = `All R&D` - `Basic research` - `Applied research` - `Experimental development`)
note("CHECK 3a NCSES basic+applied+development - total, max |gap| (current $m): ", max(abs(c3$gap)))
c3b <- us6 |> filter(source == "All sources", rd_type == "All R&D") |> select(year, ncses = usd_millions) |>
  inner_join(gerd_xdc |> filter(area == "USA", funder == "Total") |> select(year, oecd = xdc_m), by = "year") |>
  mutate(diff_pct = pct(ncses, oecd))
TAB(c3b, "step6_check_ncses_vs_oecd.csv")
note("CHECK 3b (information) NCSES total vs OECD US GERD (current $; OECD adjusts NCSES data, e.g. for capital spending): ",
     paste0(c3b$year[c3b$year >= 2016], " ", sprintf("%+.1f%%", c3b$diff_pct[c3b$year >= 2016]), collapse = "; "))

# =============================================================================================
# STEP 7  Most recent government funding: NZ Budget funds and US federal obligations
# =============================================================================================
fed <- read_csv(P("us_fed_oblig_type.csv"), show_col_types = FALSE) |>
  filter(measure %in% c("Basic research", "Applied research", "Development", "Total R&D")) |>
  mutate(usd_ppp_m = to_ppp(usd_thousands / 1000, "USA", fiscal_year))
TAB(fed, "step7_us_federal_obligations_by_type.csv")
agency <- read_csv(P("us_fed_oblig_agency.csv"), show_col_types = FALSE) |>
  filter(agency %in% c("All agencies", "National Institutes of Health", "National Science Foundation",
                       "Department of Energy", "National Aeronautics and Space Administration",
                       "Department of Defense", "Department of Agriculture", "Department of Commerce")) |>
  pivot_longer(c(total_rd, basic, applied, development), names_to = "type", values_to = "usd_thousands") |>
  select(fiscal_year, agency, type, usd_thousands) |>
  pivot_wider(names_from = fiscal_year, values_from = usd_thousands, names_prefix = "fy") |>
  mutate(pct_nominal_2024_25 = pct(fy2025, fy2024))
TAB(agency, "step7_us_federal_obligations_by_agency_fy2024_25.csv")

# ---- NZ: Vote BSI science lines (Treasury Budget expenditure data) ----------------------------
# Amounts: audited ACTUALS for every completed June year (to 2024/25); the ESTIMATED ACTUAL for
# 2025/26 and the MAIN ESTIMATES (budget) for 2026/27, where no actual exists yet.
# Years: Treasury June year J (1 Jul J-1 - 30 Jun J) is labelled J-1/J and deflated with the price
# index of year J-1, matching OECD's labelling of NZ years (check 2).
cfg_f <- fromJSON("config.json")$funding
nzl <- read_csv(P("nz_budget_lines.csv"), show_col_types = FALSE) |>
  mutate(start_year = june_year - 1, fiscal = sprintf("%d/%02d", start_year, june_year %% 100),
         basis = recode(amount_type, Actuals = "actual", `Estimated Actual` = "estimated actual",
                        `Main Estimates` = "budget"))
stopifnot(all(nzl$basis %in% c("actual", "estimated actual", "budget")))
nzl <- nzl |> mutate(usd_ppp_m = to_ppp(nzd_m, "NZL", start_year),
                     deflator_note = if_else(start_year > last_pi$y[last_pi$REF_AREA == "NZL"],
                                             "deflator held at last published year", ""))
TAB(nzl, "step7_nz_budget_lines_ppp2020.csv")
research_classes <- c("Investigator-led (basic)", "Health research (mixed)", "Mission-led / applied (contestable)",
                      "Institutional / platform", "Talent, international & promotion")
nzcls <- nzl |> filter(class != "Excluded") |>
  summarise(nzd_m = sum(nzd_m), usd_ppp_m = sum(usd_ppp_m), .by = c(class, fiscal, start_year, basis))
nztot <- bind_rows(
  nzcls |> filter(class %in% research_classes) |> mutate(class = "Research funding (classes 1-5)"),
  nzcls |> mutate(class = "All science lines incl. business R&D support")) |>
  summarise(nzd_m = sum(nzd_m), usd_ppp_m = sum(usd_ppp_m), .by = c(class, fiscal, start_year, basis))
nz7tab <- bind_rows(nzcls, nztot) |> group_by(class) |> arrange(start_year, .by_group = TRUE) |>
  mutate(first_year = fiscal[1], pct_since_first = pct(usd_ppp_m, usd_ppp_m[1])) |>
  ungroup()
TAB(nz7tab, "step7_nz_budget_by_class.csv")
TAB(nzl |> filter(class == "Excluded") |> summarise(nzd_m = sum(nzd_m), .by = c(fiscal, basis)), "step7_nz_budget_excluded_total.csv")
note("STEP 7 NZ budget: ", nrow(nzl), " line-years, ", nrow(distinct(nzl, appropriation, category)), " distinct lines, ",
     n_distinct(nzl$class), " classes; actuals ", min(nzl$fiscal[nzl$basis == "actual"]), " to ",
     max(nzl$fiscal[nzl$basis == "actual"]), "; estimated actual ", paste(unique(nzl$fiscal[nzl$basis == "estimated actual"])),
     "; budget ", paste(unique(nzl$fiscal[nzl$basis == "budget"])))
for (k in c("Research funding (classes 1-5)", "All science lines incl. business R&D support", research_classes, "Business R&D support")) {
  r <- nz7tab |> filter(class == k, start_year %in% c(2024, 2026))
  note(sprintf("  %-45s 2024/25 %+.1f%%; 2026/27 (budget) %+.1f%% vs %s", k,
               r$pct_since_first[r$start_year == 2024], r$pct_since_first[r$start_year == 2026], r$first_year[1]))
}

# Jump explained: one-off COVID support to CRIs (2019/20-2020/21). Show research funding with and without it.
nc <- nzl |> filter(class %in% research_classes) |> mutate(covid = str_detect(category, "COVID")) |>
  summarise(all = sum(usd_ppp_m), excl = sum(usd_ppp_m[!covid]), covid = sum(usd_ppp_m[covid]), .by = c(fiscal, start_year)) |>
  arrange(start_year)
TAB(nc, "step7_nz_research_covid_lines.csv")
for (i in which(nc$covid > 0)) note(sprintf("  COVID lines %s: US$%.0fm PPP (research funding %+.1f%% vs %s incl., %+.1f%% excl.)",
  nc$fiscal[i], nc$covid[i], pct(nc$all[i], nc$all[1]), nc$fiscal[1], pct(nc$excl[i], nc$excl[1])))

# Drivers of the rise and fall: change in each research line (NZ$m nominal and 2020 PPP US$m) from the first
# year to the peak year of research funding, and from the peak to the latest actual year.
rt <- nzl |> filter(class %in% research_classes) |> summarise(v = sum(usd_ppp_m), .by = start_year)
pk <- rt$start_year[which.max(rt$v)]; y0 <- min(rt$start_year); y1 <- max(nzl$start_year[nzl$basis == "actual"])
drv <- nzl |> filter(class %in% research_classes) |>
  summarise(nzd_m = sum(nzd_m), usd = sum(usd_ppp_m), .by = c(category, class, start_year)) |>
  complete(nesting(category, class), start_year, fill = list(nzd_m = 0, usd = 0)) |>
  summarise(nzd_first = nzd_m[start_year == y0], nzd_peak = nzd_m[start_year == pk], nzd_latest = nzd_m[start_year == y1],
            usd_rise = usd[start_year == pk] - usd[start_year == y0], usd_fall = usd[start_year == y1] - usd[start_year == pk],
            .by = c(category, class)) |>
  mutate(first = y0, peak = pk, latest = y1) |> arrange(desc(abs(usd_rise) + abs(usd_fall)), category)
TAB(drv, "step7_nz_research_drivers.csv")
note(sprintf("  Research funding peaked in %d/%02d; largest line changes first->peak and peak->latest (%d/%02d), 2020 PPP US$m:", pk, (pk + 1) %% 100, y1, (y1 + 1) %% 100))
for (i in 1:6) note(sprintf("    %-55s %+6.1f  %+6.1f", drv$category[i], drv$usd_rise[i], drv$usd_fall[i]))

# CHECK 4a: the two Treasury workbook vintages agree on the year both report as actual
ov <- read_csv(P("nz_budget_vintage_overlap.csv"), show_col_types = FALSE)
note(sprintf("CHECK 4a NZ workbooks B23 vs B26, %s actuals: %d lines in both, max |difference| NZ$%.0fk",
             cfg_f$nz_budget_overlap_year, sum(!is.na(ov$b23) & !is.na(ov$b26)), max(abs(ov$b23 - ov$b26), na.rm = TRUE)))
# CHECK 4b: every line classified (06 stops otherwise)
note("CHECK 4b every NZ budget line classified: ", nrow(distinct(nzl, appropriation, category)), " distinct lines, 0 unclassified")
# CHECK 4c: Estimates PDFs (independent source; estimated actual = forecast ~1 month before year end)
#           vs the workbook for the same fund-year (actual where it exists)
pdf_path <- P("nz_estimates_pdf_funds.csv")
if (file.exists(pdf_path)) {
  pdf <- read_csv(pdf_path, show_col_types = FALSE) |>
    transmute(fund, workbook_regex, june_year = budget_year, pdf_est_actual_k = est_actual_prev) |>
    filter(!is.na(pdf_est_actual_k))
  key <- nzl |> mutate(k = paste(appropriation, "|", category))
  wb_for <- function(rx, jy) {
    x <- key |> filter(june_year == jy, str_detect(k, rx))
    tibble(workbook_k = if (nrow(x)) sum(x$nzd_m) * 1000 else NA_real_,
           workbook_basis = if (nrow(x)) paste(unique(x$basis), collapse = "+") else NA_character_)
  }
  c4 <- pdf |> mutate(w = map2(workbook_regex, june_year, wb_for)) |> unnest(w) |>
    filter(!is.na(workbook_k), workbook_k > 0 | pdf_est_actual_k > 0) |>
    mutate(fiscal = sprintf("%d/%02d", june_year - 1, june_year %% 100),
           pdf_vs_workbook_pct = pct(pdf_est_actual_k, workbook_k))
  TAB(c4 |> select(fund, fiscal, workbook_basis, pdf_est_actual_k, workbook_k, pdf_vs_workbook_pct),
      "step7_check_nz_estimates_vs_actuals.csv")
  a4 <- c4 |> filter(workbook_basis == "actual", is.finite(pdf_vs_workbook_pct))
  e4 <- c4 |> filter(workbook_basis == "estimated actual")
  note(sprintf(paste0("CHECK 4c NZ Estimates PDFs vs workbook: estimated actual vs actual, %d fund-years, median |diff| %.1f%%, ",
                      "within 5%%: %d, largest: %s; same-vintage estimated actuals (2025/26) max |diff| %.1f%%"),
               nrow(a4), median(abs(a4$pdf_vs_workbook_pct)), sum(abs(a4$pdf_vs_workbook_pct) <= 5),
               paste(head(with(a4[order(-abs(a4$pdf_vs_workbook_pct)), ], sprintf("%s %s %+.1f%%", fund, fiscal, pdf_vs_workbook_pct)), 3), collapse = "; "),
               if (nrow(e4)) max(abs(e4$pdf_vs_workbook_pct)) else NA))
}

# =============================================================================================
# STEP 8  Figures
# =============================================================================================
pct_lab <- function(x) sprintf("%+.0f%%", x)
# Trend figures and tables are indexed to the FIRST year shown (0% = start of chart).

# Fig 5A: government- and business-funded R&D, % change since the first year shown (constant 2020 PPP $)
f5_base <- 2015
f5a_dat <- gerd |> filter(funder %in% c("Government", "Business"), year >= f5_base) |>
  group_by(area, funder) |> filter(any(year == f5_base)) |>
  mutate(chg = pct(usd_ppp_m, usd_ppp_m[year == f5_base])) |> ungroup() |>
  mutate(country = ctry[area], funder = paste(funder, "funded"))
f5a <- ggplot(f5a_dat, aes(year, chg, colour = country)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(linewidth = 0.9) + geom_point(size = 1.8) + facet_wrap(~funder) +
  scale_colour_manual(values = c(`New Zealand` = pal[1], `United States` = pal[2]), name = NULL) +
  scale_y_continuous(labels = pct_lab) + scale_x_continuous(breaks = seq(2015, 2024, 2)) +
  labs(title = "R&D spending by funder, change since 2015", x = NULL, y = "% change since 2015 (2020 PPP $)",
       caption = "Source: OECD GERD by source of funds. NZ surveyed every two years (OECD year t = NZ year ending June t+1).") +
  theme(legend.position = "top", strip.background = element_blank(), strip.text = element_text(face = "bold"))

# Fig 5B: government-funded R&D as % of GDP
f5b_dat <- step5 |> filter(funder == "Government", year >= 2015, !is.na(pct_gdp)) |> mutate(country = ctry[area])
f5b <- ggplot(f5b_dat, aes(year, pct_gdp, colour = country)) + geom_line(linewidth = 0.9) + geom_point(size = 1.8) +
  scale_colour_manual(values = c(`New Zealand` = pal[1], `United States` = pal[2]), name = NULL) +
  scale_y_continuous(labels = function(x) paste0(x, "%"), limits = c(0, NA)) +
  scale_x_continuous(breaks = seq(2015, 2024, 2)) +
  labs(title = "Government-funded R&D as a share of GDP", x = NULL, y = "% of GDP",
       caption = "Source: OECD GERD (government source of funds) and OECD MSTI GDP, both in national currency.\nUS 2020 peak: government-funded R&D rose 9.1% while GDP fell 0.8% (current $, COVID-19 recession).") +
  theme(legend.position = "top")

# Fig 5C: basic research share of all R&D
f5c_dat <- basic |> filter(type == "Basic research", year >= 2015) |> mutate(country = ctry[area])
f5c <- ggplot(f5c_dat, aes(year, share, colour = country)) + geom_line(linewidth = 0.9) + geom_point(size = 1.8) +
  scale_colour_manual(values = c(`New Zealand` = pal[1], `United States` = pal[2]), name = NULL) +
  scale_y_continuous(labels = function(x) paste0(x, "%"), limits = c(0, NA)) +
  scale_x_continuous(breaks = seq(2015, 2024, 2)) +
  labs(title = "Basic research as a share of all R&D", x = NULL, y = "% of R&D spending",
       caption = "Source: OECD GERD by type of R&D (all funders, all performers).") + theme(legend.position = "top")

# Fig 7: government research funding, % change since the first year shown (NZ Budget classes; US federal obligations)
f7b_base <- 2016   # first fiscal year shown (FY2016 needs no 2015 deflator)
us7 <- fed |> filter(measure %in% c("Basic research", "Applied research"), fiscal_year >= f7b_base) |>
  group_by(measure) |> mutate(chg = pct(usd_ppp_m, usd_ppp_m[fiscal_year == f7b_base])) |> ungroup()
f7b <- ggplot(us7, aes(fiscal_year, chg, colour = measure)) + geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(linewidth = 0.9) + geom_point(aes(shape = preliminary), size = 2) +
  scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 1), guide = "none") +
  scale_colour_manual(values = c(`Basic research` = pal[1], `Applied research` = pal[2]), name = NULL) +
  scale_y_continuous(labels = pct_lab) + scale_x_continuous(breaks = 2016:2025) +
  labs(title = "US federal research obligations, change since FY2016", x = "Federal fiscal year (ends 30 Sep)",
       y = "% change since FY2016 (2020 PPP $)", caption = "Source: NCSES Federal Funds for R&D. Open point: FY2025 preliminary.\nFY2023 applied-research peak: concentrated in applied life sciences and in\nresearch performed by businesses (NCSES Federal Funds table 2); funding agency not identified.") +
  theme(legend.position = "top", axis.text.x = element_text(angle = 45, hjust = 1))
nz_levels <- c("Research funding (classes 1-5)", "Investigator-led (basic)", "Health research (mixed)",
               "Mission-led / applied (contestable)", "Institutional / platform", "Talent, international & promotion",
               "Business R&D support")
# legend labels: the total is classes 1-5 (all research funding except business R&D support), shown dashed
nz_labels <- c("Total research funding (excl. business R&D support)", "Investigator-led (basic)", "Health research (mixed)",
               "Mission-led / applied (contestable)", "Institutional / platform", "Talent, international & promotion",
               "Business R&D support (not in total)")
f7a_base <- min(nz7tab$start_year)   # 2018/19, first year shown
nz7 <- nz7tab |> filter(class %in% nz_levels) |> mutate(class = factor(class, levels = nz_levels)) |>
  group_by(class) |> mutate(pct_fig = pct(usd_ppp_m, usd_ppp_m[start_year == f7a_base])) |> ungroup()
f7a <- ggplot(nz7, aes(start_year, pct_fig, colour = class)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(aes(linewidth = class == "Research funding (classes 1-5)", linetype = class)) +
  geom_point(aes(shape = basis), size = 2) +
  scale_linewidth_manual(values = c(`TRUE` = 1.4, `FALSE` = 0.8), guide = "none") +
  scale_shape_manual(values = c(actual = 16, `estimated actual` = 15, budget = 1), name = NULL,
                     breaks = c("actual", "estimated actual", "budget"),
                     labels = c("actual", "estimated actual (2025/26)", "Budget (2026/27)")) +
  scale_colour_manual(values = setNames(c("black", pal[1:4], "#8a5fbf", pal[5]), nz_levels), labels = nz_labels, name = NULL) +
  scale_linetype_manual(values = setNames(c(rep("solid", 6), "22"), nz_levels), labels = nz_labels, name = NULL) +
  scale_y_continuous(labels = pct_lab) +
  scale_x_continuous(breaks = sort(unique(nz7$start_year)), labels = \(x) sprintf("%d/%02d", x, (x + 1) %% 100)) +
  labs(title = "NZ government science funding, change since 2018/19", x = "NZ fiscal year (1 Jul - 30 Jun)",
       y = "% change since 2018/19 (2020 PPP $)",
       caption = paste0("Source: NZ Treasury Budget expenditure data, Vote BSI science lines.\n",
                        "Classes: data/manual/nz_fund_classification.csv.\n",
                        "2020/21 peak: one-off COVID support to CRIs, SSIF increase, National Science Challenges (ended June 2024).\n",
                        "2026/27: Budget 2026 moved funds between classes; compare the total, not the split.\n",
                        "Investigator-led = Marsden Fund appropriation, which pays all live 3-year grants. It was flat at\n",
                        "NZ$78.5m from 2019/20 to 2025/26, so the fall to 2025/26 is inflation; NZ$73.5m in 2026/27,\n",
                        "NZ$55.8m from 2028/29. Money for NEW Marsden grants fell 30% in the 2026 round (fig 9).")) +
  theme(legend.position = "top", legend.direction = "vertical", axis.text.x = element_text(angle = 45, hjust = 1),
        plot.caption = element_text(hjust = 0), plot.caption.position = "plot")
# Fig 7c: US federal research by agency and by performer, the closest US analogue of NZ's fund classes (fig 7a).
#   NZ class                         -> US series (NCSES Federal Funds historical tables 77, 85; research = basic + applied)
#   Research funding (classes 1-5)   -> all federal research
#   Investigator-led (Marsden)       -> NSF research
#   Health research (HRC)            -> NIH research
#   Mission-led (Endeavour etc.)     -> research funded by DoD, DOE, NASA, USDA and Commerce
#   Institutional / platform (SSIF)  -> research performed in federal labs (intramural) and FFRDCs
#   Business R&D support             -> research performed by businesses
#   Agency and performer series are two different splits of the same total, so they overlap (NZ classes do not).
ra <- read_csv(P("us_fed_research_by_agency.csv"), show_col_types = FALSE) |> filter(rd_type == "Research", fiscal_year >= f7b_base)
rp <- read_csv(P("us_fed_research_by_performer.csv"), show_col_types = FALSE) |> filter(fiscal_year >= f7b_base)
mission <- c("Department of Defense", "Department of Energy", "National Aeronautics and Space Administration",
             "Department of Agriculture", "Department of Commerce")
us_levels <- c("All federal research", "NSF", "NIH", "Mission agencies (DoD, DOE, NASA, USDA, Commerce)",
               "Federal labs + FFRDCs (performers)", "Businesses (performers)")
us7c <- bind_rows(
  ra |> filter(agency == "All agencies") |> mutate(series = us_levels[1]),
  ra |> filter(agency == "National Science Foundation") |> mutate(series = us_levels[2]),
  ra |> filter(agency == "National Institutes of Health") |> mutate(series = us_levels[3]),
  ra |> filter(agency %in% mission) |> mutate(series = us_levels[4]),
  rp |> filter(performer %in% c("Federal agencies (intramural)", "FFRDCs")) |> mutate(series = us_levels[5]),
  rp |> filter(performer == "Businesses") |> mutate(series = us_levels[6])) |>
  summarise(usd_m = sum(usd_millions, na.rm = TRUE), preliminary = any(preliminary), .by = c(series, fiscal_year)) |>
  mutate(usd_ppp_m = to_ppp(usd_m, "USA", fiscal_year)) |>
  group_by(series) |> arrange(fiscal_year) |> mutate(pct_fig = pct(usd_ppp_m, first(usd_ppp_m))) |> ungroup() |>
  mutate(series = factor(series, levels = us_levels))
TAB(us7c, "step7_us_federal_research_by_series.csv")
chk7c <- ra |> filter(agency == "All agencies") |> select(fiscal_year, t77 = usd_millions) |>
  left_join(rp |> filter(performer == "Total") |> select(fiscal_year, t85 = usd_millions), by = "fiscal_year") |>
  left_join(fed |> filter(measure %in% c("Basic research", "Applied research")) |> summarise(t1 = sum(usd_thousands) / 1000, .by = fiscal_year), by = "fiscal_year")
note("CHECK 7c all-agency research: table 77 = table 85 = table 1 (basic + applied), max |diff| $",
     max(abs(c(chk7c$t77 - chk7c$t85, chk7c$t77 - chk7c$t1)), na.rm = TRUE), "M over FY", min(chk7c$fiscal_year), "-", max(chk7c$fiscal_year))
for (s in us_levels) { x <- us7c |> filter(series == s); note(sprintf("  FIG 7c %-52s FY%d->FY%d %+.1f%%; peak FY%d %+.1f%%", s, min(x$fiscal_year), max(x$fiscal_year),
  last(x$pct_fig), x$fiscal_year[which.max(x$pct_fig)], max(x$pct_fig))) }
appr <- read_csv("data/manual/us_appropriations_nih_nsf.csv", show_col_types = FALSE) |> arrange(agency, fiscal_year) |>
  summarise(chg = 100 * (last(usd_millions) / first(usd_millions) - 1), .by = agency)
note("FY2026 enacted vs FY2025 (current $): ", paste0(appr$agency, " ", sprintf("%+.1f%%", appr$chg), collapse = "; "))
f7c <- ggplot(us7c, aes(fiscal_year, pct_fig, colour = series)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(aes(linewidth = series == "All federal research")) +
  geom_point(aes(shape = preliminary), size = 2) +
  scale_linewidth_manual(values = c(`TRUE` = 1.4, `FALSE` = 0.8), guide = "none") +
  scale_shape_manual(values = c(`FALSE` = 16, `TRUE` = 1), labels = c("actual", "preliminary (FY2025)"), name = NULL) +
  scale_colour_manual(values = setNames(c("black", pal), us_levels), name = NULL) +
  scale_x_continuous(breaks = f7b_base:2025) +
  labs(title = "US federal research funding, change since FY2016", x = "Federal fiscal year (ends 30 Sep)",
       y = "% change since FY2016 (2020 PPP $)",
       caption = paste0("Research = basic + applied obligations. Colours match the closest NZ class in fig 7a: NSF ~ investigator-led; NIH ~ health;\n",
                        "mission agencies ~ mission-led; federal labs + FFRDCs ~ institutional; businesses ~ business R&D support.\n",
                        "Agency and performer lines are different splits of the same total and overlap. Businesses FY2023 peak: see fig 7b note.\nFY2026 enacted vs FY2025 (current $): ",
                        paste0(appr$agency, " ", sprintf("%+.1f%%", appr$chg), collapse = ", "),
                        ".\nSource: NCSES Federal Funds for R&D, historical tables 77 and 85 (nsf26316); appropriations: CRS R43341, AAS.")) +
  theme(legend.position = "top", legend.direction = "vertical", axis.text.x = element_text(angle = 45, hjust = 1),
        plot.caption = element_text(hjust = 0, size = 8), plot.caption.position = "plot")
# NZ-US paired figures share the metric axis: one y range for figs 7a and 7b, from both countries' data, rounded out to 5%
rng7 <- range(c(nz7$pct_fig, us7$chg, us7c$pct_fig), na.rm = TRUE); rng7 <- c(floor(rng7[1] / 5) * 5, ceiling(rng7[2] / 5) * 5)
br7 <- seq(-100, 100, 20)
f7a <- f7a + scale_y_continuous(labels = pct_lab, limits = rng7, breaks = br7)
f7b <- f7b + scale_y_continuous(labels = pct_lab, limits = rng7, breaks = br7)
f7c <- f7c + scale_y_continuous(labels = pct_lab, limits = rng7, breaks = br7)
note("Figs 7a/7b/7c shared y range: ", rng7[1], "% to ", rng7[2], "%")
ggsave("outputs/supporting/figures/fig7a_nz_budget_funds.png", f7a, width = 7, height = 6, dpi = 300, bg = "white")
figs <- list(f5a, f5b, f5c, f7a, f7c, f7b)
ggsave("outputs/supporting/figures/fig5a_gerd_by_funder.png", f5a, width = 8, height = 4.5, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig5b_gov_rd_pct_gdp.png", f5b, width = 6.5, height = 4.5, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig5c_basic_share.png", f5c, width = 6.5, height = 4.5, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig7b_us_federal_research.png", f7b, width = 6.5, height = 4.8, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig7c_us_federal_research_by_series.png", f7c, width = 7, height = 6, dpi = 300, bg = "white")
# Fig 7 pair: NZ (fig 7a) left, US (fig 7c) right. align = "hv" + axis = "tblr" gives both panels the same plotting area;
# both already share the y range rng7. Panel letters are 2x cowplot's default (14 -> 28 pt) and sit on the title line:
# each title is indented to make room, so no extra space is added above the titles.
lab_pt <- 28
indent <- strrep("\u2003", 3)   # em spaces: room for the panel letter on the title line (title margins are ignored)
pair_theme <- theme(plot.title.position = "plot",
                    plot.caption = element_text(hjust = 0, size = 8), legend.spacing.x = unit(14, "pt"))
fig7 <- plot_grid(f7a + pair_theme + labs(title = paste0(indent, "NZ government science funding, since 2018/19")),
                  f7c + pair_theme + labs(title = paste0(indent, "US federal research funding, since FY2016")),
                  ncol = 2, align = "hv", axis = "tblr",
                  labels = c("A", "B"), label_size = lab_pt, label_x = 0.004, hjust = 0, label_y = 1, vjust = 1.05)
ggsave("outputs/supporting/figures/fig7_nz_us_funding.png", fig7, width = 14, height = 6.6, dpi = 300, bg = "white")
saveRDS(list(nz = f7a, us = f7c), "data/processed/ggplot_funding_panels.rds")
comb <- plot_grid(plotlist = figs, labels = "AUTO", ncol = 2)
ggsave("outputs/supporting/figures/fig_funding_combined.png", comb, width = 14, height = 5 * ceiling(length(figs) / 2), dpi = 300, bg = "white")

writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), R.version.string, log_lines),
           "outputs/supporting/validation_report_funding.txt")
message("Done (funding).")
