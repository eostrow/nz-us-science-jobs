# Step 3c: where New Zealand's public science workforce stands now vs before the 2024 savings programme.
#
# Inputs
#   data/raw/nzpsc/Five-year-trend.csv          PSC quarterly FTE by department (30 Jun 2023 .. latest quarter)
#   data/raw/nzpsc/Data-Drilldownin-3.csv       PSC annual (30 June) headcount, FTE, redundancies by department
#   data/raw/nzpsc/Crown-entity-FTE-changes-v3.csv  PSC Crown entity FTE (Callaghan Innovation latest quarter)
#   data/manual/nz_cri_staff.csv                CRI staff numbers transcribed from annual reports (measures differ)
#   data/processed/nz_rd_personnel.csv          Stats NZ R&D survey tables 11-12 (scripts/06_extract_funding.py)
# Outputs
#   outputs/supporting/tables/step3c_nz_departments.csv, step3c_nz_cri.csv, step3c_nz_rd_personnel.csv
#   outputs/supporting/figures/fig3c_nz_science_workforce.png
#   outputs/supporting/validation_report_nz_workforce.txt
#
# "Before" = 30 June 2023 (before the November 2023 election and the 2024 savings targets).
# All counts are NET: positions disestablished and staff later rehired both net out.
#
# Run from the repository root:  Rscript scripts/11_nz_workforce_analysis.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
pct <- function(new, old) 100 * (new / old - 1)
R <- "data/raw/nzpsc/"

depts <- c("Ministry of Business, Innovation and Employment" = "MBIE (science funder and policy)",
           "Ministry for Primary Industries" = "MPI", "Department of Conservation" = "DOC",
           "Ministry for the Environment" = "Ministry for the Environment", "Statistics New Zealand" = "Stats NZ",
           "Public Service" = "Whole public service")

# ---- departments: FTE (quarterly) ----------------------------------------------------------------
fy <- read_csv(paste0(R, "Five-year-trend.csv"), show_col_types = FALSE) |>
  mutate(date = dmy(SurveyDate)) |> filter(`Org Name` %in% names(depts))
latest <- max(fy$date)
ps_tot <- read_csv(paste0(R, "Departmental-FTE-changes-v2.csv"), show_col_types = FALSE) |>
  filter(Agency == "TOTAL - Public Service")
fte <- fy |> filter(date %in% c(dmy("30/06/2023"), dmy("30/06/2025"), latest)) |>
  transmute(org = depts[`Org Name`], date, FTE = FTEs) |>
  pivot_wider(names_from = date, values_from = FTE)
names(fte) <- c("org", "fte_jun2023", "fte_jun2025", "fte_latest")[seq_along(fte)]
# headcount and redundancies (annual, 30 June)
dd <- read_csv(paste0(R, "Data-Drilldownin-3.csv"), show_col_types = FALSE)
dd_nm <- c(MBIE = "MBIE (science funder and policy)", MPI = "MPI", DOC = "DOC", MFE = "Ministry for the Environment", SNZ = "Stats NZ")
hc <- dd |> filter(`Org Acronym` %in% names(dd_nm), Year %in% 2023:2025) |>
  transmute(org = dd_nm[`Org Acronym`], Year, Headcount, red = `Number Redundancies`) |>
  summarise(headcount_jun2023 = Headcount[Year == 2023], headcount_jun2025 = Headcount[Year == 2025],
            redundancies_2024_2025 = sum(red[Year %in% 2024:2025], na.rm = TRUE), .by = org)
dep <- fte |> left_join(hc, by = "org") |>
  mutate(fte_pct_to_jun2025 = round(pct(fte_jun2025, fte_jun2023), 1),
         fte_pct_to_latest = round(pct(fte_latest, fte_jun2023), 1),
         headcount_pct = round(pct(headcount_jun2025, headcount_jun2023), 1), latest_date = latest)
