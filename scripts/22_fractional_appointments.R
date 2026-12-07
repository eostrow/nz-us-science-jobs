# Step 11: how common are part-time (fractional) appointments among university and government science staff?
#
# Inputs
#   data/processed/nz_academic_ftpt.csv       MoE HNR.4: academic staff by designation x FT/PT (headcount)
#   data/processed/nz_staff_by_designation.csv MoE HNR.2: headcount and FTE by designation
#   data/processed/nz_staff_group_ftpt.csv    MoE HNR.3: academic / research / other staff x FT/PT (headcount, FTE)
#   data/processed/us_eap_fractional.csv      IPEDS EAP: headcount by occupation x tenure/contract x FT/PT
#   outputs/supporting/tables/step1b_us_panel_institutions.csv  R1/R2 balanced panel (07_staff_analysis.R)
#   data/processed/opm_work_schedule.csv      OPM: work schedule at the six research-performing agencies
#   data/manual/nz_cri_parttime.csv           CRI annual reports: full-time / part-time counts, headcount and FTE
# Outputs
#   outputs/supporting/tables/step11_part_time_by_category.csv   latest year, every category plotted (+ mean FTE, break-even)
#   outputs/supporting/tables/step11_part_time_trend.csv          part-time share by year
#   outputs/supporting/tables/step11_nz_cri_fte_per_person.csv
#   data/processed/ggplot_fractional.rds                NZ and US panels for the article figure (step 10)
#   outputs/supporting/validation_report_fractional.txt
#
# Definitions differ, in a known direction:
#   NZ (MoE): "full-time" = employed full-time for the WHOLE year; "part-time" = everyone else, including staff
#     who were full-time for part of the year (new hires, leavers). The NZ share is therefore an upper bound on
#     fractional appointments. Full-time staff count 1.0 FTE each, so the mean FTE of part-time staff is
#     (total FTE - full-time headcount) / part-time headcount.
#   US (IPEDS EAP): full-time / part-time status as defined by the institution, on 1 November (point in time).
#   US federal (OPM): work schedule on the snapshot date; part-time = part-time, part-time seasonal, job sharer,
#     phased retirement (intermittent staff are counted as not part-time and reported separately).
# Break-even turnover: if part-year staff (hires + leavers, each counted once) were the whole NZ-US gap, the share
#   of a group that must leave each year (with as many hired) is about (NZ share - US share) / 2.
#
# Run from the repository root:  Rscript scripts/22_fractional_appointments.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
P <- function(f) read_csv(file.path("data/processed", f), show_col_types = FALSE)
TAB <- function(d, f) write_csv(d, file.path("outputs/supporting/tables", f))
cfg <- jsonlite::fromJSON("config.json"); fc <- cfg$fractional
NZY <- fc$nz_year; USY <- fc$us_year
theme_set(theme_cowplot(11) + background_grid(major = "x", colour.major = "grey92"))

# ---- NZ universities ---------------------------------------------------------------------------------------
desig <- c("Professors" = "Professors", "Readers/Associate Professors" = "Associate professors",
           "Senior Lecturers" = "Senior lecturers", "Lecturers" = "Lecturers",
           "Other teaching staff (includes tutors)" = "Other teaching staff (incl. tutors)")
ac <- P("nz_academic_ftpt.csv") |> filter(subsector == "Universities", measure == "headcount", designation %in% names(desig)) |>
  select(designation, status, year, value) |> pivot_wider(names_from = status, values_from = value)
fte <- P("nz_staff_by_designation.csv") |> filter(subsector == "Universities", measure == "FTE", designation %in% names(desig),
                                                 broad == "Academic staff") |> select(designation, year, fte = value)
nz_ac <- ac |> left_join(fte, by = c("designation", "year")) |>
  transmute(country = "New Zealand", group = "University academic staff", category = desig[designation], year,
            full_time = `Full-time`, part_time = `Part-time`, total = Total, fte)
sg <- P("nz_staff_group_ftpt.csv") |> filter(staff_group %in% c("Research staff", "Other staff")) |>
  pivot_wider(names_from = c(measure, status), values_from = value)
