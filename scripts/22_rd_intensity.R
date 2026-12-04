# Step 12: R&D spending as a share of GDP (R&D intensity): NZ, the US, the OECD and all 38 OECD members.
#
# Input : data/raw/oecd/oecd_msti_members.csv  OECD Main Science and Technology Indicators (MSTI), % of GDP,
#         38 members + OECD total, 2010-2024 (SDMX API response, unmodified; query URL in config rd_intensity.source_url):
#           G     gross domestic expenditure on R&D (GERD), all sources (the commonly quoted "R&D % of GDP")
#           G_FB  GERD financed by business            G_FG  GERD financed by government
#           G_FA  GERD financed by the rest of the world
#           G_FON GERD financed by higher education and private non-profit organisations
# Output: outputs/supporting/tables/step12_rd_intensity.csv           every country-year-measure (long)
#         outputs/supporting/tables/step12_oecd_median.csv            unweighted median across members, by year and measure
#         outputs/supporting/tables/step12_rd_funder_split.csv        funder split, figure countries, split year
#         outputs/supporting/tables/step12_rd_government_financed.csv
#         outputs/article/tables/TableS1_oecd_rd_intensity.csv  all members, latest year, ranks
#         data/processed/ggplot_rd_intensity.rds           panels for Fig 1 (19_article_figures.R)
#         outputs/supporting/validation_report_rd_intensity.txt
# Two OECD references:
#   OECD total  = OECD's own aggregate: members' total GERD / total GDP (both at PPP), i.e. weighted by economy size;
#                 the US is a large part of it, so it tracks the US line; reported in Table S1 only, not plotted.
#   OECD median = unweighted median of the 38 members' ratios: each country counts once. Members survey R&D in
#                 different years, so each country's missing years between two reported years are filled by straight-
#                 line interpolation (never extrapolated); the median is shown only for years with at least
#                 rd_intensity.median_min_countries members.
# Note  : fig 5B (08_funding_analysis.R) plots only the government-financed part (G_FG).
#
# Run from the repository root:  Rscript scripts/22_rd_intensity.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
cfg <- jsonlite::fromJSON("config.json")$rd_intensity
nm <- unlist(cfg$member_names); SY <- cfg$split_year; figc <- cfg$figure_countries
theme_set(theme_cowplot(11) + background_grid(major = "y", colour.major = "grey92"))

# ---- read: SDMX response (csvfilewithlabels), one row per observation ---------------------------------------------------------------------------------
dall <- read_csv(cfg$raw_file, col_types = cols(.default = "c")) |>
  filter(UNIT_MEASURE == "PT_B1GQ", !is.na(OBS_VALUE)) |>
  transmute(area = REF_AREA, country = nm[REF_AREA], measure = MEASURE, year = as.integer(TIME_PERIOD),
            pct_gdp = as.numeric(OBS_VALUE), obs_status = OBS_STATUS)
note("Members with data: ", n_distinct(dall$area[dall$area != "OECD"]), " of ", length(nm) - 1)
write_csv(dall, "outputs/supporting/tables/step12_rd_intensity.csv")

# checks
chk <- dall |> select(area, year, measure, pct_gdp) |> pivot_wider(names_from = measure, values_from = pct_gdp) |>
  filter(!is.na(G), !is.na(G_FB), !is.na(G_FG), !is.na(G_FA), !is.na(G_FON)) |> mutate(diff = G - (G_FB + G_FG + G_FA + G_FON))
note("CHECK funders sum to total GERD: max |difference| = ", sprintf("%.3f", max(abs(chk$diff))), " % of GDP (", nrow(chk), " country-years); ",
     "over 0.05: ", paste(with(chk[abs(chk$diff) > 0.05, ], paste(area, year)), collapse = ", "))
old <- read_csv("data/raw/oecd/oecd_msti_nzl_usa.csv", show_col_types = FALSE, guess_max = 1e6) |>
  filter(MEASURE == "G", UNIT_MEASURE == "PT_B1GQ") |> select(area = REF_AREA, year = TIME_PERIOD, old = OBS_VALUE)