write_csv(dep, "outputs/supporting/tables/step3c_nz_departments.csv")
note("PSC departments, FTE 30 Jun 2023 -> ", format(latest), ":")
for (i in seq_len(nrow(dep))) note(sprintf("  %-34s %8.0f -> %8.0f (%+.1f%%); to Jun 2025 %+.1f%%", dep$org[i],
                                           dep$fte_jun2023[i], dep$fte_latest[i], dep$fte_pct_to_latest[i], dep$fte_pct_to_jun2025[i]))
chk <- dep |> filter(org == "Whole public service")
note(sprintf("CHECK N1 PSC total FTE (Five-year-trend) Jun 2025 %.1f vs Departmental-FTE-changes %.1f; latest %.1f vs %.1f",
             chk$fte_jun2025, ps_tot$`FTEs as at 30 June 2025`, chk$fte_latest, ps_tot$`FTEs as at 31 March 2026`))

# ---- Crown research institutes (annual reports) --------------------------------------------------
cri <- read_csv("data/manual/nz_cri_staff.csv", show_col_types = FALSE) |>
  mutate(change = after - before, pct_change = round(pct(after, before), 1))
ce <- read_csv(paste0(R, "Crown-entity-FTE-changes-v3.csv"), show_col_types = FALSE) |> filter(`Org Name` == "Callaghan Innovation")
cri <- cri |> mutate(latest_psc_fte = if_else(entity == "Callaghan Innovation", as.numeric(ce$`FTEs as at 31 March 2026`), NA_real_))
write_csv(cri, "outputs/supporting/tables/step3c_nz_cri.csv")
note("CRIs (annual reports; measures differ by institute, see nz_cri_staff.csv):")
for (i in which(!is.na(cri$before))) note(sprintf("  %-34s %-45s %s %6.0f -> %s %6.0f (%+.1f%%)", cri$entity[i], cri$measure[i],
                                                  cri$before_period[i], cri$before[i], cri$after_period[i], cri$after[i], cri$pct_change[i]))
note(sprintf("  Callaghan Innovation PSC FTE at 31 Mar 2026: %.1f (%+.1f%% vs FY2023 annual report)", ce$`FTEs as at 31 March 2026`,
             pct(ce$`FTEs as at 31 March 2026`, cri$before[cri$entity == "Callaghan Innovation"])))

# ---- Stats NZ R&D personnel, government sector ----------------------------------------------------
rdp <- read_csv("data/processed/nz_rd_personnel.csv", show_col_types = FALSE) |>
  filter(str_starts(sector, "Government"), item %in% c("Total researcher", "Technician", "Support staff", "Total government sector"),
         year %in% c(2022, 2024)) |>
  select(measure, item, year, value) |> pivot_wider(names_from = year, values_from = value, names_prefix = "y") |>
  mutate(pct_change = round(pct(y2024, y2022), 1))
write_csv(rdp, "outputs/supporting/tables/step3c_nz_rd_personnel.csv")
note("Stats NZ R&D personnel, government sector (survey years 2022 -> 2024, rounded to 2 significant figures):")
for (i in seq_len(nrow(rdp))) note(sprintf("  %-9s %-24s %6.0f -> %6.0f (%+.1f%%)", rdp$measure[i], rdp$item[i], rdp$y2022[i], rdp$y2024[i], rdp$pct_change[i]))
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_nz_workforce.txt")