nz_sg <- sg |> transmute(country = "New Zealand", group = "University research and other staff",
                         category = recode(staff_group, "Research staff" = "Research staff", "Other staff" = "General (non-academic) staff"),
                         year, full_time = `headcount_Full-time`, part_time = `headcount_Part-time`, total = headcount_Total, fte = FTE_Total)
# check: full-time staff count 1.0 FTE each (so mean FTE of part-time staff can be derived)
chk <- sg |> summarise(ok = all(abs(`FTE_Full-time` - `headcount_Full-time`) < 1e-9))
note("CHECK NZ HNR.3 full-time FTE == full-time headcount, every group and year: ", chk$ok); stopifnot(chk$ok)
nz_uni <- bind_rows(nz_ac, nz_sg) |>
  mutate(pt_share = part_time / total, mean_fte_part_time = (fte - full_time) / part_time,
         measure = "Part-time: not full-time for the whole year (MoE)")

# ---- US universities (same R1/R2 panel as Fig 3B) --------------------------------------------------------
panel <- read_csv("outputs/supporting/tables/step1b_us_panel_institutions.csv", show_col_types = FALSE) |> filter(in_panel) |> pull(UNITID)
labs_us <- c(`21020` = "Tenured", `21030` = "Tenure-track",
             `21041` = "Non-tenure-track, multi-year or indefinite contract", `21042` = "Non-tenure-track, annual contract",
             `21043` = "Non-tenure-track, less-than-annual contract", `21050` = "Without faculty status",
             `22000` = "Research staff", `32000` = "Computer, engineering and science staff")
eap <- P("us_eap_fractional.csv") |> filter(UNITID %in% panel) |> mutate(across(c(EAPFT, EAPPT), \(x) replace_na(x, 0)))
note("CHECK US EAP FT + PT == total: ", all(eap$EAPFT + eap$EAPPT == eap$EAPTOT)); stopifnot(all(eap$EAPFT + eap$EAPPT == eap$EAPTOT))
note("US panel: ", length(panel), " R1/R2 institutions; reporting in ", USY, ": ", n_distinct(eap$UNITID[eap$year == USY]))
us_uni <- eap |> filter(as.character(EAPCAT) %in% names(labs_us)) |>
  summarise(full_time = sum(EAPFT), part_time = sum(EAPPT), total = sum(EAPTOT), .by = c(EAPCAT, year)) |>
  transmute(country = "United States",
            group = if_else(EAPCAT < 22000, "University instructional staff", "University research and other staff"),
            category = labs_us[as.character(EAPCAT)], year, full_time, part_time, total,
            pt_share = part_time / total, measure = "Part-time on 1 November (institution's definition; IPEDS)") |>
  arrange(year, match(category, labs_us))
# tenured + tenure-track combined (matched to NZ permanent academic ranks for the break-even calculation)
ttt <- eap |> filter(EAPCAT %in% c(21020, 21030)) |> summarise(pt = sum(EAPPT) / sum(EAPTOT), .by = year)

# ---- government research organisations ---------------------------------------------------------------------
ws <- P("opm_work_schedule.csv")
us_gov <- ws |> mutate(pt = work_schedule %in% fc$opm_part_time_codes, int = str_starts(work_schedule, "INTERMITTENT"),
                       stem = stem_occupation == "STEM OCCUPATIONS") |>
  (\(d) bind_rows(d |> mutate(category = "Six research agencies, all staff"),
                  d |> filter(stem) |> mutate(category = "Six research agencies, STEM occupations")))() |>
  summarise(part_time = sum(headcount[pt]), intermittent = sum(headcount[int]), total = sum(headcount), .by = c(snapshot, category)) |>
  mutate(country = "United States", group = "Government research organisations", full_time = total - part_time,
         pt_share = part_time / total, intermittent_share = intermittent / total,
         date = map_chr(snapshot, \(s) paste(cfg$opm$snapshots[[s]][1:2], collapse = "-")),
         measure = "Part-time work schedule on the snapshot date (OPM)")
by_agency <- ws |> filter(snapshot == "before") |> summarise(pt = sum(headcount[work_schedule %in% fc$opm_part_time_codes]) / sum(headcount), .by = unit)
note("US research agencies, part-time share Dec 2024, by agency: ", paste(sprintf("%s %.1f%%", by_agency$unit, 100 * by_agency$pt), collapse = "; "))