cmp <- dall |> filter(measure == "G", area %in% c("NZL", "USA")) |> inner_join(old, by = c("area", "year"))
note("CHECK total GERD % GDP vs earlier NZ/US download: max |difference| = ", sprintf("%.4f", max(abs(cmp$pct_gdp - cmp$old))))

# ---- unweighted OECD median -------------------------------------------------------------------------------------
interp <- function(x) x |> arrange(year) |> complete(year = full_seq(year, 1)) |>
  mutate(pct_gdp = approx(year[!is.na(pct_gdp)], pct_gdp[!is.na(pct_gdp)], year)$y)
med <- dall |> filter(area != "OECD", measure %in% c("G", "G_FG")) |>
  group_by(area, measure) |> group_modify(\(x, k) interp(x |> select(year, pct_gdp))) |> ungroup() |>
  summarise(median = median(pct_gdp, na.rm = TRUE), n = sum(!is.na(pct_gdp)), .by = c(measure, year)) |>
  arrange(measure, year)
write_csv(med, "outputs/supporting/tables/step12_oecd_median.csv")
med <- med |> filter(n >= cfg$median_min_countries)
note("OECD unweighted median (members with data): ", paste(with(med, sprintf("%s %d %.2f (n=%d)", measure, year, median, n)), collapse = "; "))

# ---- Table S1: all members, latest year ------------------------------------------------------------------------
lat <- function(m) dall |> filter(measure == m) |> slice_max(year, by = area) |> select(area, country, year, pct_gdp)
s5 <- lat("G") |> rename(gerd_year = year, gerd_pct_gdp = pct_gdp) |>
  left_join(lat("G_FG") |> select(area, gov_year = year, gov_financed_pct_gdp = pct_gdp), by = "area") |>
  left_join(dall |> filter(measure == "G") |> select(area, gov_year = year, gerd_in_gov_year = pct_gdp), by = c("area", "gov_year")) |>
  mutate(gov_share_of_gerd_pct = 100 * gov_financed_pct_gdp / gerd_in_gov_year) |> select(-gerd_in_gov_year)
# change in who pays: business- and government-funded shares of GERD, first year from 2010 vs latest year with all three measures
sh <- dall |> filter(measure %in% c("G", "G_FB", "G_FG")) |> select(area, year, measure, pct_gdp) |>
  pivot_wider(names_from = measure, values_from = pct_gdp) |> filter(!is.na(G), !is.na(G_FB), !is.na(G_FG)) |>
  mutate(bus = 100 * G_FB / G, gov = 100 * G_FG / G)
shc <- sh |> summarise(share_start_year = min(year), share_end_year = max(year),
                       business_share_start_pct = bus[year == min(year)], business_share_end_pct = bus[year == max(year)],
                       gov_share_start_pct = gov[year == min(year)], .by = area) |>
  mutate(business_share_change_pts = business_share_end_pct - business_share_start_pct)
s5 <- s5 |> left_join(shc, by = "area") |>
  mutate(gov_share_change_pts = gov_share_of_gerd_pct - gov_share_start_pct)
stopifnot(with(s5, all(is.na(share_end_year) | share_end_year == gov_year)))   # latest share year = latest government-funded year
s5 <- s5 |> select(-share_end_year) |>
  relocate(business_share_start_pct, business_share_end_pct, business_share_change_pts, gov_share_start_pct, gov_share_change_pts, .after = share_start_year)
mem <- s5 |> filter(area != "OECD")
s5 <- s5 |> mutate(rank_gerd = if_else(area == "OECD", NA_integer_, as.integer(rank(-replace(gerd_pct_gdp, area == "OECD", NA), na.last = "keep"))),
                   rank_gov = if_else(area == "OECD" | is.na(gov_financed_pct_gdp), NA_integer_,
                                      as.integer(rank(-replace(gov_financed_pct_gdp, area == "OECD", NA), na.last = "keep")))) |>
  arrange(area == "OECD", -gerd_pct_gdp)
s5 <- bind_rows(s5, tibble(area = "MEDIAN", country = "OECD median (unweighted, latest year of each member)",
                           gerd_pct_gdp = median(mem$gerd_pct_gdp), gov_financed_pct_gdp = median(mem$gov_financed_pct_gdp, na.rm = TRUE),
                           gov_share_of_gerd_pct = median(mem$gov_share_of_gerd_pct, na.rm = TRUE),
                           business_share_change_pts = median(mem$business_share_change_pts, na.rm = TRUE),
                           gov_share_change_pts = median(mem$gov_share_change_pts, na.rm = TRUE)))
