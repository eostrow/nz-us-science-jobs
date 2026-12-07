# Step 1-4: all statistics, validation checks and figures.
#
# Reads only data/processed/*.csv (written by the Python scripts) and data/manual/*.csv.
# Writes outputs/supporting/tables/*.csv, outputs/supporting/figures/*.png and outputs/supporting/validation_report.txt.
#
# Run from the repository root:  Rscript scripts/07_staff_analysis.R

suppressPackageStartupMessages({
  library(tidyverse); library(cowplot); library(jsonlite); library(scales)
})
cfg  <- fromJSON("config.json")
P    <- function(f) file.path("data/processed", f)
TAB  <- function(d, f) write_csv(d, file.path("outputs/supporting/tables", f))
dir.create("outputs/supporting/tables", recursive = TRUE, showWarnings = FALSE)
dir.create("outputs/supporting/figures", recursive = TRUE, showWarnings = FALSE)
log_lines <- character()
note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
pct  <- function(new, old) 100 * (new / old - 1)

# Validated categorical slots (light mode) from the reference palette; fixed order.
pal  <- c("#2a78d6", "#eb6834", "#1baf7a", "#eda100")
theme_set(theme_cowplot(11) + background_grid(major = "y", colour.major = "grey92"))

# =============================================================================
# STEP 1a  New Zealand universities  (Ministry of Education, HNR.2 / HNR.4 / HNR.11)
# =============================================================================
nz <- read_csv(P("nz_staff_by_designation.csv"), show_col_types = FALSE) |>
  filter(subsector == "Universities")

nz_rows <- tribble(
  ~row,                                      ~broad,            ~designation,
  "Professors",                              "Academic staff",  "Professors",
  "Associate professors",                    "Academic staff",  "Readers/Associate Professors",
  "Senior lecturers",                        "Academic staff",  "Senior Lecturers",
  "Lecturers",                               "Academic staff",  "Lecturers",
  "Other teaching staff (incl. tutors)",     "Academic staff",  "Other teaching staff (includes tutors)",
  "All academic staff",                      "Academic staff",  "Total",
  "Research-only staff",                     "Research staff",  "Research-only staff",
  "Research support staff",                  "Research staff",  "Research support staff",
  "All research staff",                      "Research staff",  "Total",
  "Other (professional) staff",              "Other staff",     "Total",
  "All university staff",                    "Total",           "Total")

nz_long <- nz |> inner_join(nz_rows, by = c("broad", "designation")) |> select(row, measure, year, value)
# derived groupings used for the NZ-US mapping (MoE notes the SL/L boundary is inconsistently reported)
nz_long <- bind_rows(nz_long,
  nz_long |> filter(row %in% c("Senior lecturers", "Lecturers")) |>
    summarise(value = sum(value), .by = c(measure, year)) |> mutate(row = "Senior lecturers + lecturers"),
  nz_long |> filter(row %in% c("Professors", "Associate professors")) |>
    summarise(value = sum(value), .by = c(measure, year)) |> mutate(row = "Professors + associate professors"))

yrs <- cfg$nz$report_years
nz_table <- nz_long |> filter(year %in% yrs) |>
  pivot_wider(names_from = year, values_from = value, names_prefix = "y") |>
  mutate(chg_2023_25 = y2025 - y2023, pct_2023_24 = pct(y2024, y2023),
         pct_2023_25 = pct(y2025, y2023), pct_2016_25 = pct(y2025, y2016)) |>
  arrange(measure, factor(row, levels = c(nz_rows$row, "Senior lecturers + lecturers", "Professors + associate professors")))
TAB(nz_table, "step1a_nz_university_staff.csv")
# absolute FTE change by staff group (fig 1): first year, 2023, latest year
fy <- min(nz$year); ly <- max(nz$year)
nz_abs <- nz_table |> filter(measure == "FTE") |>
  transmute(group = row, !!paste0("fte_", fy) := .data[[paste0("y", fy)]], fte_2023 = y2023, !!paste0("fte_", ly) := .data[[paste0("y", ly)]],
            !!paste0("change_", fy, "_", ly) := .data[[paste0("y", ly)]] - .data[[paste0("y", fy)]],
            !!paste0("change_2023_", ly) := .data[[paste0("y", ly)]] - y2023,
            !!paste0("pct_", fy, "_", ly) := round(100 * (.data[[paste0("y", ly)]] / .data[[paste0("y", fy)]] - 1), 1))
TAB(nz_abs, "step1a_nz_university_fte_abs_change.csv")

nz_ratio <- read_csv(P("nz_student_staff_ratio.csv"), show_col_types = FALSE) |> filter(subsector == "Universities")
TAB(nz_ratio, "step1a_nz_students_per_academic_fte.csv")

nz_ftpt <- read_csv(P("nz_academic_ftpt.csv"), show_col_types = FALSE) |>
  filter(subsector == "Universities", measure == "headcount") |>
  pivot_wider(names_from = status, values_from = value) |>
  mutate(part_time_share = `Part-time` / Total) |> relocate(`Part-time`, .before = `Full-time`)