cri <- read_csv("data/manual/nz_cri_parttime.csv", show_col_types = FALSE)
# counts where the report gives them, otherwise the part-time percentage it states (ESR 2023, Plant & Food 2023)
nz_gov <- cri |> filter(!is.na(part_time) | !is.na(part_time_share_reported)) |>
  transmute(country = "New Zealand", group = "Government research organisations", entity,
            category = paste0(entity, ", ", format(date, "%b %Y")), date = as.character(date), full_time, part_time, total = headcount,
            pt_share = coalesce(part_time / headcount, part_time_share_reported), measure = "Part-time on 30 June (annual report)")
cri_fte <- cri |> filter(!is.na(fte)) |> transmute(entity, date, population, headcount, fte, fte_per_person = fte / headcount, page, source_url)
TAB(cri_fte, "step11_nz_cri_fte_per_person.csv")
note("NZ CRI FTE per person: ", paste(sprintf("%s %s %.2f", cri_fte$entity, cri_fte$date, cri_fte$fte_per_person), collapse = "; "))

# ---- tables ------------------------------------------------------------------------------------------------
trend <- bind_rows(nz_uni |> select(country, group, category, year, part_time, total, pt_share),
                   us_uni |> select(country, group, category, year, part_time, total, pt_share))
TAB(trend, "step11_part_time_trend.csv")
latest <- bind_rows(nz_uni |> filter(year == NZY) |> mutate(date = as.character(year)),
                    us_uni |> filter(year == USY) |> mutate(date = paste0(year, "-11-01")),
                    nz_gov |> filter(date == max(date), .by = entity) |> select(-entity),
                    us_gov |> filter(snapshot == "before") |> select(-snapshot, -intermittent)) |>
  mutate(us_match = case_when(category %in% c("Professors", "Associate professors", "Senior lecturers", "Lecturers") ~ ttt$pt[ttt$year == USY],
                              category == "Research staff" & country == "New Zealand" ~ us_uni$pt_share[us_uni$year == USY & us_uni$category == "Research staff"]),
         breakeven_annual_turnover = if_else(is.na(us_match), NA_real_, (pt_share - us_match) / 2)) |>
  select(country, group, category, date, full_time, part_time, total, pt_share, mean_fte_part_time, fte,
         us_match, breakeven_annual_turnover, intermittent_share, measure)
TAB(latest, "step11_part_time_by_category.csv")
for (i in seq_len(nrow(latest))) with(latest[i, ], note(sprintf("%-14s %-38s %-55s %5.1f%%%s%s", country, group, category, 100 * pt_share,
  if (!is.na(mean_fte_part_time)) sprintf("  mean FTE of part-time %.2f", mean_fte_part_time) else "",
  if (!is.na(breakeven_annual_turnover)) sprintf("  break-even turnover %.0f%%/yr", 100 * breakeven_annual_turnover) else "")))
note("US tenured + tenure-track part-time share, ", USY, ": ", sprintf("%.1f%%", 100 * ttt$pt[ttt$year == USY]))
note("NZ university academic part-time share, ", NZY, ": ", sprintf("%.1f%%", 100 * with(P("nz_staff_group_ftpt.csv") |>
  filter(staff_group == "Academic staff", measure == "headcount", year == NZY), value[status == "Part-time"] / value[status == "Total"])))

# ---- article tables S6-S8: headcount, full-time and weighted full-time shares --------------------------------
ART <- function(d, f) write_csv(d, file.path("outputs/article/tables", f))
row_sum <- function(d, label) d |> summarise(category = label, total = sum(total), full_time = sum(full_time),
                                              fte = if (all(c("fte") %in% names(d))) sum(fte) else NA_real_)
fmt_tab <- function(d, grand) d |> mutate(pct_full_time = round(100 * full_time / total, 1),
                                          pct_of_all = round(100 * total / grand, 1))
