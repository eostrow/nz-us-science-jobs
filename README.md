# Science jobs and funding in New Zealand and the United States, 2016–2026

Code and data behind the figures and supplementary tables in Ostrowski, E. (in preparation),
a comparison of science jobs and research funding in New Zealand and the United States, written for the *NZ Science Review*.

Python downloads the public data and reshapes them. All statistics and figures are computed in R
(tidyverse, ggplot2, cowplot).

## Contents

| Path | Contents |
|---|---|
| `outputs/article/figures/` | Article figures (Figs 1–9, S1–S4) |
| `outputs/article/tables/` | Supplementary tables (S1–S9) as CSV; Tables S5–S7 also as Word |
| `outputs/article/captions.md` | Figure legends and table captions |
| `outputs/article/data_sources.md` | Data sources for each figure (for the Methods) |
| `outputs/supporting/` | Intermediate tables, exploratory figures and validation reports from each analysis script |
| `data/manual/` | Tables built by hand from reports and web pages, with one source per row |
| `data/raw/MANIFEST.csv` | Every downloaded file, with source URL, retrieval date, size and SHA-256 |
| `data/raw/sources/SOURCES.csv` | Every web page or report cited in `data/manual/`, with its archived copy and SHA-256 |
| `scripts/` | Pipeline scripts, run in order by `run_all.sh` |
| `config.json` | All parameters: years, URLs, IPEDS codes, Carnegie classes, agency lists |
| `docs/DATA_BY_ARTICLE_FIGURE.md` | The datasets, tables, files and scripts behind each figure, table and number in the article |
| `NOTES.md` | Methods notes: definitions, counting rules, category matches and checks |

## Reproducing the results

Requirements: Python 3 (tested with 3.13), R (tested with 4.3.3) and poppler (`pdftotext`).

```bash
pip install -r requirements.txt
Rscript -e 'install.packages(c("tidyverse", "cowplot", "jsonlite", "scales"))'
./run_all.sh
```

The raw data (about 650 MB) are not stored in this repository. `run_all.sh` first runs `scripts/00_download.py`, which
downloads every input into `data/raw/`. That includes the archived copies of cited web pages, fetched from the Internet Archive.
`scripts/01_check_inputs.py` then compares each file with the checksum recorded in the manifests and stops if any file is missing
or different. The recorded checksums are those of the files used for the published results. The download script never
overwrites them: it checks each new download against them and warns if a publisher has changed a file since.

- `./run_all.sh --offline` uses only files already in `data/raw/`.
- `./run_all.sh --refresh` downloads everything again and records the new checksums (`00_download.py --update-manifest`).
  Publishers revise some series (for example BLS employment and provisional IPEDS files), so refreshed data can give
  slightly different numbers. Use it only to update the analysis deliberately.
- `./run_all.sh --accept-changed` continues when downloaded data differ from the recorded versions, for example after a
  publisher releases revised IPEDS files or the OECD revises its data. The check lists the files that differ, and results
  may then differ slightly from the published ones.
- `SOURCES_OPTIONAL=1 ./run_all.sh` reports missing archived web pages without stopping.

Copies of cited web pages and reports are checked too, but a copy that differs from the recorded one is reported rather
than fatal: live pages change from one download to the next, and the values taken from them are already recorded in
`data/manual/`. If a download fails (some publishers refuse automated requests), the script tries the Internet Archive and
then lists the files to download by hand.

The scripts in `scripts/` are numbered in the order they run (`00_download.py` to `24_article_figures.R`), so they can also be
run one at a time in that order instead of through `run_all.sh`. Unnumbered scripts are helpers.

Each analysis script writes a validation report to `outputs/supporting/` and stops if a check fails.

## Scripts behind each article figure and table

| Output | Scripts |
|---|---|
| Fig 1, Fig S1, Table S1 (R&D spending as % of GDP) | `23_rd_intensity.R` |
| Fig 2, Table S2 (science job losses) | `16_extract_save_science.py`, `08_extract_opm.py`, `17_job_loss_tally.R` |
| Fig 3, Table S3 (government science jobs) | `08_extract_opm.py`, `17_job_loss_tally.R` |
| Fig 4, Table S4, Fig S2 (university staff) | `02_extract_nz.py`, `03_extract_us_ipeds.py`, `07_staff_analysis.R` |
| Fig 5, Fig S3, Tables S5–S7 (full-time employment) | `21_extract_fractional.py`, `22_fractional_appointments.R` |
| Fig 6 (doctoral students) | `18_extract_phd.py`, `19_phd_pipeline.R` |
| Fig 7, Table S8 (research funding) | `05_filter_nz_budget.py`, `06_extract_funding.py`, `14_funding_analysis.R` |
| Fig 8, Table S9 (changes since January 2025) | `20_since_2025.R` |
| Fig 9, Fig S4 (government science workforce) | `08_extract_opm.py`, `09_opm_analysis.R`, `10_nz_workforce_analysis.R` |

`scripts/24_article_figures.R` assembles the article figures from panels saved by these scripts and writes the captions.
`scripts/make_tables_docx.js` builds the Word version of Tables S5–S7 (needs Node.js and the `docx` package; not run by `run_all.sh`).
`docs/DATA_BY_ARTICLE_FIGURE.md` lists the input files for each figure and table.

## License

Code: MIT (`LICENSE`). Figures, tables and the hand-built data in `data/manual/`: CC BY 4.0 (`outputs/LICENSE.md`).
The underlying public data remain subject to their publishers' terms.
