# Step 1d: how many science jobs have been lost, NZ vs US, on one definition. All statistics here.
#
# Inputs : data/processed/science_job_losses_nz.csv     Save Science tables parsed from the PDFs (17a_extract_save_science.py)
#                                                       + cuts announced after 12 Feb 2025, each with source
#          data/manual/science_job_losses_us_nonfederal.csv  US university / lab / contractor cuts since Jan 2025
#          data/processed/opm_workforce_counts.csv      US federal headcount, Dec 2024 vs latest (step 3b)
# Outputs: outputs/supporting/tables/step1d_job_loss_tally.csv, outputs/supporting/tables/step1d_job_loss_components.csv,
#          outputs/supporting/tables/step1d_job_loss_by_period.csv,
#          outputs/supporting/figures/fig1d_job_loss_tally.png (by sector), outputs/supporting/figures/fig1e_job_loss_by_period.png (by period),
#          outputs/supporting/validation_report_tally.txt
# Periods (fig 1e): mid-2023 to 2024 / 2025 / 2026 to date. NZ Save Science lines have no dates, so both tables
# (Jul 2024; Feb 2025 update, Jul 2024-Feb 2025) are mid-2023 to 2024; later cuts by announcement date. US non-federal
# by announcement date; US federal by OPM snapshot (Dec 2024 -> Dec 2025 -> latest).
#
# Definition (Save Science Coalition, Science Under Threat 2024, Appendix 1): every role at an organisation
# whose sole job is science (CRIs, Callaghan; US analogue = the 12 federal science agencies and federally
# funded labs), every role in a university science faculty, and science-titled roles elsewhere in government
# (US analogue = OPM "Science occupations" outside the 12 agencies). Counts are roles (NZ: proposed or
# confirmed, incl. vacancies; US federal: headcount lost Dec 2024 -> latest). Window: mid-2023 to 2026 for both.
# US federal science agencies made no layoffs in 2023-24 and grew, so their cuts are counted from Dec 2024, as NZ
# counts cuts without netting off hiring; a variant netting 2023-24 federal growth (OPM Jun 2023 -> latest) is also
# reported, plus a 2025-onward comparison.
# Central = Save Science + confirmed later NZ cuts; US federal + research-specific/mixed university cuts + labs.
# High    = central + proposed/unclear NZ cuts; US whole-institution university cuts, research contractors,
#           and all STEM occupations (not just science) outside the 12 agencies.
#
# Run from the repository root:  Rscript scripts/17_job_loss_tally.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot); library(jsonlite) })
cfg  <- fromJSON("config.json")
pop  <- map_dbl(cfg$job_tally$population, "value")
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
num <- function(x) suppressWarnings(as.numeric(x))

# ---- NZ ------------------------------------------------------------------------------------------
nz <- read_csv(cfg$job_tally$nz_file, show_col_types = FALSE, col_types = cols(.default = "c")) |>
  mutate(lo = coalesce(num(roles_low), 0), hi = coalesce(num(roles_high), lo))
grp_nz <- c(cri_pro = "Science agencies & research institutes", callaghan = "Science agencies & research institutes",
            ministry = "Science roles elsewhere in government", university = "Universities")
# ---- US federal (OPM) ------------------------------------------------------------------------------
units <- unlist(cfg$opm$science_units)
opm <- read_csv("data/processed/opm_workforce_counts.csv", show_col_types = FALSE) |>
  mutate(unit = units[agency_subelement_code],
         unit = if_else(is.na(unit) & str_starts(agency_subelement_code, "NN"), units["NN*"], unit),
         in12 = !is.na(unit),
         sci  = stem_occupation_type == "SCIENCE OCCUPATIONS",
         stem = stem_occupation_type %in% c("SCIENCE OCCUPATIONS", "ENGINEERING OCCUPATIONS",
                                            "TECHNOLOGY OCCUPATIONS", "MATHEMATICS OCCUPATIONS"))
