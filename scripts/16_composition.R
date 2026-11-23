# Step 8b: composition of R&D funding (questions 3 and 4 of the report). All statistics here.
#   (a) by field: US federal research obligations by field of R&D, FY2023-25 (NCSES Federal Funds table 2);
#       NZ R&D by purpose of research, 2018-2024 (Stats NZ R&D survey tables 5 and 16; purpose = the sector
#       expected to benefit, not the scientific field: the nearest NZ equivalent).
#   (b) who pays for what: US R&D by source of funds x type of R&D, 2015 and 2024 (NCSES National Patterns);
#       NZ R&D by source of funds, 2018-2024, and by performing sector x type of research (Stats NZ tables 6-7).
#       NZ does not publish funder x type, so NZ "what each funder pays for" is shown through the sectors
#       that perform the work.
# Inputs : data/processed/us_fed_oblig_field.csv, nz_rd_purpose.csv, nz_rd_source.csv, nz_rd_type.csv
#          outputs/supporting/tables/step6_us_rd_by_type_and_source.csv, step5_conversion_factors.csv
# Outputs: outputs/supporting/tables/step8_*.csv, outputs/supporting/figures/fig8a_field_mix.png, fig8b_who_pays.png,
#          outputs/supporting/validation_report_composition.txt
# Shares are price-free; level changes for US federal obligations are in constant 2020 PPP $.
#
# Run from the repository root:  Rscript scripts/16_composition.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
pct <- function(a, b) 100 * (a / b - 1)
P <- function(f) file.path("data/processed", f)

# ---- (a) field / purpose -------------------------------------------------------------------------
cf <- read_csv("outputs/supporting/tables/step5_conversion_factors.csv", show_col_types = FALSE) |> filter(REF_AREA == "USA")
usf <- read_csv(P("us_fed_oblig_field.csv"), show_col_types = FALSE) |>
  filter(rd_type %in% c("Research", "Basic research", "Applied research"), field != "R&D plant") |>
  left_join(cf |> select(fiscal_year = year, factor_to_2020ppp), by = "fiscal_year") |>
  mutate(factor_to_2020ppp = if_else(is.na(factor_to_2020ppp), last(cf$factor_to_2020ppp), factor_to_2020ppp),  # FY2025: last published deflator
         usd_ppp_m = usd_millions * factor_to_2020ppp) |>
  group_by(rd_type, fiscal_year) |> mutate(share = 100 * usd_millions / sum(usd_millions)) |> ungroup() |>
  group_by(rd_type, field) |> arrange(fiscal_year) |> mutate(real_pct_since_first = pct(usd_ppp_m, first(usd_ppp_m))) |> ungroup()
write_csv(usf, "outputs/supporting/tables/step8_us_fed_research_by_field.csv")
r <- usf |> filter(rd_type == "Research")
ls <- r |> filter(field == "Life sciences"); oth <- r |> filter(field != "Life sciences") |> summarise(v = sum(usd_ppp_m), .by = fiscal_year)
note(sprintf("US federal research (basic + applied) obligations, life sciences: share %.1f%% (FY2023) -> %.1f%% (FY2025); real %+.1f%%; all other fields %+.1f%%",
             ls$share[1], last(ls$share), last(ls$real_pct_since_first), pct(last(oth$v), oth$v[1])))
for (t in c("Basic research", "Applied research")) { x <- usf |> filter(rd_type == t, field == "Life sciences")
  note(sprintf("  %s, life sciences: %s -> %s current $m (real %+.1f%%)", t, x$usd_millions[1], last(x$usd_millions), last(x$real_pct_since_first))) }

pur <- read_csv(P("nz_rd_purpose.csv"), show_col_types = FALSE) |> filter(table == 5, !is.na(nzd_millions)) |>
  group_by(year) |> mutate(share = 100 * nzd_millions / nzd_millions[item == "Total all sectors"]) |> ungroup() |>
  filter(item != "Total all sectors")
