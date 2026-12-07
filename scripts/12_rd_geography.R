# Step 2b: where did private R&D-firm jobs grow, 2019 -> 2024, and where have they fallen since?
# Tests whether the 2019-2024 rise in BLS scientific R&D services (CES6054170001) was tech/AI (Bay Area,
# Seattle), life sciences (Massachusetts, California biotech) or defense/aerospace (Virginia, Maryland,
# Alabama). All statistics here.
#
# Input : data/processed/qcew_rd_by_area.csv (scripts/11_extract_qcew.py), data/processed/bls_ces_rd_detail.csv
# Output: outputs/supporting/tables/step2b_qcew_rd_by_state.csv, outputs/supporting/figures/fig3d_rd_jobs_by_state.png,
#         outputs/supporting/validation_report_qcew.txt
# Levels: states, because metro-area cells are mostly suppressed for confidentiality (most large metros
# are missing in 2019 or 2024). Private ownership only. QCEW counts jobs covered by unemployment insurance
# at each establishment; an establishment is coded to the industry of its own main activity.
#
# Run from the repository root:  Rscript scripts/12_rd_geography.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
lab <- c(`541715` = "Physical, engineering & life-sciences R&D (excl. biotech)", `541714` = "Biotechnology R&D")
d <- read_csv("data/processed/qcew_rd_by_area.csv", col_types = cols(area_fips = "c", naics = "c")) |>
  mutate(industry = lab[naics])
nat <- d |> filter(level == "national") |> select(industry, year, emp) |> pivot_wider(names_from = year, values_from = emp, names_prefix = "y")
st <- d |> filter(level == "state") |> mutate(state = str_remove(area_title, " -- Statewide")) |>
  select(industry, state, year, emp) |> pivot_wider(names_from = year, values_from = emp, names_prefix = "y") |>
  left_join(nat |> transmute(industry, nat_rise = y2024 - y2019, nat_chg25 = y2025 - y2024), by = "industry") |>
  mutate(rise_2019_2024 = y2024 - y2019, pct_2019_2024 = 100 * (y2024 / y2019 - 1), share_of_us_rise = 100 * rise_2019_2024 / nat_rise,
         change_2024_2025 = y2025 - y2024, pct_2024_2025 = 100 * (y2025 / y2024 - 1)) |>
  arrange(industry, desc(rise_2019_2024))
write_csv(st, "outputs/supporting/tables/step2b_qcew_rd_by_state.csv")

# ---- checks and notes ----------------------------------------------------------------------------
ces <- read_csv("data/processed/bls_ces_rd_detail.csv", show_col_types = FALSE) |>
  mutate(year = year(as.Date(date))) |> filter(year %in% c(2019, 2024)) |>
  summarise(ces = 1000 * mean(value), .by = c(series_id, year)) |>
  mutate(industry = recode(series_id, CES6054171501 = lab[["541715"]], CES6054171401 = lab[["541714"]])) |>
  filter(industry %in% lab)