fed <- opm |> summarise(agencies12 = sum(headcount[in12]), sci_outside = sum(headcount[!in12 & sci]),
                        stem_outside = sum(headcount[!in12 & stem]), all = sum(headcount), .by = snapshot) |>
  pivot_longer(-snapshot) |> pivot_wider(names_from = snapshot, values_from = value) |>
  mutate(lost_since_mid2023 = mid2023 - now, lost_since_dec2024 = before - now, change_mid2023_dec2024 = before - mid2023,
         lost_2025 = before - dec2025, lost_2026 = dec2025 - now)
write_csv(fed, "outputs/supporting/tables/step1d_us_federal_windows.csv")

# ---- US non-federal --------------------------------------------------------------------------------
us <- read_csv(cfg$job_tally$us_nonfederal_file, show_col_types = FALSE, col_types = cols(.default = "c")) |>
  mutate(lo = coalesce(num(roles_low), 0), hi = coalesce(num(roles_high), lo))
grp_us <- c(university = "Universities", academic_medical = "Universities",
            ffrdc_lab = "Science agencies & research institutes", contractor = "Research contractors")

us_components <- function(fed_col, periods) {
  fl <- setNames(fed[[fed_col]], fed$name)
  nf <- us |> filter(count_in %in% c("central", "high"), period %in% periods) |> mutate(group = grp_us[sector]) |>
    summarise(central_lo = sum(lo[count_in == "central"]), central_hi = sum(hi[count_in == "central"]),
              extra_hi = sum(hi[count_in == "high"]), .by = group)
  bind_rows(
    tibble(group = "Science agencies & research institutes", central_lo = fl["agencies12"], central_hi = fl["agencies12"], extra_hi = 0),
    tibble(group = "Science roles elsewhere in government", central_lo = fl["sci_outside"], central_hi = fl["sci_outside"],
           extra_hi = fl["stem_outside"] - fl["sci_outside"]),
    nf) |>
    summarise(across(c(central_lo, central_hi, extra_hi), sum), .by = group) |> mutate(country = "US")
}
nz_components <- function(tranches) {
  nz |> filter(count_in %in% c("central", "high"), tranche %in% tranches) |> mutate(group = grp_nz[sector]) |>
    summarise(central_lo = sum(lo[count_in == "central"]), central_hi = sum(hi[count_in == "central"]),
              extra_hi = sum(hi[count_in == "high"]), .by = group) |> mutate(country = "NZ")
}
comp <- bind_rows(
  bind_rows(nz_components(unique(nz$tranche)), us_components("lost_since_dec2024", unique(us$period))) |>
    mutate(window = "mid-2023 to 2026"),
  bind_rows(nz_components(unique(nz$tranche)), us_components("lost_since_mid2023", unique(us$period))) |>
    mutate(window = "mid-2023 to 2026, US federal net of 2023-24 hiring"),
  bind_rows(nz_components("post_feb2025"), us_components("lost_since_dec2024", "2025-01 onward")) |>
    mutate(window = "2025 to 2026")) |>
  mutate(high = central_hi + extra_hi, per_million_lo = central_lo / pop[country] * 1e6,
         per_million_high = high / pop[country] * 1e6)
write_csv(comp, "outputs/supporting/tables/step1d_job_loss_components.csv")

tally <- comp |> summarise(central_lo = sum(central_lo), central_hi = sum(central_hi), high = sum(high), .by = c(window, country)) |>
  mutate(population = pop[country], per_million_lo = central_lo / population * 1e6,
         per_million_central_hi = central_hi / population * 1e6, per_million_high = high / population * 1e6,
         us_equivalent_lo = per_million_lo * pop["US"] / 1e6, us_equivalent_high = per_million_high * pop["US"] / 1e6)
write_csv(tally, "outputs/supporting/tables/step1d_job_loss_tally.csv")
tv <- function(w, c, col) tally[[col]][tally$window == w & tally$country == c]
fl <- setNames(fed$lost_since_mid2023, fed$name); fl25 <- setNames(fed$lost_since_dec2024, fed$name)