# S6: US instructional staff, grouped by tenure status / contract length
us_ins <- latest |> filter(country == "United States", group == "University instructional staff") |> select(category, total, full_time)
s6grp <- list("Tenured or tenure-track" = c("Tenured", "Tenure-track"),
              "Not on tenure track, annual contract or longer" = c("Non-tenure-track, multi-year or indefinite contract", "Non-tenure-track, annual contract"),
              "Not on tenure track, less-than-annual contract, or without faculty status" = c("Non-tenure-track, less-than-annual contract", "Without faculty status"))
s6 <- imap(s6grp, \(cats, lab) bind_rows(us_ins |> filter(category %in% cats) |> mutate(row_type = "category"),
                                           us_ins |> filter(category %in% cats) |> row_sum(paste("Subtotal:", lab)) |> select(-fte) |> mutate(row_type = "subtotal"))) |>
  list_rbind() |> bind_rows(us_ins |> row_sum("All instructional staff") |> select(-fte) |> mutate(row_type = "total")) |>
  fmt_tab(sum(us_ins$total)) |> select(row_type, category, total, full_time, pct_full_time, pct_of_all)
ART(s6, "TableS5_us_instructional_staff_full_time.csv")
# S7: NZ university staff by designation
nz_cat <- latest |> filter(country == "New Zealand", str_starts(group, "University")) |> select(group, category, total, full_time, fte)
aca <- nz_cat |> filter(group == "University academic staff")
s7 <- bind_rows(aca |> mutate(row_type = "category"), aca |> row_sum("Subtotal: Academic staff") |> mutate(row_type = "subtotal"),
                nz_cat |> filter(group != "University academic staff") |> mutate(row_type = "category"),
                nz_cat |> row_sum("All university staff") |> mutate(row_type = "total")) |>
  fmt_tab(sum(nz_cat$total)) |>
  mutate(mean_fte_not_full_time = round((fte - full_time) / (total - full_time), 2)) |>
  select(row_type, category, total, full_time, pct_full_time, pct_of_all, mean_fte_not_full_time)
ART(s7, "TableS6_nz_university_staff_full_time.csv")
# S8: weighted (headcount) full-time share, NZ vs US, closest equivalent categories
# full-time count estimated from the reported part-time % where a report gives no counts (ESR, Plant & Food Research)
w <- function(ctry, cats) latest |> filter(country == ctry, category %in% cats) |>
  summarise(n = sum(total), ft = sum(coalesce(full_time, total * (1 - pt_share))), pct = round(100 * ft / n, 1))
ntt <- c("Non-tenure-track, multi-year or indefinite contract", "Non-tenure-track, annual contract", "Non-tenure-track, less-than-annual contract", "Without faculty status")
pairs <- tribble(~comparison, ~nz_categories, ~us_categories, ~nz, ~us,
  "Senior academic staff", "Professors, associate professors, senior lecturers", "Tenured faculty",
    c("Professors", "Associate professors", "Senior lecturers"), "Tenured",
  "Entry-level academic staff", "Lecturers", "Tenure-track faculty", "Lecturers", "Tenure-track",
  "Professors to lecturers", "Professors, associate professors, senior lecturers, lecturers", "Tenured and tenure-track faculty",
    c("Professors", "Associate professors", "Senior lecturers", "Lecturers"), c("Tenured", "Tenure-track"),
  "Other teaching staff", "Other teaching staff (incl. tutors)", "Not on tenure track (all contract lengths) and without faculty status",
    "Other teaching staff (incl. tutors)", ntt,
  "All academic / instructional staff", "All academic staff", "All instructional staff",
    aca$category, us_ins$category,
  "Research-only staff", "Research staff", "Research staff", "Research staff", "Research staff",
  "Government research organisations", "GNS Science (June 2025), ESR (June 2023), Plant & Food Research (June 2023)",
    "Six research agencies, all staff, December 2024",
    c("GNS Science, Jun 2025", "ESR, Jun 2023", "Plant & Food Research, Jun 2023"), "Six research agencies, all staff")
s8 <- pairs |> mutate(n_nz = map_dbl(nz, \(x) w("New Zealand", x)$n), pct_full_time_nz = map_dbl(nz, \(x) w("New Zealand", x)$pct),
                      n_us = map_dbl(us, \(x) w("United States", x)$n), pct_full_time_us = map_dbl(us, \(x) w("United States", x)$pct)) |>
  select(comparison, nz_categories, n_nz, pct_full_time_nz, us_categories, n_us, pct_full_time_us)