for (k in lab) {
  n <- nat |> filter(industry == k); c19 <- ces$ces[ces$industry == k & ces$year == 2019]; c24 <- ces$ces[ces$industry == k & ces$year == 2024]
  note(sprintf("%s: US %s -> %s (+%s, %+.1f%%) 2019->2024; %+.0f 2024->2025", k, format(n$y2019, big.mark = ","), format(n$y2024, big.mark = ","),
               format(n$y2024 - n$y2019, big.mark = ","), 100 * (n$y2024 / n$y2019 - 1), n$y2025 - n$y2024))
  note(sprintf("  CHECK Q1 QCEW vs CES annual average (CES benchmarks to QCEW): 2019 %+.1f%%, 2024 %+.1f%%", 100 * (n$y2019 / c19 - 1), 100 * (n$y2024 / c24 - 1)))
  s <- st |> filter(industry == k)
  note(sprintf("  states disclosed in both years: %d of %d; they hold %.0f%% of the US rise", sum(!is.na(s$rise_2019_2024)), nrow(s),
               sum(s$share_of_us_rise, na.rm = TRUE)))
  note("  suppressed: ", paste(s$state[is.na(s$rise_2019_2024)], collapse = ", "))
  top <- s |> filter(!is.na(rise_2019_2024)) |> slice_max(rise_2019_2024, n = 8)
  for (i in seq_len(nrow(top))) note(sprintf("    %-22s %+7.0f (%+.0f%%; %.0f%% of US rise); 2024->2025 %+.0f", top$state[i], top$rise_2019_2024[i],
                                             top$pct_2019_2024[i], top$share_of_us_rise[i], top$change_2024_2025[i]))
  dn <- s |> filter(!is.na(change_2024_2025)) |> slice_min(change_2024_2025, n = 5)
  note("  largest falls 2024->2025: ", paste(sprintf("%s %+.0f", dn$state, dn$change_2024_2025), collapse = "; "))
}
# Tech hubs (the AI test): Bay Area core counties and King County (Seattle), non-biotech R&D firms.
hubs <- c("06001" = "Bay Area", "06085" = "Bay Area", "06081" = "Bay Area", "06075" = "Bay Area", "53033" = "Seattle (King County)")
hb <- d |> filter(level == "county", area_fips %in% names(hubs), year %in% c(2019, 2024)) |>
  mutate(hub = hubs[area_fips]) |> select(industry, hub, area_title, year, emp) |>
  pivot_wider(names_from = year, values_from = emp, names_prefix = "y") |> mutate(rise = y2024 - y2019)
write_csv(hb, "outputs/supporting/tables/step2b_qcew_rd_tech_hub_counties.csv")
for (k in lab) {
  h <- hb |> filter(industry == k, !is.na(rise)); r <- nat |> filter(industry == k)
  note(sprintf("TECH HUBS %s: %s %+.0f jobs 2019->2024 = %.0f%% of the US rise (counties disclosed both years: %s); suppressed: %s", k,
               "Bay Area (Alameda, Santa Clara, San Mateo, San Francisco)", sum(h$rise[h$hub == "Bay Area"]),
               100 * sum(h$rise[h$hub == "Bay Area"]) / (r$y2024 - r$y2019), paste(h$area_title[h$hub == "Bay Area"], collapse = "; "),
               paste(hb$area_title[hb$industry == k & is.na(hb$rise)], collapse = "; ")))
}
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_qcew.txt")

# ---- figure: job change by state, top 10 states per industry + all other states ------------------------
fd <- st |> filter(!is.na(rise_2019_2024)) |> group_by(industry) |>
  mutate(rank = rank(-rise_2019_2024), state = if_else(rank <= 10, state, "All other disclosed states")) |>
  group_by(industry, state) |> summarise(rise = sum(rise_2019_2024), share = sum(share_of_us_rise), .groups = "drop") |>
  mutate(key = paste(industry, state, sep = "__"),
         key = fct_reorder(key, if_else(state == "All other disclosed states", -Inf, rise)))   # order within each panel
f <- ggplot(fd, aes(rise / 1000, key)) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = rise / 1000, yend = key), linewidth = 0.6, colour = "#1baf7a") +
  geom_point(size = 2.4, colour = "#1baf7a") +
  geom_text(aes(label = sprintf("%.0f%%", share)), hjust = -0.35, size = 2.8, colour = "grey30") +
  facet_wrap(~industry, scales = "free_y") +
  scale_x_continuous(expand = expansion(mult = c(0.02, 0.18))) + scale_y_discrete(labels = \(x) str_remove(x, "^.*__")) +
  labs(title = "Where US private R&D-firm jobs grew, 2019 to 2024",
       subtitle = "Change in annual average jobs (thousands); label = share of the US rise. Ten largest states plus all other disclosed states.",
       x = "Change in jobs, 2019 to 2024 (thousands)", y = NULL,
       caption = "Source: BLS Quarterly Census of Employment and Wages, private establishments, NAICS 541715 and 541714, annual averages.\nStates whose figures BLS suppresses for confidentiality are omitted; shares are of the US total.") +
  theme_cowplot(10) + background_grid(major = "x", colour.major = "grey92") +
  theme(strip.background = element_blank(), strip.text = element_text(face = "bold"),
        plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0))
ggsave("outputs/supporting/figures/fig3d_rd_jobs_by_state.png", f, width = 10, height = 4.6, dpi = 300, bg = "white")
message("Done (QCEW).")