# ---- checks and notes ------------------------------------------------------------------------------
ss <- nz |> filter(tranche != "post_feb2025")
note("CHECK T1 Save Science Jul-2024 table sums to 349-359: ", sum(ss$lo[ss$tranche == "save_science_2024"]), "-",
     sum(ss$hi[ss$tranche == "save_science_2024"]))
note("CHECK T2 Save Science Feb-2025 update sums to 211: ", sum(ss$lo[ss$tranche == "save_science_2025_update"]))
s3b <- read_csv("outputs/supporting/tables/step3b_opm_science_agencies.csv", show_col_types = FALSE)
ref12 <- -s3b$change[s3b$unit == "Science agencies listed (total)" & s3b$measure == "all_staff"]
note("CHECK T3 12-agency loss Dec 2024 -> now matches step 3b: ", fl25["agencies12"], " vs ", ref12, if (fl25["agencies12"] == ref12) " OK" else " MISMATCH")
note("CHECK T5 OPM totals: Jun 2023 ", fed$mid2023[fed$name == "all"], "; Dec 2024 ", fed$before[fed$name == "all"], "; Aug 2026 ", fed$now[fed$name == "all"])
note("CHECK T4 no US aggregate rows summed: ", sum(us$count_in == "reference_only"), " reference rows excluded")
for (w in unique(tally$window)) {
  note("[", w, "] NZ central ", tv(w, "NZ", "central_lo"), "-", tv(w, "NZ", "central_hi"), " (", round(tv(w, "NZ", "per_million_lo")),
       " per million), high ", tv(w, "NZ", "high"), "; US central ", tv(w, "US", "central_lo"), "-", tv(w, "US", "central_hi"),
       " (", round(tv(w, "US", "per_million_lo")), " per million), high ", tv(w, "US", "high"),
       "; NZ rate x US population = ", round(tv(w, "NZ", "us_equivalent_lo")))
}
note("US federal, Jun 2023 -> Aug 2026: 12 agencies -", fl["agencies12"], "; science occupations outside them -", fl["sci_outside"],
     "; all STEM outside them -", fl["stem_outside"], ". Change Jun 2023 -> Dec 2024 (12 agencies): +",
     fed$change_mid2023_dec2024[fed$name == "agencies12"])
# ---- by period (central low counts; the "mid-2023 to 2026" window) -------------------------------------
per_of <- function(d) case_when(is.na(d) | str_detect(d, "^2023|^2024") ~ "mid-2023 to 2024",
                                str_detect(d, "^2025") ~ "2025", str_detect(d, "^2026") ~ "2026 to date")
pl <- c("mid-2023 to 2024", "2025", "2026 to date")
nz_p <- nz |> filter(count_in == "central") |>
  mutate(per = if_else(tranche == "post_feb2025", per_of(date), "mid-2023 to 2024")) |>
  summarise(n = sum(lo), .by = per) |> mutate(country = "NZ")
us_p <- bind_rows(
  us |> filter(count_in == "central") |> mutate(per = per_of(announce_date)) |> summarise(n = sum(lo), .by = per),
  tibble(per = c("2025", "2026 to date"),
         n = c(sum(fed$lost_2025[fed$name %in% c("agencies12", "sci_outside")]),
               sum(fed$lost_2026[fed$name %in% c("agencies12", "sci_outside")])))) |>
  summarise(n = sum(n), .by = per) |> mutate(country = "US")
bp <- bind_rows(nz_p, us_p) |> complete(country, per = pl, fill = list(n = 0)) |>
  mutate(per = factor(per, levels = pl), per_million = n / pop[country] * 1e6) |>
  group_by(country) |> mutate(share = 100 * n / sum(n)) |> ungroup() |> arrange(country, per)
write_csv(bp, "outputs/supporting/tables/step1d_job_loss_by_period.csv")
note("CHECK T6 period breakdown sums to central total: NZ ", sum(bp$n[bp$country == "NZ"]), " vs ", tv("mid-2023 to 2026", "NZ", "central_lo"),
     "; US ", sum(bp$n[bp$country == "US"]), " vs ", tv("mid-2023 to 2026", "US", "central_lo"))