ART(s8, "TableS7_full_time_nz_vs_us.csv")
# Fig 5 data (formerly Table 2): four comparable staff groups from Table S7
t2 <- s8 |> filter(comparison %in% c("Professors to lecturers", "Other teaching staff", "Research-only staff", "Government research organisations")) |>
  mutate(staff_group = recode(comparison, "Professors to lecturers" = "Academic staff, lecturer to professor"),
         nz_categories = recode(nz_categories, "Professors, associate professors, senior lecturers, lecturers" = "Professors, associate professors, senior lecturers, lecturers",
                                "Other teaching staff (incl. tutors)" = "Tutors, teaching fellows and other teaching staff"),
         us_categories = recode(us_categories, "Not on tenure track (all contract lengths) and without faculty status" = "Faculty not on the tenure track, and instructors without faculty status",
                                "Six research agencies, all staff, December 2024" = "ARS, USGS, NOAA, NIST, NIH and CDC")) |>
  select(staff_group, nz_categories, n_nz, pct_full_time_nz, us_categories, n_us, pct_full_time_us)
# Table 2 removed from the manuscript; Fig 5 shows the same data
TAB(t2, "step11_fig5_full_time_comparison.csv")
note("Table S7 (headcount-weighted % full-time, NZ vs US): ", paste(sprintf("%s %.1f vs %.1f", s8$comparison, s8$pct_full_time_nz, s8$pct_full_time_us), collapse = "; "))

# ---- figure panels (assembled in 24_article_figures.R) -----------------------------------------------------
grp_lv <- c("University academic staff", "University instructional staff", "University research and other staff",
            "Government research organisations")
bars <- function(d, fill) {
  # full-time share = full-time / total headcount (as in Tables S5-S7); reported part-time % where counts are not given
  d <- d |> mutate(group = factor(group, grp_lv), category = fct_rev(fct_inorder(category)),
                   ft_pct = 100 * coalesce(full_time / total, 1 - pt_share))
  ggplot(d, aes(ft_pct, category)) +
    geom_col(fill = fill, width = 0.7) +
    geom_text(aes(label = sprintf("%.0f%%", ft_pct)), hjust = -0.15, size = 3.3) +
    facet_grid(group ~ ., scales = "free_y", space = "free_y", labeller = label_wrap_gen(15)) +
    scale_x_continuous(limits = c(0, 100), breaks = seq(0, 100, 20), labels = \(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.09))) +
    labs(x = "Staff employed full-time", y = NULL) +
    theme(strip.text.y = element_text(angle = 0, hjust = 0, face = "bold", size = 9.5), strip.clip = "off",
          strip.background = element_blank(), panel.spacing.y = unit(10, "pt"), axis.ticks.y = element_blank(),
          plot.margin = margin(6, 14, 5, 30))
}
nz_plot <- latest |> filter(country == "New Zealand") |> mutate(category = recode(category, "General (non-academic) staff" = "General staff"))
us_plot <- latest |> filter(country == "United States") |>
  mutate(category = recode(category, "Non-tenure-track, multi-year or indefinite contract" = "NTT: multi-year or indefinite",
                           "Non-tenure-track, annual contract" = "NTT: annual contract",
                           "Non-tenure-track, less-than-annual contract" = "NTT: less than annual",
                           "Computer, engineering and science staff" = "Computer, engineering, science",
                           "Six research agencies, all staff" = "Six agencies: all staff",
                           "Six research agencies, STEM occupations" = "Six agencies: STEM occupations"))
pA <- bars(nz_plot, "#2a78d6"); pB <- bars(us_plot, "#6b6b66")
saveRDS(list(nz = pA, us = pB, n_rows = c(nz = nrow(nz_plot), us = nrow(us_plot)), n_groups = c(nz = 3, us = 3)),
        "data/processed/ggplot_fractional.rds")

writeLines(log_lines, "outputs/supporting/validation_report_fractional.txt")
