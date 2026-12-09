# Thailand Electricity Tariff (Ft) and Generation Mix: an open dataset

An open, reproducible dataset of Thailand's retail Ft (the fuel-cost adjustment in the electricity tariff) from 2011, joined to the annual generation mix from 2010, with validation checks and a descriptive look at how the two relate.

**Status:** v0.1, work in progress. Feedback is welcome (see Contact).

## 1\. Overview

Thailand has no public day-ahead or wholesale spot electricity price, so there is no market price series to put next to the generation mix. This project builds what is publicly available: the ERC's published Ft by billing period, the EPPO's generation by fuel, and a joined annual table for 2012-2025 (14 years).

What it provides:

* a clean, machine-readable Ft series (by period, month and year), with policy footnotes from ERC kept as data;
* annual generation by fuel and derived shares, with three definitions of renewable share;
* automated checks, including two places where the source tables are internally inconsistent;
* scripts that rebuild everything from the stored raw files.

**Ft is not the electricity price.** It is one component of the tariff. See Limitations.

## 2\. Tools \& Technologies

R, with `dplyr`, `readr`, `readxl`, `tidyr`, `lubridate` (data handling), `rvest` (reading the ERC table), `httr2` and `jsonlite` (EPPO API), `ggplot2` and `ggrepel` (figures), and Git/GitHub. R was chosen because it is the language I work in most comfortably.

## 3\. Data Sources

|Data|Source|Access|Snapshot|
|-|-|-|-|
|Retail Ft by billing period|Energy Regulatory Commission (ERC), https://www.erc.or.th/th/automatic|HTML table, read by script. Raw HTML saved in `data/raw/erc/`|2026-12-05|
|Generation by fuel, yearly (GWh), 2010-2025|Energy Policy and Planning Office (EPPO) open API|Fetched with a personal key; raw JSON saved in `data/raw/eppo/`|Updated 2026-12-08|
|Generation by fuel, yearly (GWh), 1986-2025 (cross-check)|EPPO Table 5.2-4Y, compiled from EGAT, MEA and PEA data|File downloaded from EPPO; saved in `data/raw/eppo/`|Updated 2026-12-04|

The EPPO API requires a key issued by EPPO. The downloadable table is kept as a cross-check and for the longer history. For 2010-2025 the two agree (section 6).

## 4\. Dataset Contents

All files are in `data/processed/`. Columns are described in [`docs/data\_dictionary.md`](docs/data_dictionary.md).

|File|One row is|Rows|
|-|-|-|
|`ft\_periods.csv`|one Ft billing period as announced by ERC|49|
|`ft\_monthly.csv`|one month (2011-07 to 2026-12)|186|
|`ft\_annual.csv`|one calendar year|16|
|`generation\_annual.csv`|one calendar year (2010-2025), from the EPPO API|16|
|`generation\_annual\_xlsx.csv`|one calendar year (1986-2025), from the EPPO xlsx table|40|
|`api\_vs\_xlsx\_check.csv`|one calendar year; API minus xlsx, in GWh|16|
|`thailand\_ft\_generation\_annual.csv`|one complete year (2012-2025), Ft joined to generation|14|
|`ft\_source\_inconsistencies.csv`|a period where ERC's own table is inconsistent|1|
|`generation\_source\_inconsistencies.csv`|a year where the xlsx table's categories do not sum to its total|3|

## 5\. Methodology

In short: Ft periods are parsed from ERC's table (Buddhist Era years converted to Gregorian), expanded to months, and averaged by calendar year. Generation shares are computed from EPPO's GWh values. The two are joined by year for complete years only.

Full details, including the definitions of renewable share, are in [`docs/methodology.md`](docs/methodology.md).

## 6\. Data Quality \& Validation

Checks run inside the scripts. Most stop the run with an error if they fail.

**Ft (ERC)**

* at least 49 periods are found (guards against layout changes dropping rows);
* no missing or duplicate periods or values;
* each period's change from the previous one matches the "change" column printed by ERC;
* periods are contiguous, with no gaps or overlaps.