note("By period (share of central total): ", paste0(bp$country, " ", bp$per, " ", round(bp$share, 1), "%", collapse = "; "))
writeLines(log_lines, "outputs/supporting/validation_report_tally.txt")

# ---- figure 1d: per million people, stacked by group, central bars + high whisker -------------------
lv <- c("Science agencies & research institutes", "Science roles elsewhere in government", "Universities", "Research contractors")
fd <- comp |> filter(window == "mid-2023 to 2026") |> summarise(v = sum(per_million_lo), .by = c(country, group)) |>
  mutate(group = factor(group, levels = rev(lv)),
         country = factor(recode(country, NZ = "New Zealand", US = "United States"),
                          levels = c("United States", "New Zealand")))
wk <- tally |> filter(window == "mid-2023 to 2026") |>
  mutate(country = factor(recode(country, NZ = "New Zealand", US = "United States"),
                          levels = levels(fd$country)))
cols <- c(`Science agencies & research institutes` = "#1b6ca8", `Science roles elsewhere in government` = "#7fb3d5",
          Universities = "#e08214", `Research contractors` = "#bbbbbb")
p <- ggplot(fd, aes(v, country, fill = group)) +
  geom_col(width = 0.55) +
  geom_errorbarh(data = wk, aes(xmin = per_million_lo, xmax = per_million_high, y = country), inherit.aes = FALSE,
                 height = 0.15, linewidth = 0.5) +
  geom_text(data = wk, aes(x = per_million_high, y = country,
                           label = paste0(round(per_million_lo), " per million (", scales::comma(central_lo), " roles)")),
            inherit.aes = FALSE, hjust = -0.05, size = 3.2) +
  scale_fill_manual(values = cols, breaks = lv[1:3], name = NULL) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.25))) +
  labs(x = "Science jobs lost per million people", y = NULL,
       title = "Science jobs lost, mid-2023 to 2026, scaled to population",
       caption = paste0("Bars = central count (lower bound); whisker = high count (adds proposed NZ cuts; US university layoffs not broken down by role,\n",
                        "research contractors, and all STEM occupations outside the 12 science agencies).\n",
                        "Definition follows the Save Science Coalition (2024): all roles at science agencies/institutes, all roles in university\n",
                        "science faculties, science-titled roles elsewhere in government. NZ: Save Science tables + later announced cuts.\n",
                        "US: federal science staff lost Dec 2024 to Aug 2026 (OPM; these agencies grew in 2023-24) + announced university\nand lab layoffs from Jul 2023.")) +
  theme_cowplot(10) + theme(legend.position = "bottom", plot.caption = element_text(hjust = 0, size = 7.5)) +
  guides(fill = guide_legend(nrow = 2))
ggsave("outputs/supporting/figures/fig1d_job_loss_tally.png", p, width = 8, height = 4, dpi = 300, bg = "white")

# ---- figure 1e: same bars, shaded by period ---------------------------------------------------------
fe <- bp |> mutate(country = factor(recode(country, NZ = "New Zealand", US = "United States"), levels = c("United States", "New Zealand")),
                   per = factor(per, levels = rev(pl))) |> arrange(country, desc(per)) |>
  group_by(country) |> mutate(x1 = cumsum(per_million), x0 = x1 - per_million, xm = (x0 + x1) / 2) |> ungroup()
