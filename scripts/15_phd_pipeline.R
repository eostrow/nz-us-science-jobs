# Step 1c: PhD pipeline, US vs NZ, domestic vs international. All statistics here.
#
# Inputs : data/processed/phd_students.csv (scripts/14_extract_phd.py)
#          data/manual/us_phd_recent_indicators.csv (fall 2025 / fall 2026 indicators, transcribed with sources)
# Outputs: outputs/supporting/tables/step1c_phd_students.csv, outputs/supporting/figures/fig1c_phd_pipeline.png,
#          data/processed/ggplot_phd_panels.rds (NZ and US panels for article fig 3; was part of fig_combined: C NZ PhD, D US PhD),
#          outputs/supporting/validation_report_phd.txt
# Measures differ: US = science, engineering & health doctoral students, fall headcount (NCSES GSS);
# NZ = doctoral students in all fields enrolled at any time in the year (Education Counts). Compare % change.
# Trends are indexed to 2017, the first year both series cover.
#
# Run from the repository root:  Rscript scripts/15_phd_pipeline.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
pct <- function(a, b) 100 * (a / b - 1)
d <- read_csv("data/processed/phd_students.csv", show_col_types = FALSE)
base <- max(d |> summarise(m = min(year), .by = country) |> pull(m))   # first common year
hd <- d |> filter(str_starts(measure, "doctoral students"), year >= base) |>
  mutate(group = recode(group, `US citizens & permanent residents` = "Domestic", `Temporary visa holders` = "International", All = "Total"),
         country = factor(recode(country, US = "United States", NZ = "New Zealand"), levels = c("New Zealand", "United States"))) |>   # NZ first (left)
  group_by(country, group) |> arrange(year) |>
  mutate(pct_since_base = pct(value, first(value)), share_intl = NA_real_) |> ungroup()
sh <- hd |> select(country, year, group, value) |> pivot_wider(names_from = group, values_from = value) |>
  mutate(intl_share = 100 * International / Total)
tab <- hd |> left_join(sh |> select(country, year, intl_share), by = c("country", "year")) |> select(-share_intl)
write_csv(tab, "outputs/supporting/tables/step1c_phd_students.csv")

# ---- checks and notes ----------------------------------------------------------------------------
chk <- sh |> mutate(diff = Domestic + International - Total)
note("CHECK P1 domestic + international = total (max |diff|): US ", max(abs(chk$diff[chk$country == "United States"])),
     "; NZ ", max(abs(chk$diff[chk$country == "New Zealand"])), " (NZ cells rounded to nearest 5)")
for (cc in unique(tab$country)) for (g in c("Domestic", "International", "Total")) {
  x <- tab |> filter(country == cc, group == g) |> arrange(year); pk <- x$year[which.max(x$value)]; n <- nrow(x)
  note(sprintf("%-14s %-13s %d %s -> %d %s (%+.1f%%); peak %d; last year %+.1f%%", cc, g, x$year[1], format(x$value[1], big.mark = ","),
               x$year[n], format(x$value[n], big.mark = ","), x$pct_since_base[n], pk, pct(x$value[n], x$value[n - 1])))
}
ft <- d |> filter(measure == "first-time full-time doctoral students, SEH") |> arrange(year)
note(sprintf("US first-time full-time SEH doctoral students: %s (2017) -> %s (2024); 2020 dip %s",
             format(ft$value[1], big.mark = ","), format(last(ft$value), big.mark = ","), format(ft$value[ft$year == 2020], big.mark = ",")))
rec <- read_csv("data/manual/us_phd_recent_indicators.csv", show_col_types = FALSE)
for (i in seq_len(nrow(rec))) note(sprintf("US recent: %s, %s: %+.1f%% (%s)", rec$indicator[i], rec$period[i], rec$value_pct[i], rec$source_org[i]))
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_phd.txt")