note("Business-funded share of GERD rose in ", sum(mem$business_share_change_pts > 0, na.rm = TRUE), " of ",
     sum(!is.na(mem$business_share_change_pts)), " members (median change ", sprintf("%+.1f", median(mem$business_share_change_pts, na.rm = TRUE)),
     " points); NZ ", sprintf("%+.1f", mem$business_share_change_pts[mem$area == "NZL"]), ", rank ",
     rank(-mem$business_share_change_pts, na.last = "keep")[mem$area == "NZL"], " of ", sum(!is.na(mem$business_share_change_pts)))
write_csv(s5 |> mutate(across(where(is.double), \(x) round(x, 2))) |> rename(country_code = area),   # ISO 3166 alpha-3; OECD/MEDIAN = summary rows
          "outputs/article/tables/TableS1_oecd_rd_intensity.csv")
nzr <- s5 |> filter(area == "NZL")
note("NZ rank among ", nrow(mem), " members: total GERD ", nzr$rank_gerd, " (", nzr$gerd_year, "), government-financed ", nzr$rank_gov,
     " of ", sum(!is.na(mem$gov_financed_pct_gdp)), " (", nzr$gov_year, ")")

# ---- figure data: figure countries -----------------------------------------------------------------------------
d <- dall |> filter(area %in% figc)
cols <- c("New Zealand" = "#2a78d6", "United States" = "#6b6b66", "OECD total" = "black",
          "Australia" = "#c9a227", "Denmark" = "#b4501f", "Finland" = "#2e8b57", "Ireland" = "#8a5fbf")
MED_COL <- "black"
line_panel <- function(m, gap, ylim, brk, fmt, ylab) {
  t <- d |> filter(measure == m) |> mutate(country = factor(country, levels = names(cols)),
                                           main = country %in% c("New Zealand", "United States", "OECD total"))
  # break the line where a country has no data for more than 2 consecutive years (NZ reports every second year)
  gaps <- t |> arrange(country, year) |> mutate(nxt = lead(year), .by = country) |> filter(nxt - year > 2) |>
    transmute(country, main, year = (year + nxt) / 2, pct_gdp = NA_real_)
  t <- bind_rows(t, gaps)
  md <- med |> filter(measure == m)
  lab <- bind_rows(t |> filter(!is.na(pct_gdp)) |> slice_max(year, by = country) |> transmute(label = as.character(country), year, pct_gdp, col = cols[label]),
                   md |> slice_max(year) |> transmute(label = "OECD median", year, pct_gdp = median, col = MED_COL)) |>
    arrange(pct_gdp) |> mutate(y = accumulate(pct_gdp, \(prev, cur) max(cur, prev + gap)))
  ggplot(t, aes(year, pct_gdp)) +
    geom_line(data = md, aes(year, median), inherit.aes = FALSE, colour = MED_COL, linewidth = 1.3, linetype = "22") +
    geom_line(aes(colour = country, group = country, linewidth = main, linetype = country == "OECD total")) +
    geom_point(data = \(x) filter(x, !is.na(pct_gdp)), aes(colour = country, size = main)) +
    geom_text(data = lab, aes(year, y, label = label), colour = lab$col, hjust = -0.12, size = 3.2) +
    scale_colour_manual(values = cols, guide = "none") +
    scale_linewidth_manual(values = c(`FALSE` = 0.6, `TRUE` = 1.6), guide = "none") +
    scale_size_manual(values = c(`FALSE` = 1, `TRUE` = 1.8), guide = "none") +
    scale_linetype_manual(values = c(`FALSE` = 1, `TRUE` = 2), guide = "none") +
    scale_x_continuous(breaks = seq(2010, 2024, 2), limits = c(2010, 2027.8), expand = c(0.01, 0)) +
    scale_y_continuous(limits = ylim, breaks = brk, labels = fmt, expand = expansion(mult = c(0, 0.03))) +
    labs(x = NULL, y = ylab)
}
med_sy <- med |> filter(year == SY) |> select(measure, median) |> deframe()
med_vline <- function(x) list(geom_vline(xintercept = x, colour = MED_COL, linetype = "22", linewidth = 0.9),
                              annotate("text", x = x, y = Inf, label = sprintf("OECD median %.2f%%", x), colour = MED_COL,
                                       hjust = -0.05, vjust = 1.3, size = 3))