tot <- fe |> summarise(t = sum(per_million), n = sum(n), .by = country)
pcol <- c(`mid-2023 to 2024` = "#c6dbef", `2025` = "#4292c6", `2026 to date` = "#08306b")
pe <- ggplot(fe, aes(per_million, country, fill = per)) +
  geom_col(width = 0.55, position = position_stack(reverse = FALSE)) +
  geom_text(data = fe |> filter(share >= 4), aes(x = xm, label = recode(as.character(per), `mid-2023 to 2024` = "mid-2023 to 2024", `2026 to date` = "2026"),
            colour = per == "mid-2023 to 2024"), size = 3.3, show.legend = FALSE) +
  geom_text(data = fe |> filter(share > 0, share < 4), aes(x = x0, y = as.numeric(country) + 0.36, label = "mid-2023 to 2024"), hjust = 0,
            inherit.aes = FALSE, size = 3.1) +
  geom_text(data = tot, aes(x = t, y = country, label = paste0(round(t), " per million (", scales::comma(n), " roles)")),
            inherit.aes = FALSE, hjust = -0.05, size = 3.2) +
  scale_colour_manual(values = c(`TRUE` = "black", `FALSE` = "white")) +
  scale_fill_manual(values = pcol, breaks = pl, name = NULL, guide = "none") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.25))) +
  labs(x = "Science jobs lost per million people", y = NULL,
       title = "When the science jobs were lost, mid-2023 to 2026",
       caption = paste0("Central counts (as fig 1d bars). 2026 = January to the latest data (Aug 2026 for US federal staff). Thin segments are labelled above the bar.\n",
                        "NZ: both Save Science tables (Jul 2024; Feb 2025 update covering Jul 2024 to Feb 2025) counted as mid-2023 to 2024,\n",
                        "as their lines are undated; later cuts by announcement date. US: federal losses split by OPM snapshot\n",
                        "(Dec 2024, Dec 2025, Aug 2026); university and lab layoffs by announcement date.")) +
  theme_cowplot(10) + theme(legend.position = "bottom", plot.caption = element_text(hjust = 0, size = 7.5))
ggsave("outputs/supporting/figures/fig1e_job_loss_by_period.png", pe, width = 8, height = 3.6, dpi = 300, bg = "white")

# ---- Fig S1: like-for-like net comparison (supplementary) ---------------------------------------------------
# Same method in both countries: official staff counts at two dates, after minus before (hiring and non-renewals
# included). Government science organisations only: NZ research institutes (CRIs + Callaghan Innovation; annual
# reports, step 3c) vs the 12 US federal science agencies (OPM, step 3b/1d). NIWA publishes no staff total.
#   definite  = official staff counts: NZ annual reports June 2023 -> June 2025, plus Callaghan's later PSC count
#               (Mar 2026); US OPM June 2023 -> Aug 2026
#   announced = cuts announced after the last NZ count, not yet in any staff count (light segment):
#               BSI voluntary redundancies (confirmed Feb 2026); Callaghan staff with no confirmed transfer (proposed Jun 2026).
#               "Unclear" rows (AgResearch 40 at risk; pre-merger residual 43) are left out: they may already be in the June 2025 counts.
cri <- read_csv("outputs/supporting/tables/step3c_nz_cri.csv", show_col_types = FALSE) |> filter(!is.na(change))
cal <- cri |> filter(entity == "Callaghan Innovation")
cal_later <- cal$after - cal$latest_psc_fte                       # Jun 2025 -> Mar 2026, PSC Crown entity FTE
nzl <- read_csv("data/processed/science_job_losses_nz.csv", show_col_types = FALSE)
ann <- bind_rows(
  nzl |> filter(str_detect(organisation, "^Bioeconomy Science Institute"), status == "confirmed") |>
    transmute(item = "Bioeconomy Science Institute voluntary redundancies (confirmed, Feb 2026)", n = roles_low),
  nzl |> filter(organisation == "Callaghan Innovation", status == "proposed", date == "2026-06-12") |>
    transmute(item = "Callaghan staff with no confirmed transfer (proposed, Jun 2026)", n = roles_high))
stopifnot(nrow(ann) == 2, length(cal_later) == 1)
ann$org <- c("bsi", "callaghan")
research_units <- c("USDA Agricultural Research Service", "USGS", "NOAA", "NIST", "NIH", "CDC")
us_count <- function(u, snap) sum(opm$headcount[opm$snapshot == snap & opm$unit %in% u])

