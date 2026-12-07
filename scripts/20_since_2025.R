# Step 9: what has happened since January 2025, NZ vs US. All statistics here.
#
# Less certain than steps 1-8: budgets not final, preliminary obligations, announced cuts, survey indicators.
# Every indicator carries a confidence label:
# The label describes the number itself, not the source (rule set 2026-10-28):
#   official    = the agency's or funder's own final figure (OPM, BLS, Stats NZ, MoE, NIH award counts, MBIE round results)
#   preliminary = the agency's or funder's own figure, subject to revision (FY2025 obligations, latest BLS months)
#   announced   = a stated plan or expectation not yet carried out (budgets, expected grant numbers and success rates, cuts)
#   estimate    = data from a university association, a grant tracker (Grant Witness), or a news report, or calculated from their figures
#
# Inputs : outputs/supporting/tables (steps 1-8), data/processed (BLS, BED),
#          data/manual/since2025_indicators.csv (researched indicators with sources; fig_key marks those in fig 9)
# Outputs: outputs/supporting/tables/step9_since2025_fig.csv (indicators in fig 9), outputs/supporting/tables/step9_since2025_all.csv,
#          outputs/supporting/figures/fig9_since_2025.png, outputs/supporting/validation_report_since2025.txt
#
# Run from the repository root:  Rscript scripts/20_since_2025.R

suppressPackageStartupMessages({ library(tidyverse); library(cowplot) })
log_lines <- character(); note <- function(...) { s <- paste0(...); message(s); log_lines <<- c(log_lines, s) }
T <- function(f) read_csv(file.path("outputs", "supporting", "tables", paste0(f, ".csv")), show_col_types = FALSE)
pct <- function(a, b) 100 * (a / b - 1)
mlab <- function(d) format(as.Date(d), "%b %Y")

# ---- indicators computed from the main analysis ---------------------------------------------------------
bls <- read_csv("data/processed/bls_ces_monthly.csv", show_col_types = FALSE) |> mutate(date = as.Date(date))
bed <- read_csv("data/processed/nz_bed_filled_jobs.csv", show_col_types = FALSE) |> mutate(date = as.Date(date))
since <- function(d, from) { x <- d |> arrange(date); b <- x$value[x$date == as.Date(from)]; l <- tail(x, 1)
  tibble(from_val = b, to_val = l$value, to_date = l$date, pct = pct(l$value, b), prelim = "preliminary" %in% names(l) && isTRUE(l$preliminary)) }
b_series <- function(id) since(bls |> filter(series_id == id), "2024-12-01")
n_series <- function(ind) since(bed |> filter(industry == ind) |> transmute(date, value = filled_jobs), "2024-12-01")

opm <- T("step3b_opm_science_agencies")
uni <- T("step1a_nz_university_staff") |> filter(measure == "FTE", row == "All university staff")
bud <- T("step7_nz_budget_by_class")
usr <- T("step7_us_federal_research_by_series")
phd <- T("step1c_phd_students")
rec <- read_csv("data/manual/us_phd_recent_indicators.csv", show_col_types = FALSE)
nzb <- function(cl, y) bud$usd_ppp_m[bud$class == cl & bud$start_year == y]
usb <- function(s, y) usr$usd_ppp_m[usr$series == s & usr$fiscal_year == y]
ph <- function(g, y, ctry = "New Zealand") phd$value[phd$country == ctry & phd$group == g & phd$year == y]
phr <- read_csv("data/processed/phd_students.csv", show_col_types = FALSE)   # US first-time full-time doctoral students (GSS Table 1-10)
ft <- function(y) phr$value[phr$country == "US" & phr$measure == "first-time full-time doctoral students, SEH" & phr$year == y]
rv <- function(ind, org = NULL) { x <- rec |> filter(indicator == ind); if (!is.null(org)) x <- x |> filter(str_detect(source_org, org)); x$value_pct[1] }

