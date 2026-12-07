# Step 3b: where the US federal science workforce stands now vs before 2025 (OPM data). All statistics here.
#
# Input : data/processed/opm_workforce_counts.csv (scripts/08_extract_opm.py)
# Output: outputs/supporting/tables/step3b_opm_science_agencies.csv   headcount before/now by agency, all staff,
#                                                          STEM occupations, health occupations, doctorates
#         outputs/supporting/figures/fig3b_opm_science_agencies.png
#         outputs/supporting/validation_report_opm.txt
#
# "Before" = 31 Dec 2024 snapshot; "now" = latest snapshot (config: opm.snapshots). Both are NET headcounts:
# anyone fired and later reinstated is counted as employed; anyone on deferred resignation had left the
# rolls by 30 Sep 2025. STEM occupations = OPM's stem_occupation_type Science + Engineering + Technology +
# Mathematics; health occupations counted separately. Doctorates = education_level_bracket "DOCTORATE DEGREE".
#
# Run from the repository root:  Rscript scripts/09_opm_analysis.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot); library(jsonlite) })
cfg <- fromJSON("config.json")$opm
units <- unlist(cfg$science_units)
d <- read_csv("data/processed/opm_workforce_counts.csv", show_col_types = FALSE) |> filter(snapshot %in% c("before", "now"))
snap <- map_chr(cfg$snapshots[c("before", "now")], \(x) paste0(x[1], "-", x[2]))
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }

unit_of <- function(code, dept) {
  u <- units[code]
  u[is.na(u) & str_starts(code, "NN")] <- units["NN*"]
  u
}
d <- d |> mutate(unit = unit_of(agency_subelement_code, department),
                 stem = stem_occupation_type %in% c("SCIENCE OCCUPATIONS", "ENGINEERING OCCUPATIONS",
                                                    "TECHNOLOGY OCCUPATIONS", "MATHEMATICS OCCUPATIONS"),
                 health = stem_occupation_type == "HEALTH OCCUPATIONS",
                 phd = education_level_bracket == "DOCTORATE DEGREE")

summ <- function(x) x |> summarise(all_staff = sum(headcount), stem_occupations = sum(headcount[stem]),
                                   health_occupations = sum(headcount[health]), doctorates = sum(headcount[phd]),
                                   .by = c(unit, snapshot))
sci <- d |> filter(!is.na(unit)) |> summ()
tot <- bind_rows(d |> mutate(unit = "All federal civilian staff") |> summ(),
                 d |> filter(!is.na(unit)) |> mutate(unit = "Science agencies listed (total)") |> summ())
tab <- bind_rows(tot, sci) |>
  pivot_longer(c(all_staff, stem_occupations, health_occupations, doctorates), names_to = "measure", values_to = "n") |>
  pivot_wider(names_from = snapshot, values_from = n) |>
  mutate(change = now - before, pct_change = round(100 * (now / before - 1), 1),
         before_date = snap["before"], now_date = snap["now"])
write_csv(tab, "outputs/supporting/tables/step3b_opm_science_agencies.csv")

# ---- checks ----------------------------------------------------------------------------------------
tb <- tab |> filter(unit == "All federal civilian staff", measure == "all_staff")
note("OPM snapshots: before ", snap["before"], ", now ", snap["now"])
note(sprintf("All federal civilian staff: %s -> %s (%+.1f%%)", format(tb$before, big.mark = ","),
             format(tb$now, big.mark = ","), tb$pct_change))
note("CHECK O1 (information): OPM FedScope Sep 2024 = 2,313,216 (Eos/AGU); our Dec 2024 = ",
     format(tb$before, big.mark = ","), sprintf(" (%+.2f%%)", 100 * (tb$before / 2313216 - 1)))