# ---- Fig 1 (all sources): A over time, B who pays -----------------------------------------------------------------
pA <- line_panel("G", 0.17, c(0, NA), 0:7, \(x) paste0(x, "%"), "R&D spending, % of GDP")
# Fig S1: government-funded R&D only (G_FG), same countries; Australia reports no split by source of funds
pGov <- line_panel("G_FG", 0.035, c(0, NA), seq(0, 1.2, 0.2), \(x) paste0(x, "%"), "Government-funded R&D, % of GDP")
# government first, so each government segment starts at zero and is comparable across countries
fun <- c(G_FG = "Government", G_FB = "Business", G_FON = "Universities and non-profits", G_FA = "Overseas")
fcol <- c("Business" = "#3d3d3a", "Government" = "#2a78d6", "Overseas" = "#9bbbe6", "Universities and non-profits" = "#c9c9c4")
tb <- d |> filter(measure %in% names(fun), year == SY) |> mutate(funder = factor(fun[measure], levels = rev(fun)))
ord <- tb |> summarise(t = sum(pct_gdp), .by = country) |> arrange(t) |> pull(country)
ord <- c(setdiff(ord, c("New Zealand", "United States")), "United States", "New Zealand")
tb <- tb |> mutate(country = factor(country, levels = ord))
# bar-end label = published total GERD (funders can differ from it by rounding)
tot <- d |> filter(measure == "G", year == SY, country %in% ord) |> transmute(country = factor(country, levels = ord), t = pct_gdp) |>
  left_join(tb |> filter(funder == "Government") |> transmute(country, g = pct_gdp), by = "country") |>
  mutate(lab = sprintf("%.2f%% total\n%.2f%% government", t, g))
write_csv(tb |> select(country, year, funder, pct_gdp) |> arrange(country, funder), "outputs/supporting/tables/step12_rd_funder_split.csv")
pB <- ggplot(tb, aes(pct_gdp, country, fill = funder)) +
  geom_col(width = 0.7) +
  med_vline(med_sy[["G"]]) +
  geom_label(data = tot, aes(t, country, label = lab), inherit.aes = FALSE, hjust = -0.03, size = 3.1, lineheight = 0.9, fill = "white", label.size = 0, label.padding = unit(0.12, "lines")) +
  scale_fill_manual(values = fcol, breaks = fun, name = NULL) +
  scale_x_continuous(limits = c(0, max(tot$t) * 1.45), breaks = 0:7, labels = \(x) paste0(x, "%"), expand = c(0, 0)) +
  labs(x = paste0("R&D spending, % of GDP, ", SY), y = NULL) +
  theme(legend.position = "bottom", legend.justification = "left", panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = "grey92"), axis.ticks.y = element_blank(),
        legend.text = element_text(margin = margin(l = 3, r = 12)))

# ---- government-financed R&D, split year (table only; no figure) ---------------------------------------------------
gb <- d |> filter(year == SY, measure %in% c("G", "G_FG")) |> select(country, measure, pct_gdp) |>
  pivot_wider(names_from = measure, values_from = pct_gdp) |> filter(!is.na(G_FG)) |> mutate(share = 100 * G_FG / G)
write_csv(gb |> arrange(-G_FG) |> transmute(country, year = SY, total_gerd_pct_gdp = G, gov_financed_pct_gdp = G_FG, gov_share_of_gerd_pct = share),
          "outputs/supporting/tables/step12_rd_government_financed.csv")

saveRDS(list(total = pA, split = pB, gov = pGov, split_year = SY, median_sy = med_sy,
             n_members = nrow(mem), min_n = cfg$median_min_countries), "data/processed/ggplot_rd_intensity.rds")
writeLines(log_lines, "outputs/supporting/validation_report_rd_intensity.txt")