bu <- b_series("CES6561130001"); br <- b_series("CES6054170001")
nr <- n_series("Professional, Scientific and Technical Services")
comp <- tribble(
  ~key, ~country, ~pct, ~what, ~confidence,
  "gov_sci_staff", "US", opm$pct_change[opm$unit == "Science agencies listed (total)" & opm$measure == "all_staff"],
     "12 federal science agencies, staff, Dec 2024 to Aug 2026 (OPM)", "official",
  "uni_staff", "NZ", pct(uni$y2025, uni$y2024), "All university staff FTE, 2024 to 2025 (MoE)", "official",
  "uni_staff", "US", bu$pct, paste0("Private universities, employment, Dec 2024 to ", mlab(bu$to_date), " (BLS)"),
     if (bu$prelim) "preliminary" else "official",
  "rd_services", "NZ", nr$pct, paste0("Prof., scientific & technical services jobs, Dec 2024 to ", mlab(nr$to_date), " qtr (Stats NZ)"), "official",
  "rd_services", "US", br$pct, paste0("Scientific R&D services employment, Dec 2024 to ", mlab(br$to_date), " (BLS)"),
     if (br$prelim) "preliminary" else "official",
  "gov_research", "NZ", pct(nzb("Research funding (classes 1-5)", 2025), nzb("Research funding (classes 1-5)", 2024)),
     "Government research funds, 2024/25 to 2025/26 (Treasury estimated actual), real", "preliminary",   # one year, as the US
  "gov_research", "US", pct(usb("All federal research", 2025), usb("All federal research", 2024)),
     "Federal research obligations, FY2024 to FY2025, real", "preliminary",
  "health", "NZ", pct(nzb("Health research (mixed)", 2025), nzb("Health research (mixed)", 2024)),
     "Health Research Fund, 2024/25 to 2025/26 (Treasury estimated actual), real", "preliminary",   # one year, as the US
  "health", "US", pct(usb("NIH", 2025), usb("NIH", 2024)), "NIH research obligations, FY2024 to FY2025, real", "preliminary",
  "phd_domestic", "NZ", pct(ph("Domestic", 2025), ph("Domestic", 2024)), "Domestic doctoral students, 2024 to 2025 (Education Counts)", "official",
  "phd_domestic", "US", pct(ph("Domestic", 2025, "United States"), ph("Domestic", 2024, "United States")),
     "Domestic doctoral students (citizens and permanent residents), science, engineering and health, fall 2024 to fall 2025 (NCSES GSS)", "official",
  "phd_intl", "NZ", pct(ph("International", 2025), ph("International", 2024)), "International doctoral students, 2024 to 2025 (Education Counts)", "official",
  "phd_intl", "US", pct(ph("International", 2025, "United States"), ph("International", 2024, "United States")),
     "International doctoral students (temporary visas), science, engineering and health, fall 2024 to fall 2025 (NCSES GSS)", "official",
  "phd_new", "US", pct(ft(2025), ft(2024)), "First-time full-time doctoral students, science, engineering and health, fall 2024 to fall 2025 (NCSES GSS)", "official",
  "phd_offers", "US", rv("PhD admissions (offers)"), "PhD offers, fall 2026 (55 AAU universities)", "estimate")

man <- read_csv("data/manual/since2025_indicators.csv", show_col_types = FALSE)
manf <- man |> filter(!is.na(fig_key), fig_key != "s2_only") |>   # s2_only: listed in Table S9, not plotted
  transmute(key = fig_key, country, pct = pct_change, confidence,
            what = paste0(indicator, ", ", period, " vs ", comparison))
# Say exactly what each manual row measures, where it differs from the main figures (see also `vs_main` below)
mz <- function(y) bud$nzd_m[bud$class == "Investigator-led (basic)" & bud$start_year == y]
manf <- manf |> mutate(what = case_when(
  key == "basic_funding" & country == "NZ" ~ "Marsden Fund money for NEW grants (3-year contract value), 2026 round vs 2025 round (~NZ$80.3m), nominal",
  key == "basic_funding" & country == "US" ~ "NSF research obligations (Grant Witness tally), FY2026 vs FY2025 (US$8.3bn), nominal",
  key == "gov_sci_staff" & country == "NZ" ~ "Bioeconomy Science Institute: 134 voluntary redundancies (Feb 2026) / 2,300 staff; one cut round, not net staff change",
  TRUE ~ what))
ind <- bind_rows(comp, manf)