TAB(nz_ftpt, "step1a_nz_academic_fulltime_parttime.csv")

# Check: published 2025 headline figures (Education Counts summary page)
chk <- nz_long |> filter(row == "All university staff", year == 2025)
note("CHECK NZ 2025 university headcount = 30,950: ", chk$value[chk$measure == "headcount"],
     " | FTE = 21,245: ", chk$value[chk$measure == "FTE"],
     " | ratio = 20.5: ", round(nz_ratio$students_per_academic_fte[nz_ratio$year == 2025], 2))
stopifnot(chk$value[chk$measure == "headcount"] == 30950, chk$value[chk$measure == "FTE"] == 21245)

# =============================================================================
# STEP 1b  US R1 + R2 universities  (IPEDS EAP, S_IS, EF_A; panel from HD2024)
# =============================================================================
inst <- read_csv(P("us_institutions.csv"), show_col_types = FALSE)
eap  <- read_csv(P("us_eap.csv"), show_col_types = FALSE)
# IPEDS leaves EAPFT / EAPPT blank with imputation flag "A" (not applicable) when an
# institution has no staff of that type; treat as 0 and confirm FT + PT == total for every row.
eap  <- eap |> mutate(across(c(EAPFT, EAPPT), \(x) replace_na(x, 0)))
note("CHECK US EAP FT + PT == total after blank->0: ", mean(eap$EAPFT + eap$EAPPT == eap$EAPTOT) * 100, "% of rows")
stopifnot(all(eap$EAPFT + eap$EAPPT == eap$EAPTOT))
sis  <- read_csv(P("us_sis.csv"), show_col_types = FALSE)
enr  <- read_csv(P("us_enrollment.csv"), show_col_types = FALSE)
us_years <- cfg$ipeds$years; ef_years <- cfg$ipeds$ef_years; f_pt <- cfg$ipeds$part_time_fte_factor
base_yr <- cfg$ipeds$index_base_year

r12 <- inst |> filter(carnegie %in% as.integer(names(cfg$ipeds$carnegie_codes)))
# Balanced panel: an institution is kept only if it reports staff (EAP and S_IS) in EVERY
# year of `years`, and enrolment in every year of `ef_years`. A fixed set of institutions
# means year-to-year changes are not caused by institutions entering or leaving the data.
present <- function(d, yrs) d |> filter(year %in% yrs) |> distinct(UNITID, year) |> count(UNITID) |>
  filter(n == length(yrs)) |> pull(UNITID)
panel <- Reduce(intersect, list(r12$UNITID, present(eap, us_years), present(sis, us_years), present(enr, ef_years)))
dropped <- r12 |> filter(!UNITID %in% panel)
# which years each dropped institution is missing (staff files)
miss <- dropped |> select(UNITID, INSTNM) |> cross_join(tibble(year = us_years)) |>
  anti_join(eap |> distinct(UNITID, year), by = c("UNITID", "year")) |>
  summarise(missing_years = paste(year, collapse = ","), .by = c(UNITID, INSTNM))
note("US PANEL N = ", length(panel), " institutions (of ", nrow(r12), " R1/R2 in HD2024, 2021 Carnegie), ",
     "reporting staff in every year ", min(us_years), "-", max(us_years), ". Dropped ", nrow(dropped), ": ",
     paste0(dropped$INSTNM, collapse = "; "))
# reporting R1/R2 institutions per year, before balancing (for transparency)
n_by_year <- eap |> filter(UNITID %in% r12$UNITID) |> distinct(UNITID, year) |> count(year, name = "n_reporting")
note("US R1/R2 institutions reporting staff, by year (unbalanced): ", paste(n_by_year$year, n_by_year$n_reporting, sep = ":", collapse = ", "))
TAB(r12 |> mutate(in_panel = UNITID %in% panel) |> left_join(miss |> select(UNITID, missing_years), by = "UNITID"),
    "step1b_us_panel_institutions.csv")
TAB(n_by_year |> mutate(n_balanced_panel = length(panel)), "step1b_us_panel_n_by_year.csv")

e <- eap |> filter(UNITID %in% panel) |> summarise(across(c(EAPTOT, EAPFT, EAPPT), sum), .by = c(year, EAPCAT))
s <- sis |> filter(UNITID %in% panel) |> summarise(n = sum(HRTOTLT), .by = c(year, SISCAT))
n <- enr |> filter(UNITID %in% panel) |> summarise(n = sum(EFTOTLT), .by = c(year, EFALEVEL))
E <- function(code, col = "EAPTOT") e |> filter(EAPCAT == code) |> select(year, v = all_of(col))
S <- function(...) s |> filter(SISCAT %in% c(...)) |> summarise(v = sum(n), .by = year)
FTE <- function(code) e |> filter(EAPCAT == code) |> transmute(year, v = EAPFT + f_pt * EAPPT)

