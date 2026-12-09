# Methodology

This document describes how the dataset was built, how it was checked, and what the analysis does and does not show. Column definitions are in [`data_dictionary.md`](data_dictionary.md).

## 1. Purpose and scope

The dataset brings together two things for Thailand:

1. the retail **Ft** (the fuel-cost-related adjustment to the electricity tariff), published by the Energy Regulatory Commission (ERC), and
2. the annual **generation mix** by fuel, published by the Energy Policy and Planning Office (EPPO).

Thailand has no public day-ahead or wholesale spot electricity price. Ft is therefore used as the available price-related signal. It is **not** the electricity price: the retail price also includes the base tariff and VAT.

## 2. Ft

### 2.1 Source and extraction

ERC publishes a table of retail Ft by billing period at `https://www.erc.or.th/th/automatic`. The script `R/04_scrape_ft.R` reads the table from the page's HTML. The raw HTML is saved unchanged in `data/raw/erc/`, so every processed value can be traced back to the page as it was at the snapshot date (2026-12-05).

The script makes one request per run and identifies itself with a contact address. Please check ERC's terms of use before re-running it at scale.

### 2.2 Parsing

- ERC labels periods in Thai with Buddhist Era years. Years are converted to Gregorian by subtracting 543.
- A label such as "May - August 2569" becomes `start_month = 2026-05-01` and `end_month = 2026-08-01`. A single-month label has the same start and end.
- The different dash characters ERC uses are normalised before parsing.
- Footnote asterisks on a period label are counted and mapped to a short description (see the data dictionary). The asterisks are then removed from the label.
- For Jan-Apr 2023 ERC prints two values (residential and other user types). The residential value is the main series (`ft_satang_per_kwh`); the other value is kept in `ft_other_types`.

### 2.3 Checks (the script stops on failure unless stated)

1. At least 49 periods are found (the number in the 2026-12-05 snapshot; the table only grows). This guards against a layout change silently dropping rows.
2. No period start is missing or duplicated, and no Ft value is missing.
3. For each period, the change in Ft from the previous period equals the "change" column printed by ERC (tolerance 0.011 satang). This catches both parsing errors and transcription errors.
4. Periods are contiguous: each starts the month after the previous one ends.
5. The same change check is run on the non-residential series. A mismatch **does not stop the script**; it is written to `ft_source_inconsistencies.csv`. One case exists (Jan-Apr 2023), and it is a discrepancy in ERC's own table.

### 2.4 Monthly and annual series

Each period is expanded to its months (`ft_monthly.csv`). The annual value is the simple average of the 12 monthly values (`ft_annual.csv`), so a period counts in proportion to its number of months.

This average is **not weighted by electricity consumption**, and it is the average of the *rate*, not of what consumers paid. Years are flagged as full (12 months of Ft) and complete (full, and over at the snapshot date). 2011 is partial because the ERC series starts in July 2011. 2026 has Ft for all months but is not finished, and generation data for 2026 is not yet published.

## 3. Generation

### 3.1 Source and extraction

Generation comes from EPPO's open API (endpoint `electricity/power-generation-classified-by-fuel-type/year`), which needs a key issued by EPPO. `R/02_fetch_eppo_api.R` exchanges the key for a short-lived access token, requests 2010-2025, and stores the raw JSON response unchanged in `data/raw/eppo/`. The key itself is read from an environment variable and is never stored in the repository. `R/03_build_generation.R` reads the latest stored JSON and builds `generation_annual.csv`, so the tables can be rebuilt without a key.

The API returns several sections for each year. The script uses the yearly totals (period 99) of section 1.1 (GWh) and section 2.1 (share, %). Fuel oil and diesel are added to an oil total, because the API does not report one.

EPPO also offers a downloadable table (Table 5.2-4Y, "Power Generation Classified by Fuel Type (Detail)", xlsx, 1986-2025, compiled from EGAT, MEA and PEA data). It is stored in `data/raw/eppo/` and read by `R/01_read_eppo_xlsx.R` into `generation_annual_xlsx.csv`. It is used as a second EPPO channel to check the API values, and it has a longer history and separates lignite from coal.