# How each fig 9 row relates to the main figures (same topic, different measure or period)
vs_main <- c(
  basic_funding = paste0("Fig 7a/7c show ANNUAL spending. NZ: the Marsden appropriation pays three overlapping 3-year rounds, so it falls later and slower ",
                         sprintf("(NZ$%.1fm -> NZ$%.1fm in 2026/27, %+.1f%% nominal; NZ$55.8m, -29%%, from 2028/29). ", mz(2025), mz(2026), pct(mz(2026), mz(2025))),
                         "Its ~20% fall since 2018/19 in fig 7a is mostly inflation on a flat amount. US: Grant Witness counts NSF research obligations ",
                         sprintf("more broadly than NCSES (FY2025 US$8.3bn vs US$%.1fbn in fig 7c).", usr$usd_m[usr$series == "NSF" & usr$fiscal_year == 2025] / 1000)),
  gov_research = sprintf("Same series as fig 7a/7c total, shorter window. NZ's earlier fall (2023/24 -> 2024/25, %+.1f%% real) predates 2025 and is not counted here; both one year: NZ 2024/25 to 2025/26 (estimated actual), US FY2024 to FY2025.",
                         pct(nzb("Research funding (classes 1-5)", 2024), nzb("Research funding (classes 1-5)", 2023))),
  health = "Same series as fig 7a (Health Research Fund) and fig 7c (NIH), one year: NZ 2024/25 to 2025/26 (estimated actual), US FY2024 to FY2025.",
  gov_sci_staff = "US = net staff change at 12 agencies (fig 3b). NZ = one announced cut round at one institute; net change for NZ research organisations is in fig 3c (from June 2023) and fig 1e.",
  rd_services = "NZ industry is broad (incl. legal, accounting, engineering; fig 3); US is scientific R&D services only.",
  uni_staff = "NZ all universities, FTE, annual (fig 1); US private colleges and universities only, monthly BLS (public ones count as state government).",
  phd_domestic = "Same measure in both: enrolled doctoral students (NZ all fields, any time in year; US science, engineering and health, fall); also fig 6.",
  phd_intl = "Same measure in both: enrolled international doctoral students (NZ all fields; US science, engineering and health); also fig 6.",
  phd_new = "US only; NZ does not publish annual counts of new doctoral students.",
  grants_new_1 = "No main-figure counterpart. Investigator-led funders, as fig 7 pairs Marsden with NSF.",
  grants_new_2 = "No main-figure counterpart. Health research funders, as fig 7 pairs HRC with NIH. NIH fall partly reflects multi-year up-front funding (fewer, larger awards).",
  success_rate = "No main-figure counterpart. NZ 2026 rate derived (76 expected grants / 1,021 EOIs).",
  phd_offers = "US only; no NZ equivalent published; offers for fall 2026, a different year and stage from phd_new.")
ind <- ind |> mutate(vs_main = vs_main[key],
                     split_dom = rv("First-time full-time doctoral students, US citizens and permanent residents"),
                     split_int = rv("First-time full-time doctoral students, temporary visa holders"))

labels <- c(gov_sci_staff = "Government science staff (NZ: one cut round; US: net change)", uni_staff = "University staff (NZ all; US private only)",
            rd_services = "Research & technical services employment (NZ broader)", gov_research = "Government research funding (annual, real)",
            basic_funding = "Basic research: money for new grants", health = "Health research funding (annual, real)",
            grants_new_1 = "New grants: Marsden (NZ), NSF (US)", grants_new_2 = "New health research grants: HRC (NZ), NIH (US)",
            success_rate = "Grant success rate (relative change)", phd_domestic = "PhD pipeline: domestic doctoral students",
            phd_intl = "PhD pipeline: international doctoral students", phd_new = "PhD pipeline: new doctoral students (US)",
            phd_offers = "PhD pipeline: offers for fall 2026 (US)")
grp <- c(gov_sci_staff = "Jobs", uni_staff = "Jobs", rd_services = "Jobs", gov_research = "Funding", basic_funding = "Funding",
         health = "Funding", grants_new_1 = "Grants", grants_new_2 = "Grants", success_rate = "Grants",
         phd_domestic = "PhD pipeline", phd_intl = "PhD pipeline", phd_new = "PhD pipeline", phd_offers = "PhD pipeline")
ind <- ind |> mutate(indicator = labels[key], group = factor(grp[key], levels = c("Jobs", "Funding", "Grants", "PhD pipeline")),
                     country = factor(recode(country, NZ = "New Zealand", US = "United States"), levels = c("New Zealand", "United States")),
                     confidence = factor(confidence, levels = c("official", "preliminary", "announced", "estimate")))
write_csv(ind |> arrange(group, key, country), "outputs/supporting/tables/step9_since2025_fig.csv")
write_csv(man, "outputs/supporting/tables/step9_since2025_all.csv")

# ---- checks and notes -------------------------------------------------------------------------------------
note("CHECK S1 every figure row has a value: ", sum(is.na(ind$pct)), " missing")
note("CHECK S2 every researched row has a source URL: ", sum(is.na(man$source_url)), " missing of ", nrow(man))
note("CHECK S3 confidence labels valid: ", all(!is.na(ind$confidence)))
tally <- T("step1d_job_loss_tally") |> filter(window == "2025 to 2026")
note("Science jobs lost since 2025, per million people: NZ ", round(tally$per_million_lo[tally$country == "NZ"]),
     "; US ", round(tally$per_million_lo[tally$country == "US"]), " (step 1d)")