us_long <- bind_rows(
  S(101) |> mutate(row = "FT professors"),
  S(102) |> mutate(row = "FT associate professors"),
  S(103) |> mutate(row = "FT assistant professors"),
  S(104, 105) |> mutate(row = "FT instructors + lecturers"),
  S(106, 500) |> mutate(row = "FT no rank / without faculty status"),
  S(1) |> mutate(row = "FT instructional staff, total"),
  S(303) |> mutate(row = "FT tenure-track assistant professors"),
  S(400) |> mutate(row = "FT non-tenure-track (with faculty status)"),
  E(21000, "EAPPT") |> mutate(row = "PT instructional staff"),
  E(21000) |> mutate(row = "All instructional staff"),
  E(21020) |> mutate(row = "Instructional: tenured"),
  E(21030) |> mutate(row = "Instructional: tenure-track"),
  E(21040) |> mutate(row = "Instructional: non-tenure-track"),
  E(22000) |> mutate(row = "Research staff"),
  E(22000, "EAPFT") |> mutate(row = "Research staff, FT"),
  E(22000, "EAPPT") |> mutate(row = "Research staff, PT"),
  E(42000) |> mutate(row = "Graduate assistants, research"),
  E(41000) |> mutate(row = "Graduate assistants, teaching"),
  E(32000) |> mutate(row = "Computer, engineering & science staff"),
  E(10000) |> mutate(row = "All staff excl. graduate assistants*"),
  FTE(21000) |> mutate(row = "Instructional FTE (FT + PT/3)"),
  FTE(22000) |> mutate(row = "Research FTE (FT + PT/3)"),
  n |> filter(EFALEVEL == 21) |> left_join(n |> filter(EFALEVEL == 41), by = "year") |>
    transmute(year, v = n.x + f_pt * n.y, row = "Student FTE (FT + PT/3)"))
us_long <- bind_rows(us_long,
  us_long |> filter(row %in% c("Student FTE (FT + PT/3)", "Instructional FTE (FT + PT/3)")) |>
    pivot_wider(names_from = row, values_from = v) |>
    transmute(year, v = `Student FTE (FT + PT/3)` / `Instructional FTE (FT + PT/3)`, row = "Students per instructional FTE") |>
    filter(!is.na(v)),   # enrolment only extracted for ef_years
  us_long |> filter(row %in% c("FT professors", "FT associate professors")) |>
    summarise(v = sum(v), .by = year) |> mutate(row = "FT professors + associate professors"))

us_table <- us_long |> pivot_wider(names_from = year, values_from = v, names_prefix = "y") |>
  mutate(chg_2023_24 = y2024 - y2023, pct_2023_24 = pct(y2024, y2023),
         pct_2016_24 = pct(y2024, y2016), n_institutions = length(panel))
TAB(us_table, "step1b_us_r1r2_staff.csv")

# Check: reporting-unit breaks. A merger or a change in how a system reports (e.g. branch
# campuses consolidated into one record) shows up as a one-year jump in total staff. Flag
# panel institutions with any year-on-year change > threshold, then recompute the matched
# categories without them; the results are kept only if they barely move.
brk_thr <- 35
brk <- eap |> filter(UNITID %in% panel, EAPCAT == 10000) |> arrange(UNITID, year) |>
  group_by(UNITID) |> mutate(yoy = pct(EAPTOT, lag(EAPTOT))) |>
  summarise(max_abs_yoy = max(abs(yoy), na.rm = TRUE), jump_year = year[which.max(abs(yoy))], .groups = "drop") |>
  filter(max_abs_yoy > brk_thr) |> left_join(inst |> select(UNITID, INSTNM), by = "UNITID")
TAB(brk, "step1b_us_reporting_breaks.csv")
# Per-institution values of the four matched categories (headcounts, as in article Fig 4).
match_inst <- function() {
  e2 <- eap |> filter(UNITID %in% panel) |> summarise(ft = sum(EAPFT), pt = sum(EAPPT), .by = c(UNITID, year, EAPCAT))
  s2 <- sis |> filter(UNITID %in% panel) |> summarise(v = sum(HRTOTLT), .by = c(UNITID, year, SISCAT))
  bind_rows(s2 |> filter(SISCAT == 103) |> transmute(UNITID, year, v, category = "Early/mid academic ranks"),
            s2 |> filter(SISCAT %in% 101:102) |> summarise(v = sum(v), .by = c(UNITID, year)) |> mutate(category = "Senior academic ranks"),
            e2 |> filter(EAPCAT == 22000) |> transmute(UNITID, year, v = ft + pt, category = "Research staff"),   # headcount, as article Fig 4
            e2 |> filter(EAPCAT == 21000) |> transmute(UNITID, year, v = pt, category = "Other / part-time teaching")) |>
    complete(UNITID, year, category, fill = list(v = 0))
}
mi <- match_inst()
# Category-level reporting breaks: staff moved between IPEDS categories (or merged in) show up as a
# one-year jump in that category at one institution. Flag an institution-category series if any
# year-on-year change exceeds BOTH cat_thr_abs people and cat_thr_pct percent (or rises from 0 by
# more than cat_thr_abs). The flag cannot distinguish reclassification from genuine large hiring.
cat_thr_abs <- 100; cat_thr_pct <- 50
cat_flags <- mi |> arrange(UNITID, category, year) |> group_by(UNITID, category) |>
  mutate(d = v - lag(v), r = if_else(lag(v) > 0, 100 * d / lag(v), Inf)) |>
  summarise(flag = any(abs(d) > cat_thr_abs & abs(r) > cat_thr_pct, na.rm = TRUE),
            jump_year = if (any(abs(d) > cat_thr_abs & abs(r) > cat_thr_pct, na.rm = TRUE))
              year[which.max(if_else(abs(d) > cat_thr_abs & abs(r) > cat_thr_pct, abs(d), 0))] else NA_real_,
            .groups = "drop") |>
  filter(flag) |> left_join(inst |> select(UNITID, INSTNM), by = "UNITID") |> select(category, INSTNM, UNITID, jump_year)