source("scripts/fig_helpers.R")
XLIM_NZ <- c(-62, 14)   # same scale as fig3b; extends right of zero because DOC grew
# ---- figure: every panel states its own start and end date -----------------------------------------
g_dep <- paste0("Government departments\n(PSC, FTE)\n30 Jun 2023 to ", format(latest, "%d %b %Y"))
g_cri <- "Crown research institutes\n(annual reports)\n30 Jun 2023 to 30 Jun 2025\n= BEFORE the July 2025 merger;\nexcludes post-merger cuts"
g_rd  <- "R&D survey, govt sector\n(Stats NZ, FTE)\nsurvey years 2022 to 2024\n(financial years ending\nby June 2024)"
fd <- bind_rows(
  dep |> transmute(unit = org, group = g_dep, pct = fte_pct_to_latest),
  cri |> filter(!is.na(before)) |>
    transmute(unit = paste0(entity, if_else(entity == "AgResearch", " (from Jun 2022)", ""), if_else(comparable == "yes", "", " *")),
              group = g_cri, pct = pct_change),
  rdp |> filter(measure == "FTE", item %in% c("Total government sector", "Total researcher")) |>
    transmute(unit = recode(item, `Total government sector` = "All government R&D personnel", `Total researcher` = "Government R&D researchers"),
              group = g_rd, pct = pct_change)) |>
  mutate(unit = recode(unit, `Whole public service` = "Whole public service (total)", `All government R&D personnel` = "All government R&D personnel (total)"),
         is_total = str_detect(unit, "\\(total\\)"),
         group = factor(group, levels = c(g_dep, g_cri, g_rd)),
         unit = fct_reorder(unit, pct - if_else(is_total, 1000, 0), .desc = TRUE))   # totals on top of each panel
f <- ggplot(fd, aes(pct, unit, colour = group)) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = pct, yend = unit, linewidth = is_total)) + geom_point(aes(size = is_total)) +
  geom_text(data = \(x) filter(x, is_total), aes(label = sprintf("%+.1f%%", pct)), hjust = if_else(filter(fd, is_total)$pct < 0, 1.3, -0.3), size = 2.9, show.legend = FALSE) +
  scale_linewidth_manual(values = c(`FALSE` = 0.6, `TRUE` = 1.6), guide = "none") +
  scale_size_manual(values = c(`FALSE` = 2.6, `TRUE` = 3.6), guide = "none") +
  facet_grid(group ~ ., scales = "free_y", space = "free_y") +
  # Colours match fig3b only where the measure matches: blue = all staff (as fig3b "All staff").
  # The R&D survey has no US counterpart, so it gets grey, a colour fig3b does not use.
  scale_colour_manual(values = setNames(c("#2a78d6", "#2a78d6", "#8c8c8c"), c(g_dep, g_cri, g_rd)), guide = "none") +
  scale_x_continuous(labels = \(x) sprintf("%+.0f%%", x), breaks = X_BREAKS, limits = XLIM_NZ, expand = c(0, 0)) +
  labs(title = "New Zealand public science workforce, change since mid-2023",
       subtitle = paste0("Latest official counts. End dates differ by source (right). The CRI panel ends 30 June 2025, so it does NOT include\n",
                         "cuts after the July 2025 merger (e.g. Bioeconomy Science Institute: 152 roles at set-up, 134 more announced Feb 2026)."),
       x = "% change in staff (net of rehiring)", y = NULL,
       caption = "Thick lines = totals. Blue = all staff, as in the US figure's \"All staff\" panel. Grey = R&D survey estimates (whole government sector,\nincl. technicians and support staff); no US equivalent. NZ publishes no agency-level counts of STEM occupations\nor doctorate holders, so the US orange and green measures have no NZ counterpart.\n* staff measure differs from other CRIs (headcount incl. contractors/associates/subsidiaries); compare % change only.\nSources: Te Kawa Mataaho Public Service Commission; CRI annual reports (data/manual/nz_cri_staff.csv); Stats NZ R&D survey 2024, table 12.") +
  theme_cowplot(10) + background_grid(major = "x", colour.major = "grey92") +
  theme(strip.text.y = element_text(angle = 0, hjust = 0), strip.background = element_blank(),
        plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0),
        plot.subtitle = element_text(size = 9.5))
stopifnot(all(between(fd$pct, XLIM_NZ[1], XLIM_NZ[2])))
saveRDS(list(fig = f, fd = fd, g_rd = g_rd), "data/processed/ggplot_nz_workforce.rds")
sz <- save_fixed(f, "outputs/supporting/figures/fig3c_nz_science_workforce.png", XLIM_NZ,
                 rows = as.integer(table(droplevels(fd$group))[levels(fd$group)]))
message(sprintf("fig3c: %.1f x %.1f in", sz[1], sz[2]))
message("Done (NZ workforce).")