for (i in seq_len(nrow(ind))) note(sprintf("  %-13s %-46s %-13s %+6.1f%%  [%s] %s", ind$group[i], ind$indicator[i], ind$country[i],
                                           ind$pct[i], ind$confidence[i], ind$what[i]))
writeLines(c(paste("Run:", format(Sys.time(), tz = "UTC", usetz = TRUE)), log_lines), "outputs/supporting/validation_report_since2025.txt")

# ---- figure 9: paired dot chart, NZ left / US right, same x scale ---------------------------------------
lv <- rev(names(labels))
fd <- ind |> mutate(indicator = factor(indicator, levels = labels[lv]))
xr <- range(fd$pct); xr <- c(floor(min(xr[1], 0) / 10) * 10, ceiling(max(xr[2], 0) / 10) * 10)
shp <- c(official = 16, preliminary = 17, announced = 15, estimate = 1)
f9 <- ggplot(fd, aes(pct, indicator)) +
  geom_vline(xintercept = 0, colour = "grey55", linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = pct, yend = indicator, colour = country), linewidth = 0.6, show.legend = FALSE) +
  geom_point(aes(shape = confidence, colour = country), size = 3) +
  geom_text(aes(label = if_else(abs(pct) < 0.5, "0%", sprintf("%+.0f%%", pct)), hjust = if_else(pct < 0, 1.35, -0.35)), size = 2.9) +
  geom_text(data = \(x) filter(x, key == "phd_new", country == "United States"),
            aes(x = pct - 13, label = sprintf("domestic %+.1f%%\ninternational %+.1f%%", split_dom, split_int)),
            hjust = 1, size = 2.5, lineheight = 0.9, colour = "grey30") +
  facet_grid(group ~ country, scales = "free_y", space = "free_y") +
  scale_shape_manual(values = shp, drop = FALSE, name = NULL) +
  scale_colour_manual(values = c(`New Zealand` = "#2a78d6", `United States` = "#6b6b66"), guide = "none") +
  scale_x_continuous(limits = xr + c(-8, 8), breaks = seq(-100, 100, 20), labels = \(x) sprintf("%+.0f%%", x)) +
  labs(title = "Since January 2025: what we know, and how firmly",
       subtitle = "% change since 2025 (or the latest comparable round). Marker shape = confidence. Same scale for both countries.",
       x = "% change", y = NULL,
       caption = paste0("Periods and measures differ by indicator; step9_since2025_fig.csv gives each one and how it relates to the main figures (column vs_main).\n",
                        "Annual funding: NZ 2024/25 to 2025/26 (estimated actual), US FY2024 to FY2025 obligations, both real; same series as figs 7a/7c over a shorter window.\n",
                        "Basic research: money for NEW grants only, nominal (NZ Marsden 2026 round vs 2025; US NSF obligations FY2026 vs FY2025). New-grant money falls first;\n",
                        "annual Marsden spending (fig 7a) falls more slowly because it also pays grants from earlier rounds, reaching NZ$55.8m (-29%) from 2028/29.\n",
                        "Grants: NZ Marsden 2026 (expected) vs 2025, Endeavour 2025 vs 2024; US NIH competing awards FY2025 vs FY2024, NSF awards FY2026 vs FY2025.\nScience jobs cut since Feb 2025: NZ ", round(tally$per_million_lo[tally$country == "NZ"]),
                        " per million people, US ", round(tally$per_million_lo[tally$country == "US"]), " (fig 1e).\n",
                        "Sources: OPM, BLS, Stats NZ BED, MoE, Treasury, NCSES, NIH, NSF/AIP, Royal Society Te Aparangi, MBIE, PSA, AAU.")) +
  theme_cowplot(10) + background_grid(major = "x", colour.major = "grey92") +
  theme(legend.position = "top", strip.background = element_blank(), strip.text = element_text(face = "bold"),
        strip.text.y = element_text(angle = 0, hjust = 0), plot.title.position = "plot", plot.caption.position = "plot",
        plot.caption = element_text(hjust = 0, size = 7.5), panel.spacing.y = unit(0.8, "lines"))
saveRDS(f9, "data/processed/ggplot_since2025.rds")
ggsave("outputs/supporting/figures/fig9_since_2025.png", f9, width = 11, height = 7.5, dpi = 300, bg = "white")
message("Done (since 2025).")