TAB(cat_flags |> arrange(category, INSTNM), "step1b_us_category_breaks.csv")
chg <- function(d) d |> summarise(v = sum(v), .by = c(category, year)) |>
  summarise(`2022-23` = pct(v[year == 2023], v[year == 2022]), `2023-24` = pct(v[year == 2024], v[year == 2023]), `2016-24` = pct(v[year == 2024], v[year == 2016]), .by = category)
all_chg  <- chg(mi) |> pivot_longer(-category, names_to = "interval", values_to = "pct_all")
excl_chg <- chg(mi |> anti_join(cat_flags, by = c("UNITID", "category"))) |>
  pivot_longer(-category, names_to = "interval", values_to = "pct_excl_flagged")
sens <- all_chg |> left_join(excl_chg, by = c("category", "interval")) |>
  left_join(cat_flags |> count(category, name = "n_flagged"), by = "category") |>
  mutate(n_flagged = replace_na(n_flagged, 0), n_used_excl = length(panel) - n_flagged,
         difference_pp = pct_all - pct_excl_flagged,
         range = sprintf("%+.1f%% to %+.1f%%", pmin(pct_all, pct_excl_flagged), pmax(pct_all, pct_excl_flagged)),
         sign_robust = sign(pct_all) == sign(pct_excl_flagged))
TAB(sens, "step1b_us_sensitivity_reporting_breaks.csv")
# Yearly series, all institutions vs flagged institution-categories excluded (article Fig S2)
idx <- function(d, version) d |> summarise(v = sum(v), n_inst = n_distinct(UNITID), .by = c(category, year)) |>
  arrange(category, year) |> mutate(pct = pct(v, first(v)), .by = category) |> mutate(version = version)
sens_series <- bind_rows(idx(mi, "All institutions"),
                         idx(mi |> anti_join(cat_flags, by = c("UNITID", "category")), "Flagged institutions excluded")) |>
  mutate(category = factor(category, levels = c("Early/mid academic ranks", "Senior academic ranks", "Research staff", "Other / part-time teaching")))
TAB(sens_series, "step1b_us_sensitivity_series.csv")
note("CHECK category reporting breaks (>", cat_thr_abs, " people and >", cat_thr_pct, "% in one year): flagged ",
     paste0(sens |> distinct(category, n_flagged) |> transmute(s = paste(category, n_flagged)) |> pull(s), collapse = "; "),
     ". Largest effect of excluding them: ", sprintf("%.1f", max(abs(sens$difference_pp))), " percentage points (",
     with(sens[which.max(abs(sens$difference_pp)), ], paste(category, interval)), "). Sign changes: ",
     if (all(sens$sign_robust)) "none" else paste(with(sens[!sens$sign_robust, ], paste(category, interval)), collapse = "; "),
     ". Main results keep all ", length(panel), " institutions; ranges in step1b_us_sensitivity_reporting_breaks.csv.")

# Check 1: full-time instructional staff must agree exactly across EAP and S_IS
d <- E(21000, "EAPFT") |> left_join(S(1), by = "year")
note("CHECK US FT instructional EAP vs S_IS (difference by year): ", paste(d$year, d$v.x - d$v.y, collapse = ", "))
stopifnot(all(d$v.x == d$v.y))

# Check 2: national Fall 2023 totals vs NCES Digest Table 314.10 (50 states + DC)
terr <- cfg$ipeds$territories_excluded_from_national_check
nat <- eap |> filter(year == 2023) |> left_join(inst |> select(UNITID, STABBR), by = "UNITID") |>
  filter(!(STABBR %in% terr)) |> summarise(v = sum(EAPTOT), .by = EAPCAT)
ref <- read_csv("data/manual/nces_digest_314_10_fall2023.csv", show_col_types = FALSE)
val <- tibble(group = ref$group,
              ours = c(nat$v[nat$EAPCAT == 20000], nat$v[nat$EAPCAT == 40000],
                       nat$v[nat$EAPCAT == 10000] - nat$v[nat$EAPCAT == 20000])) |>
  left_join(ref, by = "group") |> mutate(pct_diff = pct(ours, digest_value))