note("CHECK O2 (information): BLS CES federal excl. USPS Aug 2026 = 2,072.8k (seasonally adjusted, different scope)")
for (k in c("NSF", "NIH")) {
  r <- tab |> filter(unit == k, measure == "all_staff")
  note(sprintf("  %s: %d -> %d (%+.1f%%)", k, r$before, r$now, r$pct_change))
}
# Interior moved support staff from bureaus into the Office of the Secretary in 2025-26, so bureau totals
# (USGS) overstate losses of bureau work; STEM-occupation counts are less affected.
ios <- d |> filter(agency_subelement_code == "IN01") |> summarise(n = sum(headcount), .by = snapshot)
note(sprintf("CAVEAT Interior Office of the Secretary: %d -> %d staff (consolidation of bureau support functions); compare USGS on STEM occupations",
             ios$n[ios$snapshot == "before"], ios$n[ios$snapshot == "now"]))
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_opm.txt")

# ---- figure: % change, all staff vs STEM occupations vs doctorates ------------------------------------
lv <- tab |> filter(measure == "all_staff", unit %in% units) |> arrange(pct_change) |> pull(unit)
tot_lab <- c(`All federal civilian staff` = "All federal government (total)", `Science agencies listed (total)` = "12 science agencies (total)")
fd <- tab |> filter(unit %in% c(units, names(tot_lab)), measure %in% c("all_staff", "stem_occupations", "doctorates")) |>
  mutate(is_total = unit %in% names(tot_lab),
         unit = if_else(is_total, tot_lab[unit], unit),
         unit = factor(unit, levels = rev(c(tot_lab, lv))),
         measure = recode(measure, all_staff = "All staff", stem_occupations = "STEM occupations",
                          doctorates = "Doctorate holders"),
         measure = factor(measure, levels = c("All staff", "STEM occupations", "Doctorate holders")))
source("scripts/fig_helpers.R")
XLIM_US <- c(-62, 4)
stopifnot(all(between(fd$pct_change, XLIM_US[1], XLIM_US[2])))
# One panel per measure (same agency order in each), lollipops from zero: same style as fig3c.
f <- ggplot(fd, aes(pct_change, unit, colour = measure)) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = pct_change, yend = unit, linewidth = is_total)) + geom_point(aes(size = is_total)) +
  geom_text(data = \(x) filter(x, is_total), aes(label = sprintf("%+.1f%%", pct_change)), hjust = 1.25, size = 2.9, show.legend = FALSE) +
  scale_linewidth_manual(values = c(`FALSE` = 0.6, `TRUE` = 1.6), guide = "none") +
  scale_size_manual(values = c(`FALSE` = 2.4, `TRUE` = 3.6), guide = "none") +
  facet_grid(. ~ measure) +
  scale_colour_manual(values = c(`All staff` = "#2a78d6", `STEM occupations` = "#eb6834", `Doctorate holders` = "#1baf7a"), guide = "none") +
  scale_x_continuous(labels = \(x) sprintf("%+.0f%%", x), breaks = X_BREAKS, limits = XLIM_US, expand = c(0, 0)) +
  labs(title = "US federal science workforce, change since December 2024",
       subtitle = paste0("Net headcount (reinstated staff count as employed), 31 Dec 2024 to 31 ",
                         format(as.Date(paste0(snap["now"], "-01")), "%b %Y"), ". Agencies ordered by change in all staff."),
       x = "% change in headcount", y = NULL,
       caption = "Totals (top two rows, thick lines): all federal civilian staff, and the 12 science agencies combined. The STEM panel's top row is every STEM-occupation employee across the whole federal government.\nSTEM occupations = OPM science, engineering, technology and mathematics occupation groups. Doctorate holders = highest degree a doctorate.\nSource: OPM Federal Workforce Data (EHRI status snapshots, data.opm.gov).") +
  theme_cowplot(10) + background_grid(major = "x", colour.major = "grey92") +
  theme(strip.background = element_blank(), strip.text = element_text(face = "bold"),
        plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0),
        panel.spacing.x = unit(1.2, "lines"))
saveRDS(list(fig = f, fd = fd), "data/processed/ggplot_us_workforce.rds")
sz <- save_fixed(f, "outputs/supporting/figures/fig3b_opm_science_agencies.png", XLIM_US, rows = nlevels(fd$unit))
message(sprintf("fig3b: %.1f x %.1f in", sz[1], sz[2]))
message("Done (OPM).")