# ---- figure ------------------------------------------------------------------------------------------
cols <- c(Domestic = "#2a78d6", International = "#eb6834", Total = "grey15")
lab_end <- tab |> group_by(country, group) |> slice_max(year, n = 1) |> ungroup()
us_rec <- rec |> filter(str_detect(indicator, "PhD|International graduate students") & source_org != "Institute of International Education via The PIE News")
f <- ggplot(tab, aes(year, pct_since_base, colour = group)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(aes(linewidth = group == "Total")) + geom_point(aes(size = group == "Total")) +
  geom_text(data = lab_end, aes(label = sprintf("%s %+.0f%%", group, pct_since_base)), hjust = -0.1, size = 3, show.legend = FALSE) +
  scale_linewidth_manual(values = c(`FALSE` = 0.8, `TRUE` = 1.8), guide = "none") +
  scale_size_manual(values = c(`FALSE` = 1.6, `TRUE` = 2.4), guide = "none") +
  scale_colour_manual(values = cols, name = NULL) +
  facet_wrap(~country) +
  scale_x_continuous(breaks = base:2025, limits = c(base, 2027.6)) +
  scale_y_continuous(labels = \(x) sprintf("%+.0f%%", x)) +
  labs(title = "Doctoral students, change since 2017: domestic vs international",
       subtitle = "NZ: doctoral students in all fields at universities (to 2025). US: science, engineering & health doctoral students, fall headcount (data end fall 2024).\nThick black line = total.",
       x = NULL, y = paste("% change since", base),
       caption = paste0("After fall 2024 (US, not on this chart): international graduate students fall 2025 ", sprintf("%+.1f%%", rec$value_pct[rec$indicator == "International graduate students (all graduate levels)" & str_detect(rec$source_org, "Clearinghouse")]),
                        " (National Student Clearinghouse); PhD admissions fall 2026 ", sprintf("%+.0f%%", rec$value_pct[rec$indicator == "PhD admissions (offers)"]),
                        " at 55 AAU universities,\nwith international applications ", sprintf("%+.0f%%", rec$value_pct[rec$indicator == "PhD applications from international students"]),
                        " and domestic ", sprintf("%+.0f%%", rec$value_pct[rec$indicator == "PhD applications from domestic students"]), ". NZ border closed to most new international students from 2020 until 31 July 2022.\n",
                        "Sources: NCSES Survey of Graduate Students and Postdoctorates 2024 (table 1-7); Education Counts provider-based enrolments 2025 (ENR.10).")) +
  theme_cowplot(10) + background_grid(major = "y", colour.major = "grey92") +
  theme(legend.position = "top", strip.background = element_blank(), strip.text = element_text(face = "bold"),
        plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0, size = 8),
        axis.text.x = element_text(angle = 45, hjust = 1))
ggsave("outputs/supporting/figures/fig1c_phd_pipeline.png", f, width = 10, height = 5.2, dpi = 300, bg = "white")

# ---- fig_combined: university analyses, NZ left / US right ---------------------------------------------
yr_c <- range(tab$pct_since_base, na.rm = TRUE); yr_c <- c(floor(yr_c[1] / 5) * 5, ceiling(yr_c[2] / 5) * 5)   # shared NZ/US y range
one <- function(cn, ttl, sub, cap) {
  ggplot(tab |> filter(country == cn), aes(year, pct_since_base, colour = group)) +
    geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
    geom_line(aes(linewidth = group == "Total")) + geom_point(aes(size = group == "Total")) +
    geom_text(data = lab_end |> filter(country == cn), aes(label = sprintf("%s %+.0f%%", group, pct_since_base)),
              hjust = -0.1, size = 3, show.legend = FALSE) +
    scale_linewidth_manual(values = c(`FALSE` = 0.8, `TRUE` = 1.8), guide = "none") +
    scale_size_manual(values = c(`FALSE` = 1.6, `TRUE` = 2.4), guide = "none") +
    scale_colour_manual(values = cols, name = NULL) +
    scale_x_continuous(breaks = base:2025, limits = c(base, 2027.8)) +
    scale_y_continuous(labels = \(x) sprintf("%+.0f%%", x), limits = yr_c) +
    labs(title = ttl, subtitle = sub, x = NULL, y = paste("% change since", base), caption = cap) +
    theme_cowplot(10) + background_grid(major = "y", colour.major = "grey92") +
    theme(legend.position = "top", plot.title.position = "plot", plot.caption.position = "plot",
          plot.caption = element_text(hjust = 0, size = 7.5), axis.text.x = element_text(angle = 45, hjust = 1),
          plot.margin = margin(22, 8, 5, 8))
}
p_nz <- one("New Zealand", "NZ doctoral students, change since 2017", "All fields, universities; students enrolled at any time in the year. Thick line = total.",
            "NZ border closed to most new international students from 2020 until 31 July 2022.\nSource: Education Counts provider-based enrolments 2025 (ENR.10).")
p_us <- one("United States", "US doctoral students, change since 2017", "Science, engineering & health; fall headcount (data end fall 2024). Thick line = total.",
            paste0("After fall 2024: international graduate students fall 2025 ",
                   sprintf("%+.1f%%", rec$value_pct[rec$indicator == "International graduate students (all graduate levels)" & str_detect(rec$source_org, "Clearinghouse")]),
                   " (Clearinghouse); PhD offers fall 2026 ", sprintf("%+.0f%%", rec$value_pct[rec$indicator == "PhD admissions (offers)"]),
                   " (55 AAU universities).\nSource: NCSES Survey of Graduate Students and Postdoctorates 2024 (table 1-7)."))
# panels for the article figures (fig 3 assembled in 19_article_figures.R)
saveRDS(list(nz = p_nz, us = p_us), "data/processed/ggplot_phd_panels.rds")
message("Done (PhD).")