TAB(val, "step1b_validation_vs_nces_digest.csv")
note("CHECK vs NCES Digest 314.10 (Fall 2023, % difference): ",
     paste0(val$group, " ", sprintf("%+.2f%%", val$pct_diff), collapse = "; "))
note("  -> faculty and graduate assistants reconcile; 'other staff' does not (definitional; see README). ",
     "Rows marked * include 'other staff' and should be used with caution.")

# =============================================================================
# STEP 2  BLS Current Employment Statistics (monthly, seasonally adjusted)
# =============================================================================
bls <- read_csv(P("bls_ces_monthly.csv"), show_col_types = FALSE) |> mutate(date = as.Date(date))
nzb <- read_csv(P("nz_bed_filled_jobs.csv"), show_col_types = FALSE) |> mutate(date = as.Date(date)) |>
  filter(date >= floor_date(min(bls$date), "quarter") + months(2))   # NZ quarters from the one containing the first US month
# Trends are measured from the first period shown (US Jan 2019; NZ March 2019 quarter). Each chart also marks
# when that country's cuts began, and the table gives the change from that marker to the latest period.
us_mark <- as.Date(paste0(cfg$bls$baseline_month, "-01"))      # Jan 2025: new US administration, federal cuts begin
nz_mark <- as.Date(cfg$nz_bed$cuts_marker)                       # Sep 2023 quarter: last before new NZ government (27 Nov 2023)
first_last <- function(d, key, val, mark) d |> group_by(across(all_of(key))) |> arrange(date) |>
  summarise(first_period = format(first(date), "%Y-%m"), first = first(.data[[val]]),
            marker_period = format(mark, "%Y-%m"), at_marker = .data[[val]][date == mark],
            latest_period = format(last(date), "%Y-%m"), latest = last(.data[[val]]), .groups = "drop") |>
  mutate(pct_first_to_latest = pct(latest, first), pct_marker_to_latest = pct(latest, at_marker))
bls_tab <- first_last(bls, c("series_id", "label"), "value", us_mark)
TAB(bls_tab, "step2_bls_changes.csv")
nz_tab <- first_last(nzb, c("industry"), "filled_jobs", nz_mark)
TAB(nz_tab, "step2_nz_filled_jobs_changes.csv")
# Scientific R&D services (NAICS 5417) broken down by detailed industry: which parts drove the 2019-2025 rise
# and the change since Jan 2025. Rows: the 5417 total, then 541714, 541715, 541720; nanotechnology (541713) =
# 541710 - 541714 - 541715.
rdd <- read_csv(P("bls_ces_rd_detail.csv"), show_col_types = FALSE) |> mutate(date = as.Date(date))
rdd <- bind_rows(bls |> filter(series_id == "CES6054170001") |> mutate(label = "Scientific R&D services, total (NAICS 5417)"),
                 rdd |> filter(series_id != "CES6054171001"),
                 rdd |> select(series_id, date, value) |> pivot_wider(names_from = series_id, values_from = value) |>
                   transmute(date, value = CES6054171001 - CES6054171401 - CES6054171501, series_id = "derived_541713",
                             label = "Nanotechnology R&D (NAICS 541713, derived)"))
rd_tab <- first_last(rdd, c("series_id", "label"), "value", us_mark) |>
  mutate(rise_to_marker = at_marker - first, change_since_marker = latest - at_marker,
         share_of_total_rise = 100 * rise_to_marker / rise_to_marker[series_id == "CES6054170001"]) |>
  arrange(desc(series_id == "CES6054170001"), desc(rise_to_marker))
TAB(rd_tab, "step2_us_rd_services_detail.csv")
for (i in seq_len(nrow(rd_tab))) note(sprintf("STEP 2 US R&D detail %-62s %s->%s %+.1fk (%+.1f%%, %.0f%% of total rise); since %s %+.1fk (%+.1f%%) to %s",
  rd_tab$label[i], rd_tab$first_period[i], rd_tab$marker_period[i], rd_tab$rise_to_marker[i], 100 * (rd_tab$at_marker[i] / rd_tab$first[i] - 1),
  rd_tab$share_of_total_rise[i], rd_tab$marker_period[i], rd_tab$change_since_marker[i], rd_tab$pct_marker_to_latest[i], rd_tab$latest_period[i]))
for (i in seq_len(nrow(bls_tab))) note(sprintf("STEP 2 US %-55s %s->%s %+.1f%% (since %s: %+.1f%%)", bls_tab$label[i],
  bls_tab$first_period[i], bls_tab$latest_period[i], bls_tab$pct_first_to_latest[i], bls_tab$marker_period[i], bls_tab$pct_marker_to_latest[i]))
for (i in seq_len(nrow(nz_tab))) note(sprintf("STEP 2 NZ %-55s %s->%s %+.1f%% (since %s: %+.1f%%)", nz_tab$industry[i],
  nz_tab$first_period[i], nz_tab$latest_period[i], nz_tab$pct_first_to_latest[i], nz_tab$marker_period[i], nz_tab$pct_marker_to_latest[i]))