# One variant of fig S1 = one choice of organisations on each side.
s1_table <- function(nz_rows, nz_ann, us_units, nz_label, us_label) {
  nz_cal <- if ("Callaghan Innovation" %in% nz_rows$entity) cal_later else 0
  tibble(country = c("NZ", "US"), orgs = c(nz_label, us_label),
         window = c(if (nz_cal > 0) "June 2023 to June 2025 (Callaghan to Mar 2026)" else "June 2023 to June 2025", "June 2023 to Aug 2026"),
         before = c(sum(nz_rows$before), us_count(us_units, "mid2023")),
         definite = c(sum(nz_rows$change) - nz_cal, us_count(us_units, "now") - us_count(us_units, "mid2023")),
         announced = c(-sum(nz_ann$n), 0)) |>
    mutate(total = definite + announced, pop = pop[country],
           across(c(definite, announced, total), list(pm = \(x) x / pop * 1e6, pct = \(x) 100 * x / before)),
           lab = recode(country, NZ = "New Zealand", US = "United States"))
}

s1_plot <- function(s1, title, caption) {
  mets <- c(pm = "Staff lost per million people", pct = "Staff lost, % of workforce")
  s1l <- s1 |> select(lab, matches("_(pm|pct)$")) |> pivot_longer(-lab, names_to = c("part", "m"), names_sep = "_") |>
    mutate(value = -value, metric = factor(mets[m], levels = mets), lab = factor(lab, levels = c("United States", "New Zealand")))
  segs <- s1l |> filter(part != "total") |> mutate(part = factor(recode(part, definite = "Definite (official staff counts)", announced = "Announced or proposed"),
                                                     levels = c("Announced or proposed", "Definite (official staff counts)")))
  # labels: definite inside the dark segment, announced inside the pale one, total outside the bar;
  # % panel to one decimal so the parts add up visibly
  fmt <- function(v, m) if_else(m == "pm", sprintf("%.0f", v), sprintf("%.1f%%", v))
  wide <- s1l |> select(lab, metric, m, part, value) |> pivot_wider(names_from = part, values_from = value)
  inside <- bind_rows(
    wide |> filter(announced > 0) |> transmute(lab, metric, x = definite / 2, txt = fmt(definite, m), col = "white"),
    wide |> filter(announced > 0) |> transmute(lab, metric, x = definite + announced / 2, txt = fmt(announced, m), col = "grey15"))
  tots <- wide |> transmute(lab, metric, value = total, txt = fmt(total, m))
  cols <- c(`New Zealand` = "#2a78d6", `United States` = "#6b6b66")
  ggplot(segs, aes(value, lab)) +
    geom_col(aes(fill = interaction(lab, part), linetype = part), width = 0.6, colour = "grey25", linewidth = 0.3) +
    geom_text(data = inside, aes(x, lab, label = txt, colour = col), size = 3.3, fontface = "bold") +
    geom_text(data = tots, aes(value, lab, label = txt), hjust = -0.15, size = 3.4) +
    scale_colour_identity() +
    facet_wrap(~metric, scales = "free_x") +
    scale_fill_manual(values = c(`New Zealand.Definite (official staff counts)` = cols[["New Zealand"]],
                                 `United States.Definite (official staff counts)` = cols[["United States"]],
                                 `New Zealand.Announced or proposed` = alpha(cols[["New Zealand"]], 0.3),
                                 `United States.Announced or proposed` = alpha(cols[["United States"]], 0.3)), guide = "none") +
    scale_linetype_manual(values = c(`Definite (official staff counts)` = "solid", `Announced or proposed` = "22"), name = NULL,
                          breaks = c("Definite (official staff counts)", "Announced or proposed"),
                          guide = guide_legend(override.aes = list(fill = c("grey45", alpha("grey45", 0.3))))) +
    scale_x_continuous(expand = expansion(mult = c(0, 0.25))) +
    labs(title = title,
         subtitle = "Decrease in official staff counts (pre-cuts minus post-cuts); light segment = cuts announced since the last count",
         x = NULL, y = NULL, caption = caption) +
    theme_cowplot(10) + theme(strip.background = element_blank(), strip.text = element_text(face = "bold", size = 10), legend.position = "top",
                              legend.justification = "left", plot.caption = element_text(hjust = 0, size = 7.5), plot.title.position = "plot",
                              plot.caption.position = "plot")
}
s1_note <- function(s1, tag) {
  note("FIG ", tag, " (definite = official counts; announced = not yet counted):")
  for (i in 1:2) note(sprintf("  %s %s: before %s; definite %+.0f (%+.0f per million, %+.1f%%); + announced %+.0f -> total %+.0f per million, %+.1f%%",
    s1$country[i], s1$orgs[i], format(round(s1$before[i]), big.mark = ","), s1$definite[i], s1$definite_pm[i], s1$definite_pct[i],
    s1$announced[i], s1$total_pm[i], s1$total_pct[i]))
}
popcap <- paste0("Populations: NZ ", pop["NZ"] / 1e6, "m, US ", pop["US"] / 1e6, "m.")