write_csv(pur, "outputs/supporting/tables/step8_nz_rd_by_purpose.csv")
for (k in c("Health", "Primary industries", "Environment", "Information and communication services", "Manufacturing")) {
  x <- pur |> filter(item == k) |> arrange(year)
  note(sprintf("NZ R&D for purpose '%s': share %.1f%% (%d) -> %.1f%% (%d)", k, x$share[1], x$year[1], last(x$share), last(x$year)))
}

# ---- (b) who pays for what ---------------------------------------------------------------------------
us <- read_csv("outputs/supporting/tables/step6_us_rd_by_type_and_source.csv", show_col_types = FALSE) |>
  filter(!is.na(usd_ppp_m), performer %in% c("Total", "All performers"), year >= 2015) |>
  group_by(rd_type, year) |> mutate(share_of_type = 100 * usd_ppp_m / usd_ppp_m[source == "All sources"]) |> ungroup() |>
  group_by(rd_type, source) |> arrange(year) |> mutate(real_pct_since_first = pct(usd_ppp_m, first(usd_ppp_m))) |> ungroup()
write_csv(us, "outputs/supporting/tables/step8_us_funder_by_type.csv")
for (t in c("All R&D", "Basic research", "Applied research", "Experimental development")) for (s in c("Federal", "Business")) {
  x <- us |> filter(rd_type == t, source == s) |> arrange(year)
  note(sprintf("US %-25s funded by %-8s share %.1f%% (2015) -> %.1f%% (%d); real %+.1f%%", t, s, x$share_of_type[1], last(x$share_of_type), last(x$year), last(x$real_pct_since_first)))
}
nzs <- read_csv(P("nz_rd_source.csv"), show_col_types = FALSE) |> filter(sector == "All sectors", !is.na(nzd_millions)) |>
  group_by(year) |> mutate(share = 100 * nzd_millions / nzd_millions[item == "Total all sectors"]) |> ungroup() |> filter(item != "Total all sectors")
nzt <- read_csv(P("nz_rd_type.csv"), show_col_types = FALSE) |> filter(!is.na(nzd_millions), !str_starts(item, "Total")) |>
  group_by(sector, year) |> mutate(share_of_sector = 100 * nzd_millions / sum(nzd_millions)) |> ungroup()
write_csv(nzs, "outputs/supporting/tables/step8_nz_source_of_funds.csv"); write_csv(nzt, "outputs/supporting/tables/step8_nz_type_by_sector.csv")
for (s in c("New Zealand government", "New Zealand business", "Overseas")) { x <- nzs |> filter(item == s) |> arrange(year)
  note(sprintf("NZ R&D funded by %-22s share %.1f%% (%d) -> %.1f%% (%d)", s, x$share[1], x$year[1], last(x$share), last(x$year))) }
for (s in unique(nzt$sector)) { x <- nzt |> filter(sector == s, item == "Basic research") |> arrange(year)
  note(sprintf("NZ %-48s basic-research share %.1f%% (%d) -> %.1f%% (%d)", s, x$share_of_sector[1], x$year[1], last(x$share_of_sector), last(x$year))) }
# (c) US university R&D by field, all funders, FY2015-2024 (NCSES HERD table 9), constant 2020 PPP $.
# FY2015 = first year shown in the other funding figures. HERD revised its field taxonomy in FY2016 (new detailed
# fields; "nec" categories shrank), so detailed-field trends across 2015/16 are unreliable; broad fields are stable.
herd_first <- 2015
herd <- read_csv(P("us_herd_field.csv"), show_col_types = FALSE) |> filter(year >= herd_first, !is.na(usd_thousands)) |>
  left_join(cf |> select(year, factor_to_2020ppp), by = "year") |>
  mutate(usd_ppp_m = usd_thousands / 1000 * factor_to_2020ppp) |>
  group_by(year) |> mutate(share = 100 * usd_thousands / usd_thousands[field == "All R&D fields"]) |> ungroup() |>
  group_by(field) |> arrange(year) |> mutate(real_pct_since_first = pct(usd_ppp_m, first(usd_ppp_m))) |> ungroup()