# =============================================================================
# STEP 3  Federal science agencies (published figures; not computed here)
# =============================================================================
fed <- read_csv("data/manual/federal_agency_reported.csv", show_col_types = FALSE)
TAB(fed, "step3_federal_agency_reported.csv")

# =============================================================================
# STEP 4  NZ vs US, same interval (2023 -> 2024)
# =============================================================================
nzv <- function(r, m = "FTE") nz_long |> filter(row == r, measure == m, year %in% 2023:2024) |> arrange(year) |> pull(value)
usv <- function(r) us_long |> filter(row == r, year %in% 2023:2024) |> arrange(year) |> pull(v)
cmp <- tribble(
  ~category,                       ~nz_row,                               ~nz_measure, ~us_row,
  "Research staff",                "Research-only staff",                 "FTE", "Research FTE (FT + PT/3)",
  "Senior academic ranks",         "Professors + associate professors",   "FTE", "FT professors",
  "Early/mid academic ranks",      "Senior lecturers + lecturers",        "FTE", "FT assistant professors",
  "Other / part-time teaching",   "Other teaching staff (incl. tutors)", "FTE", "PT instructional staff",
  "All academic / instructional",  "All academic staff",                  "FTE", "Instructional FTE (FT + PT/3)") |>
  rowwise() |>
  mutate(nz_2023 = nzv(nz_row, nz_measure)[1], nz_2024 = nzv(nz_row, nz_measure)[2],
         us_2023 = usv(us_row)[1], us_2024 = usv(us_row)[2]) |> ungroup()
# senior ranks in the US = professors + associate professors
sr <- us_long |> filter(row %in% c("FT professors", "FT associate professors"), year %in% 2023:2024) |> summarise(v = sum(v), .by = year) |> arrange(year)
cmp <- cmp |> mutate(us_row = if_else(category == "Senior academic ranks", "FT professors + FT associate professors", us_row),
                     us_2023 = if_else(category == "Senior academic ranks", sr$v[1], us_2023),
                     us_2024 = if_else(category == "Senior academic ranks", sr$v[2], us_2024),
                     nz_pct = pct(nz_2024, nz_2023), us_pct = pct(us_2024, us_2023))
cmp <- bind_rows(cmp, tibble(category = "Students per academic (level, not %)",
  nz_row = "MoE HNR.11 (EFTS / academic FTE)", us_row = "Student FTE / instructional FTE",
  nz_2023 = nz_ratio$students_per_academic_fte[nz_ratio$year == 2023], nz_2024 = nz_ratio$students_per_academic_fte[nz_ratio$year == 2024],
  us_2023 = usv("Students per instructional FTE")[1], us_2024 = usv("Students per instructional FTE")[2]))
TAB(cmp, "step4_nz_us_comparison_2023_2024.csv")

# =============================================================================
# FIGURES
# =============================================================================
# One mapping drives panels A, B and D: same category names, same colour, same order.
# NZ rows are FTE; US rank rows are full-time headcount (= FTE for full-time staff);
# US research = FTE (FT + PT/3); US part-time teaching = PT headcount (its % change equals
# that of PT/3, because the FTE factor is a constant).
cats <- tribble(
  ~category,                     ~nz_row,                               ~us_row,
  "Early/mid academic ranks",    "Senior lecturers + lecturers",        "FT assistant professors",
  "Senior academic ranks",       "Professors + associate professors",   "FT professors + associate professors",
  "Research staff",              "Research-only staff",                 "Research staff",
  "Other / part-time teaching", "Other teaching staff (incl. tutors)", "PT instructional staff") |>
  mutate(category = factor(category, levels = category))
cat_pal <- setNames(pal, levels(cats$category))
pct_lab <- function(x) sprintf("%+.0f%%", x)

# Figures index each series to the FIRST year shown (common to NZ and US), so 0% = start of the chart.
# Tables give first year (2016) -> latest and the latest year-on-year change.
fig_base <- max(min(nz_long$year), min(us_long$year))
rel <- function(d) d |> filter(year >= fig_base) |> group_by(category) |>
  mutate(pct = 100 * (v / v[year == fig_base] - 1)) |> ungroup()
a_dat <- nz_long |> filter(measure == "FTE") |> inner_join(cats, by = c("row" = "nz_row")) |>
  transmute(category, year, v = value) |> rel()
b_dat <- us_long |> inner_join(cats, by = c("row" = "us_row")) |> transmute(category, year, v) |> rel()
TAB(bind_rows(a_dat |> mutate(country = "NZ"), b_dat |> mutate(country = "US")) |>
      left_join(cats |> select(category, nz_row, us_row), by = "category"),
    "fig_ab_pct_change_since_base.csv")
ylims <- range(c(a_dat$pct, b_dat$pct)); ylims <- c(floor(ylims[1] / 5) * 5, ceiling(ylims[2] / 5) * 5)
xlims <- range(c(a_dat$year, b_dat$year))