### 3.2 Checks

On the API data (the script stops on failure unless stated):

1. Years are unique and contiguous, sections 1.1 and 2.1 cover the same years, and the unit of section 1.1 is GWh.
2. The seven fuel categories sum to EPPO's reported total. A difference above 0.5% stops the script; a difference above 1 GWh is reported. None was found in 2010-2025.
3. EPPO's share values (section 2.1) match the shares recomputed from GWh for gas and renewable (tolerance 0.01 percentage points).

On the xlsx table (`R/01_read_eppo_xlsx.R`): the same sum check, plus the consistency of EPPO's lignite-and-coal subtotal and of its share block (tolerance 0.001 percentage points). Three years (1999-2001) have category sums that differ from the total by more than 1 GWh; the largest is 91.7 GWh (0.09%). They are recorded in `generation_source_inconsistencies.csv` and lie before the analysis window.

Cross-check between the two EPPO channels: for 2010-2025, `R/03_build_generation.R` compares the API values with the xlsx values for gas, coal and lignite, fuel oil, diesel, hydropower, imports, renewable energy and total. No difference exceeds 0.0001 GWh in any category (see `api_vs_xlsx_check.csv`). Both channels are EPPO's, so this shows that they agree and that the extraction is correct. It is not a comparison with another organisation's figures.

### 3.3 Definitions of "renewable"

"Renewable share" depends strongly on definition, so three shares are provided rather than one:

| Variable | Definition |
|---|---|
| `pct_re_excl_hydro` | EPPO's "Renewable Energy" category divided by total. Domestic hydropower is a separate EPPO category and is excluded here |
| `pct_re_incl_domestic_hydro` | "Renewable Energy" plus domestic hydropower, divided by total |
| `pct_imported` | Imported electricity divided by total |

Imports are shown separately and are **not** counted as renewable. EPPO does not state the fuel or origin of imported electricity in this table, so classifying it would be a guess.

EPPO's data does not list which technologies belong to "Renewable Energy". The EPPO xlsx table also notes that VSPP (very small power producers) data exist since January 2010, which may affect the comparability of the renewable series across 2010. The analysis window starts in 2012.

## 4. Joining Ft and generation

The two sources are joined by calendar year. Only **complete years** are kept: 2012-2025, which gives 14 observations. 2011 is excluded because Ft covers only half the year, and 2026 is excluded because the year has not finished.

Resolution is a limitation. Ft changes up to three times a year while generation is available only annually, so annual averaging hides within-year movement.

## 5. Analysis

The analysis is descriptive:

- a time series of Ft with policy-footnote periods shaded (Figure 1);
- the generation mix by year (Figure 2);
- scatter plots of annual Ft against the gas share and against the renewable share, each with a Pearson correlation (Figure 3).

The merge script also prints correlations of Ft with the renewable share including domestic hydro and with the import share.

With 14 points, no control variables and series that both trend over time, the correlations are shown as a description of the data. They are not estimates of the effect of the generation mix on Ft. Other factors that are not in this dataset (for example fuel prices and policy decisions) may matter, and the dataset does not test them.

## 6. Reproducibility

- Raw files (ERC HTML, EPPO API response and EPPO workbook) are kept unchanged, and processed files are produced only by scripts in `R/`.
- `run_all.R` runs the pipeline in order from the repository root. The step that calls the EPPO API is skipped by default, because it needs a personal key; the tables are then built from the stored JSON.
- The scripts stop with an error when a validation check fails, rather than writing partial output.
- The ERC scraper downloads the live page by default. Set `html_file` in `R/04_scrape_ft.R` to the stored snapshot to reproduce the exact Ft values used here.

## 7. Updating

- **Ft:** a new period is announced about three times a year (January, May, September). Re-run `R/04_scrape_ft.R`, check the output of the validation steps, and update `snapshot_date` in the script.
- **Generation:** save your EPPO key as `EPPO_AUTH` in a `.Renviron` file in the repository root (this file must stay out of git). Run `R/02_fetch_eppo_api.R`, adjusting `end_year` if needed, then `R/03_build_generation.R`. The newest JSON in `data/raw/eppo/` is used.