# Fig S1: all government science organisations (7 NZ institutes incl. Callaghan; 12 US science agencies)
s1 <- s1_table(cri, ann, names(table(opm$unit)), paste0(nrow(cri), " research institutes (CRIs + Callaghan)"), "12 federal science agencies")
stopifnot(abs(s1$before[2] - fed$mid2023[fed$name == "agencies12"]) < 1)
write_csv(s1, "outputs/supporting/tables/stepS1_net_staff_change_gov_science.csv")
s1_note(s1, "S1 government science organisations")
note(sprintf("  NZ Callaghan PSC count Jun 2025 -> Mar 2026: %+.1f FTE; announced: %s", -cal_later, paste0(ann$item, " ", ann$n, collapse = "; ")))
ps1 <- s1_plot(s1, "Government science staff lost", paste0(
  "NZ: ", s1$orgs[1], ", ", s1$window[1], ". Annual reports and PSC data; NIWA publishes no total; FTE or headcount\n",
  "as each reports; AgResearch from June 2022. Announced: Bioeconomy Science Institute voluntary redundancies (", ann$n[1], ", confirmed Feb 2026);\n",
  "Callaghan staff with no confirmed transfer (", ann$n[2], ", proposed Jun 2026). US: ", s1$orgs[2], ", ", s1$window[2], " (OPM); no later cuts counted.\n", popcap))
ggsave("outputs/supporting/figures/figS1_net_staff_change_gov_science.png", ps1, width = 9, height = 3.8, dpi = 300, bg = "white")

# Fig S2: research-performing organisations only. NZ: the six CRIs (Callaghan, partly a business-innovation funder,
# left out). US: the six agencies that mainly do in-house research (ARS, USGS, NOAA, NIST, NIH, CDC); regulators
# (EPA, FDA), funders (NSF, NIFA), DOE (labs are contractor-run, not in OPM) and NASA left out.
s2 <- s1_table(cri |> filter(entity != "Callaghan Innovation"), ann |> filter(org == "bsi"), research_units,
               paste0(nrow(cri) - 1, " Crown research institutes"), paste0(length(research_units), " research-performing federal agencies"))
write_csv(s2, "outputs/supporting/tables/stepS2_net_staff_change_research_orgs.csv")
s1_note(s2, "S2 research-performing organisations")
ps2 <- s1_plot(s2, "Government research-organisation staff lost", paste0(
  "NZ: ", s2$orgs[1], " (Scion, GNS, ESR, Manaaki Whenua, Plant & Food, AgResearch), ", s2$window[1], ". Annual reports; NIWA publishes no total;\n",
  "FTE or headcount as each reports; AgResearch from June 2022. Announced: Bioeconomy Science Institute voluntary redundancies (", ann$n[1], ", confirmed Feb 2026).\n",
  "US: ", s2$orgs[2], " (USDA ARS, USGS, NOAA, NIST, NIH, CDC), ", s2$window[2], " (OPM); no later cuts counted.\n", popcap))
ggsave("outputs/supporting/figures/figS2_net_staff_change_research_orgs.png", ps2, width = 9, height = 3.8, dpi = 300, bg = "white")
writeLines(log_lines, "outputs/supporting/validation_report_tally.txt")
# panels for the article figures (assembled in 19_article_figures.R)
saveRDS(list(by_sector = p, by_period = pe, s1 = ps1, s2 = ps2, wk = wk), "data/processed/ggplot_job_losses.rds")