panel_ab <- function(d, title, caption) ggplot(d, aes(year, pct, colour = category)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(linewidth = 0.9) + geom_point(size = 1.7) +
  scale_colour_manual(values = cat_pal, name = NULL, drop = FALSE) +
  scale_y_continuous(labels = pct_lab, limits = ylims) +
  scale_x_continuous(breaks = seq(xlims[1], xlims[2], 1), limits = xlims) +
  labs(title = title, x = NULL, y = paste("% change since", fig_base), caption = caption) +
  theme(legend.position = "bottom", legend.direction = "vertical",
        axis.text.x = element_text(angle = 45, hjust = 1))

f1 <- panel_ab(a_dat, paste("NZ universities: staff FTE, change since", fig_base),
  "Source: Ministry of Education, Staffing 2025 (HNR.2); all 8 universities; FTE, annual.\nCells rounded to nearest 5. Research = research-only staff.")
f2 <- panel_ab(b_dat, paste("US R1 + R2 universities: staff, change since", fig_base),
  sprintf("Source: IPEDS EAP / S_IS, 1 Nov each year; N = %d institutions in every year\n(balanced panel). Ranks = full-time staff. 2024 provisional. Some series include\nIPEDS reclassifications: ranges in step1b_us_sensitivity_reporting_breaks.csv.", length(panel)))

# Fig 3: US (monthly, BLS) and NZ (quarterly, Stats NZ) employment, change since the first period shown.
# Colour = kind of employer, matched across countries; NZ industries are broader (see caption).
emp_cols <- c(Universities = "#2a78d6", `Research & technical services` = "#1baf7a", Government = "#eb6834", `All industries` = "grey45")
us3 <- bls |> group_by(series_id) |> arrange(date) |> mutate(pct = pct(value, first(value))) |> ungroup() |>
  mutate(kind = recode(series_id, CES6561130001 = "Universities", CES9092161101 = "Universities",
                       CES6054170001 = "Research & technical services", CES9091000001 = "Government"),
         line = label, country = "United States (monthly, BLS)")
nz3 <- nzb |> group_by(industry) |> arrange(date) |> mutate(pct = pct(filled_jobs, first(filled_jobs))) |> ungroup() |>
  mutate(kind = recode(industry, `Education and Training` = "Universities", `Professional, Scientific and Technical Services` = "Research & technical services",
                       `Public Administration and Safety` = "Government", `Total Industry` = "All industries"),
         line = paste0(industry, " (NZ)"), country = "New Zealand (quarterly, Stats NZ)")
d3 <- bind_rows(us3 |> select(country, date, pct, kind, line), nz3 |> select(country, date, pct, kind, line)) |>
  mutate(country = factor(country, levels = c("New Zealand (quarterly, Stats NZ)", "United States (monthly, BLS)")),   # NZ first (left)
         kind = factor(kind, levels = names(emp_cols)))
marks <- tibble(country = factor(c("United States (monthly, BLS)", "New Zealand (quarterly, Stats NZ)"), levels = levels(d3$country)), date = c(us_mark, nz_mark),
                lab = c("Jan 2025: new administration;\nfederal cuts begin", "Sep 2023 qtr: last before new\ngovernment; 2024 savings"))
# Short-lived jumps, explained (sources in README, "Fig 3 jumps"):
#   US federal Aug 2020: temporary 2020 Census enumerators (BLS, "How did the 2020 Census affect employment?").
#   US federal Oct 2025: deferred-resignation employees leave the payroll on 30 Sep 2025 (BLS TED, 2026).
#   US universities 2020: COVID-19 campus closures and layoffs (BLS CES, private education Apr 2020).
#   NZ public administration Dec 2020 and Dec 2023 quarters: temporary election staff (general elections
#   17 Oct 2020 and 14 Oct 2023; Stats NZ monthly employment indicators, Oct 2023).
gov_pt <- function(d, ctry, dt) d |> filter(country == ctry, kind == "Government", date == as.Date(dt)) |> pull(pct)
notes3 <- tibble(country = factor(c("United States (monthly, BLS)", "United States (monthly, BLS)", "New Zealand (quarterly, Stats NZ)"), levels = levels(d3$country)),
                 date = as.Date(c("2020-08-01", "2025-10-01", "2023-12-01")),
                 y = c(gov_pt(d3, "United States (monthly, BLS)", "2020-08-01"), gov_pt(d3, "United States (monthly, BLS)", "2025-10-01"),
                       gov_pt(d3, "New Zealand (quarterly, Stats NZ)", "2023-12-01")),
                 lab = c("2020 Census\ntemporary staff", "deferred\nresignations\nleave payroll", "election staff\n(2020, 2023)"),
                 hj = c(1.1, 1.08, 1.08), vj = c(0.3, 1.1, -0.3))
uni_low <- d3 |> filter(country == "United States (monthly, BLS)", line == "Private colleges, universities & professional schools") |> slice_min(pct, n = 1)
notes3 <- bind_rows(notes3, tibble(country = uni_low$country, date = uni_low$date, y = uni_low$pct, lab = "COVID-19", hj = -0.15, vj = 0.6))
x_lim <- c(min(d3$date), max(d3$date) + 20)
f3 <- ggplot(d3, aes(date, pct, colour = kind, group = line)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_vline(data = marks, aes(xintercept = date), colour = "grey40", linetype = 2, linewidth = 0.35) +
  geom_label(data = marks, aes(x = date, y = -Inf, label = lab), inherit.aes = FALSE, hjust = 1.02, vjust = -0.3, size = 2.6,
             colour = "grey25", fill = "white", label.size = 0, label.padding = unit(0.1, "lines")) +
  geom_line(aes(linetype = line == "State government education", linewidth = kind == "All industries")) +
  scale_linewidth_manual(values = c(`FALSE` = 0.8, `TRUE` = 1.8), guide = "none") +   # total = thick
  geom_text(data = notes3, aes(x = date, y = y, label = lab, hjust = hj, vjust = vj), inherit.aes = FALSE,
            size = 2.4, colour = "#b4501f", lineheight = 0.9) +
  scale_linetype_manual(values = c(`FALSE` = 1, `TRUE` = 2), guide = "none") +
  scale_colour_manual(values = emp_cols, name = NULL) +
  facet_wrap(~country, ncol = 2) +
  scale_y_continuous(labels = pct_lab) +
  scale_x_date(breaks = seq(as.Date("2019-01-01"), as.Date("2026-01-01"), "1 year"), date_labels = "%Y",
               limits = x_lim, expand = expansion(mult = c(0.01, 0.01))) +
  labs(title = "Employment change since early 2019: New Zealand vs US",
       subtitle = paste0("0% = first period shown (NZ March 2019 quarter; US Jan 2019). Dashed vertical line = when each country's cuts began. Latest: NZ ",
                         format(max(nz3$date), "%b %Y"), " quarter, US ", format(max(us3$date), "%b %Y"), "."),
       x = NULL, y = "% change since first period shown",
       caption = paste0("NZ (Stats NZ Business Employment Data, filled jobs, seasonally adjusted): Universities = Education and Training (all levels, incl. schools);\n",
                        "Research = Professional, Scientific and Technical Services (incl. legal, accounting, engineering); Government = Public Administration and Safety (central and local).\n",
                        "US (BLS Current Employment Statistics, seasonally adjusted; latest 2 months preliminary): Universities = private colleges, universities & professional schools (solid)\n",
                        "and state government education (dashed; mostly public universities); Research = scientific R&D services (private); Government = federal government, all."))+
  theme(legend.position = "top", strip.background = element_blank(), strip.text = element_text(face = "bold"),
        plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0, size = 7.5),
        plot.subtitle = element_text(size = 9), panel.spacing.x = unit(1.5, "lines"))

f4 <- cmp |> filter(!is.na(nz_pct)) |> select(category, NZ = nz_pct, US = us_pct) |>
  pivot_longer(-category, names_to = "country", values_to = "pct") |>
  mutate(category = fct_rev(factor(category, levels = cmp$category)),
         country = factor(country, levels = c("US", "NZ"))) |>   # dodge draws first level at bottom: NZ on top
  ggplot(aes(pct, category, fill = country)) + geom_vline(xintercept = 0, colour = "grey40", linewidth = 0.3) +
  geom_col(position = position_dodge(width = 0.75), width = 0.7, colour = "white", linewidth = 0.5) +
  geom_text(aes(label = sprintf("%+.1f%%", pct), hjust = if_else(pct < 0, 1.1, -0.1)),
            position = position_dodge(width = 0.75), size = 3, colour = "grey15") +
  scale_fill_manual(values = c(NZ = "#2a78d6", US = "#6b6b66"), breaks = c("NZ", "US"), name = NULL) +
  scale_x_continuous(expand = expansion(mult = 0.25), labels = function(x) paste0(x, "%")) +
  labs(title = "Change 2023 to 2024: NZ vs US research universities", x = "% change", y = NULL,
       caption = sprintf("NZ: MoE FTE (annual). US: IPEDS R1 + R2, N = %d (1 Nov snapshot).\nCategory mapping in step4 table.", length(panel))) +
  theme(legend.position = "top", panel.grid.major.y = element_blank(), panel.grid.major.x = element_line(colour = "grey92"))

ggsave("outputs/supporting/figures/fig1_nz_university_fte.png", f1, width = 6.5, height = 5.2, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig2_us_r1r2_staff.png", f2, width = 6.5, height = 5.2, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig3_bls_employment.png", f3, width = 11, height = 5.6, dpi = 300, bg = "white")
ggsave("outputs/supporting/figures/fig4_nz_us_2023_2024.png", f4, width = 7.5, height = 4.5, dpi = 300, bg = "white")
# NZ and US staff panels are reused for article fig 2 (24_article_figures.R)
saveRDS(list(nz_staff = f1, us_staff = f2), "data/processed/ggplot_university_staff_panels.rds")

writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), R.version.string, log_lines),
           "outputs/supporting/validation_report.txt")
message("Done. Tables in outputs/supporting/tables, figures in outputs/supporting/figures.")