write_csv(herd, "outputs/supporting/tables/step8_us_herd_by_field.csv")
for (k in c("All R&D fields", "Life sciences", "Biological and biomedical sciences", "Health sciences", "Engineering", "Physical sciences",
            "Computer and information sciences", "Geosciences, atmospheric sciences, and ocean sciences", "Social sciences")) {
  x <- herd |> filter(field == k) |> arrange(year)
  note(sprintf("US university R&D %-55s share %.1f%% (%d) -> %.1f%% (%d); real %+.1f%%", k, x$share[1], x$year[1], last(x$share), last(x$year), last(x$real_pct_since_first)))
}
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_composition.txt")

# ---- figures -----------------------------------------------------------------------------------------
th <- theme_cowplot(10) + theme(strip.background = element_blank(), strip.text = element_text(face = "bold"),
  plot.title.position = "plot", plot.caption.position = "plot", plot.caption = element_text(hjust = 0, size = 8), legend.position = "top")
# fig8a: US federal research by field (share, FY2023-25) | NZ R&D by purpose (share, 2018-2024)
f_us <- r |> mutate(field = fct_lump_n(factor(field), 5, w = usd_millions, other_level = "Other fields")) |>
  summarise(share = sum(share), .by = c(field, fiscal_year)) |>
  mutate(life = field == "Life sciences", field = fct_reorder(field, share)) |>
  ggplot(aes(share, field, fill = factor(fiscal_year))) + geom_col(position = position_dodge(0.8), width = 0.75) +
  scale_fill_manual(values = c(`2023` = "#c9c9c4", `2024` = "#8d8d88", `2025` = "#2a78d6"), name = "Fiscal year") +
  scale_x_continuous(labels = \(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "US federal research obligations by field", subtitle = "Basic + applied research, share of total", x = "% of federal research", y = NULL,
       caption = "FY2025 preliminary. Source: NCSES Federal Funds for R&D, table 2.") + th
nz_keep <- c("Health", "Primary industries", "Information and communication services", "Manufacturing", "Environment", "Energy")
f_nz <- pur |> mutate(item = if_else(item %in% nz_keep, item, "All other purposes")) |>
  summarise(share = sum(share), .by = c(item, year)) |> mutate(item = fct_reorder(item, share)) |>
  ggplot(aes(share, item, fill = factor(year))) + geom_col(position = position_dodge(0.8), width = 0.75) +
  scale_fill_manual(values = c(`2018` = "#e0e0dc", `2020` = "#c9c9c4", `2022` = "#8d8d88", `2024` = "#2a78d6"), name = "Survey year") +
  scale_x_continuous(labels = \(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "NZ R&D spending by purpose", subtitle = "All funders and performers; purpose = sector expected to benefit", x = "% of all NZ R&D", y = NULL,
       caption = "Source: Stats NZ Research and development survey 2024, table 5.") + th
# NZ-US paired figures share the metric axis (rounded out to 5%)
up5 <- function(...) ceiling(max(..., na.rm = TRUE) / 5) * 5
x8a <- c(0, up5(f_nz$data$share, f_us$data$share))
pc <- \(x) paste0(x, "%")
f_nz <- f_nz + scale_x_continuous(labels = pc, limits = x8a, expand = expansion(mult = c(0, 0.05)))
f_us <- f_us + scale_x_continuous(labels = pc, limits = x8a, expand = expansion(mult = c(0, 0.05)))
ggsave("outputs/supporting/figures/fig8a_field_mix.png", plot_grid(f_nz, f_us + scale_y_discrete(labels = scales::label_wrap(26)), ncol = 2, rel_widths = c(1.1, 1)), width = 12, height = 4.8, dpi = 300, bg = "white")

# fig8b: who pays. US: share of each type of R&D paid by federal government vs business, 2015 vs latest.
#        NZ: share of all R&D by source of funds, 2018 vs 2024.
ub <- us |> filter(source %in% c("Federal", "Business"), year %in% c(2015, max(year))) |>
  mutate(rd_type = factor(rd_type, levels = c("All R&D", "Basic research", "Applied research", "Experimental development")),
         source = recode(source, Federal = "Federal government"))
f_ub <- ggplot(ub, aes(share_of_type, rd_type, fill = factor(year))) + geom_col(position = position_dodge(0.8), width = 0.75) +
  facet_wrap(~source) + scale_y_discrete(limits = rev) +
  scale_fill_manual(values = c("#c9c9c4", "#2a78d6"), name = NULL) +
  scale_x_continuous(labels = \(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "US: who pays for each type of R&D", x = "% of that type of R&D", y = NULL,
       caption = "All performers. Source: NCSES National Patterns of R&D Resources.") + th
nb <- nzs |> filter(year %in% c(min(year), max(year))) |> mutate(item = fct_reorder(item, share))
f_nb <- ggplot(nb, aes(share, item, fill = factor(year))) + geom_col(position = position_dodge(0.8), width = 0.75) +
  scale_fill_manual(values = c("#c9c9c4", "#2a78d6"), name = NULL) +
  scale_x_continuous(labels = \(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "NZ: who pays for R&D", x = "% of all NZ R&D", y = NULL,
       caption = "Source: Stats NZ Research and development survey 2024, table 6.") + th
x8b <- c(0, up5(f_nb$data$share, f_ub$data$share_of_type))
f_nb <- f_nb + scale_x_continuous(labels = pc, limits = x8b, expand = expansion(mult = c(0, 0.05)))
f_ub <- f_ub + scale_x_continuous(labels = pc, limits = x8b, expand = expansion(mult = c(0, 0.05)))
ggsave("outputs/supporting/figures/fig8b_who_pays.png", plot_grid(f_nb, f_ub, ncol = 2, rel_widths = c(1, 1.5)), width = 12, height = 4.4, dpi = 300, bg = "white")
# fig8c: US university R&D by broad field, real % change since FY2015; total = thick black line
hf <- herd |> filter(field %in% c("All R&D fields", "Life sciences", "Engineering", "Physical sciences", "Computer and information sciences",
                                  "Geosciences, atmospheric sciences, and ocean sciences", "Social sciences", "Non-S&E")) |>
  mutate(field = recode(field, `All R&D fields` = "All fields (total)", `Geosciences, atmospheric sciences, and ocean sciences` = "Geo, atmospheric & ocean sciences",
                        `Computer and information sciences` = "Computer & information sciences"),
         is_total = field == "All fields (total)")
hl <- hf |> filter(year == max(year)) |> arrange(real_pct_since_first)
gap <- 4; hl$ylab <- hl$real_pct_since_first                        # spread end labels at least `gap` points apart
for (i in seq_len(nrow(hl))[-1]) hl$ylab[i] <- max(hl$ylab[i], hl$ylab[i - 1] + gap)
f8c <- ggplot(hf, aes(year, real_pct_since_first, colour = field, group = field)) +
  geom_hline(yintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_line(aes(linewidth = is_total)) +
  geom_text(data = hl, aes(y = ylab, label = sprintf("%s %+.0f%% (%.0f%% of total)", field, real_pct_since_first, share)), hjust = -0.03, size = 2.8, show.legend = FALSE) +
  scale_linewidth_manual(values = c(`FALSE` = 0.8, `TRUE` = 1.8), guide = "none") +
  scale_colour_manual(values = c(`All fields (total)` = "grey15", `Life sciences` = "#1baf7a", Engineering = "#eb6834", `Physical sciences` = "#2a78d6",
                                 `Computer & information sciences` = "#8a5cc2", `Geo, atmospheric & ocean sciences` = "#3fa7b5", `Social sciences` = "#c9a227", `Non-S&E` = "grey60"), guide = "none") +
  scale_x_continuous(breaks = herd_first:max(hf$year), expand = expansion(mult = c(0.01, 0.55))) +
  scale_y_continuous(labels = \(x) sprintf("%+.0f%%", x)) +
  labs(title = "US university R&D spending by field, change since FY2015 (all funders, 2020 PPP $)",
       subtitle = "Label: change to FY2024 and the field's share of all university R&D in FY2024. Thick black line = total.",
       x = "Fiscal year", y = "% change since FY2015",
       caption = "Source: NCSES Higher Education R&D Survey FY2024, table 9 (standard-form institutions). Life sciences = biological, biomedical, health, agricultural sciences.") + th +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))
ggsave("outputs/supporting/figures/fig8c_us_herd_by_field.png", f8c, width = 10, height = 5, dpi = 300, bg = "white")
message("Done (composition).")