**Generation (EPPO API)**

* the GWh and share sections cover the same, unbroken range of years;
* the fuel categories sum to EPPO's total (stops above 0.5%);
* shares recomputed from GWh match EPPO's own shares.

**Cross-check between two EPPO channels**

* for 2010-2025, the API values and EPPO's downloadable xlsx table agree in every category (no difference above 0.0001 GWh; see `data/processed/api\_vs\_xlsx\_check.csv`). Both come from EPPO, so this checks the extraction and the agreement of the two channels, not EPPO's figures against another organisation.

**Issues found in the sources** (recorded, not hidden):

* **ERC, Jan-Apr 2023, non-residential Ft:** the value is 154.92 (61.49 above the previous period), but ERC prints a change of +64.49. The next period is consistent with 154.92, so the printed change may be a typo; this has not been confirmed with ERC. The residential series is not affected.
* **EPPO xlsx table, 1999-2001:** the fuel categories differ from the total by up to 91.7 GWh (0.09%). These years are outside the API series (2010-2025) and the analysis window. The same check on the API data found no difference above 1 GWh.

## 7\. Key Insights

These are descriptions of the data, not explanations. Details and caveats are in the methodology.

* **Ft moved in long cycles.** The annual average reached 65.7 satang/kWh in 2014, was negative in every year from 2016 to 2021 (low of -26.0 in 2017), and peaked at 68.4 in 2023. The highest single period was 93.43 (Sep 2022 to Apr 2023, residential).
* **The mix moved away from gas.** Gas fell from 66.5% of generation in 2012 to 54.2% in 2025, while imports rose from 5.9% to 17.2%.
* **Renewables (excluding hydropower) grew, then levelled off.** The share rose from 2.9% in 2012 to about 10% in 2019 and has stayed between 9.9% and 10.5% since.
* **No clear annual relationship between Ft and the mix.** Over 14 years, the correlation of annual Ft with the gas share is 0.31 and with the renewable share (excluding hydropower) is -0.24. With 14 points, no controls and trending series, this is descriptive only.
* **Since 2019 the renewable share barely moved while annual Ft ranged from -15 to +68 satang/kWh,** so over that period the renewable share does not track Ft.

## 8\. Visualizations

**Figure 1: Ft over time.** Shaded periods carry an ERC policy footnote.

!\[Ft time series](outputs/figures/01\_ft\_timeseries.png)

**Figure 2: generation mix, 2012-2025.**

!\[Generation mix](outputs/figures/02\_generation\_mix.png)

**Figure 3: annual Ft against gas share and renewable share.**

!\[Ft vs mix](outputs/figures/03\_ft\_vs\_mix.png)

## 9\. Outputs

* Data: the CSV files listed in section 4 (`data/processed/`). A Parquet version is planned.
* Figures: `outputs/figures/` (three PNG files).
* Documentation: `docs/data\_dictionary.md` and `docs/methodology.md`.
* Code: `R/` (six scripts) and `run\_all.R`.

## 10\. Limitations

* **Ft is not the electricity price.** It is the fuel-cost-related adjustment. The full retail price also includes the base tariff and VAT. Without a public wholesale or day-ahead price, Ft is used as a proxy only, and it is not a real-time market price.
* **Policy affects Ft.** ERC footnotes four periods (2023-2025) that involved government decisions, and other periods may also reflect policy without a footnote. Ft levels across years should not be read as pure cost signals.
* **Small sample and coarse resolution.** The joined table has 14 yearly observations. Ft changes up to three times a year, but generation is annual here.
* **No control variables.** Fuel prices and other drivers are not included, so the relationship in Figure 3 is descriptive.
* **Definition of renewable.** The three shares differ. EPPO's "Renewable Energy" category excludes hydropower, its composition is not listed in the file, and imports are reported without fuel detail. EPPO notes that VSPP data exist since 2010.
* **Annual Ft is a simple monthly average,** not weighted by consumption.
* **Source inconsistencies** exist (section 6) and are flagged, not corrected.
* **API credentials.** Fetching new data needs a key issued by EPPO. The tables are built from the stored raw JSON, so the pipeline can be re-run without a key.
* **Not yet done:** cross-checking EPPO generation against other sources, such as the yearly electricity data published by Ember, and adding a Parquet output.
* **Data licence.** Processed tables are derived from public ERC and EPPO data. Reuse terms of the source data have not been verified; check with the original publishers before redistribution.

## 11\. How to Reproduce

Requires R and the packages below (tested on R 4.6.2).

```r
install.packages(c("dplyr", "readr", "readxl", "tidyr", "lubridate",
                   "rvest", "httr2", "jsonlite", "ggplot2", "ggrepel"))
```

Package versions are pinned in `renv.lock`.

1. Clone the repository and open R at its root folder.
2. The raw data is included (`data/raw/erc/` for Ft, `data/raw/eppo/` for generation), so no key is needed.
3. To reproduce the exact Ft values, set `html\_file` near the top of `R/04\_scrape\_ft.R` to the stored snapshot in `data/raw/erc/`. Leave it as `NULL` to download the live page instead.
4. Run:

```r
source("run\_all.R")
```

This runs, in order: `R/01\_read\_eppo\_xlsx.R`, `R/03\_build\_generation.R`, `R/04\_scrape\_ft.R`, `R/05\_merge\_ft\_generation.R`, `R/06\_plots.R`.

To fetch fresh data from the EPPO API you need your own key from EPPO. Save it in a file named `.Renviron` in the repository root as `EPPO\_AUTH=<your key>`. This file is ignored by git and must never be committed. Restart R and set `fetch\_api <- TRUE` in `run\_all.R`, which adds `R/02\_fetch\_eppo\_api.R` to the run.

## Relationship to Ember's existing data

Ember's yearly electricity data already covers Thailand's generation. This project uses EPPO, the national source, as its generation source, and has **not** yet compared the two. The new part is the Ft series, built as an open table with its validation, and the joined view with the generation mix. A comparison of EPPO and Ember generation figures is a natural next step.

## How AI was used and how I checked it

I used Claude (Anthropic's AI assistant, in a chat interface) throughout this project: to plan the repository, to write and revise the R scripts, to draft the documentation, and to review output that I pasted back.

**How the work was split.**

* Claude could not reach the ERC or EPPO websites. All data came from pages and files I provided.
* I ran every R script on my own machine and pasted the output, including errors, back into the chat. Claude revised the code from that output. Claude did not run any R code.
* I asked for the code to be simplified (plain `dplyr` verbs, short functions, step-by-step sections) so that I could follow it.
* The conclusions in the Key Insights are limited to what the data shows.

**How the results were checked.**

* Raw files (ERC HTML, EPPO API response and workbook) are stored unchanged. Processed files are only produced by scripts. The API key is kept in a git-ignored `.Renviron` file, not in the code.
* Validation is in the code and stops the run on failure (section 6). Running the scripts against real data found problems that were then fixed: a missing package, and a first design that wrongly assumed the EPPO API needed no authentication.
* Claude recomputed several results separately, in Python, from the same source files: EPPO category sums and shares, the 2012-2025 correlations (matching the R output) and several annual Ft averages worked out by hand from the ERC table.
* Claude compared the scraper's logic with the saved ERC HTML and the figures with these tables. I looked at each figure, and revised the layout where labels overlapped.
* A flaw that review caught: the 2026 year was first flagged as a complete year in the Ft annual table although it was unfinished; it is now excluded using a fixed snapshot date.
* I compared N rows of `ft\_periods.csv` with the ERC page by eye".

AI-generated text and code can contain errors that look plausible, so please report anything that looks wrong.

## Contact
Chawapol Tangsirichoochual
chawapol.tang@gmail.com
https://github.com/chawapoltang/

