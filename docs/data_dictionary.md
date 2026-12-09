# Data dictionary

Thailand retail Ft (electricity tariff adjustment) and annual generation mix.

- **Ft source:** Energy Regulatory Commission (ERC), table "Ft ขายปลีก" at https://www.erc.or.th/th/automatic. Snapshot taken 2026-12-05. The raw HTML is stored in `data/raw/erc/`.
- **Generation source:** Energy Policy and Planning Office (EPPO) open API, endpoint `electricity/power-generation-classified-by-fuel-type/year`, yearly totals, 2010-2025. EPPO's update date for this data is 2026-12-08. The raw JSON response is stored in `data/raw/eppo/`.
- **Cross-check source:** EPPO's downloadable Table 5.2-4Y "Power Generation Classified by Fuel Type (Detail)" (xlsx, 1986-2025, update date 2026-12-04; EPPO states "Source: EGAT, MEA, PEA. Compiled by EPPO"), stored in `data/raw/eppo/`. For 2010-2025 its values match the API for every category compared, to within 0.0001 GWh.

## Conventions

| Item | Convention |
|---|---|
| Ft unit | satang per kWh (100 satang = 1 baht) |
| Generation unit | gigawatt hours (GWh) |
| Shares | percent (0-100) of `total_gwh` |
| Dates | ISO format (`YYYY-MM-DD`); month fields are the first day of the month |
| Years | Gregorian. ERC publishes in the Buddhist Era; 543 is subtracted |
| Missing values | `NA` (empty cell in CSV) |
| Encoding | UTF-8 |

## Files overview

| File | One row is | Rows | Description |
|---|---|---|---|
| `ft_periods.csv` | one Ft billing period as announced by ERC | 49 | Ft values and ERC-reported changes, with policy footnotes |
| `ft_monthly.csv` | one month | 186 | `ft_periods` expanded to months (2011-07 to 2026-12) |
| `ft_annual.csv` | one calendar year | 16 | Month-weighted annual average Ft, with coverage flags |
| `generation_annual.csv` | one calendar year | 16 | EPPO API generation by fuel (GWh) and derived shares, 2010-2025 |
| `generation_annual_xlsx.csv` | one calendar year | 40 | The same from EPPO's downloadable xlsx table, 1986-2025 (cross-check) |
| `api_vs_xlsx_check.csv` | one calendar year | 16 | API value minus xlsx value for each fuel category, in GWh |
| `thailand_ft_generation_annual.csv` | one calendar year | 14 | Annual Ft joined to generation, complete years only (2012-2025) |
| `ft_source_inconsistencies.csv` | one flagged period | 1 | Places where ERC's own table is internally inconsistent |
| `generation_source_inconsistencies.csv` | one flagged year | 3 | Years where the fuel categories of EPPO's xlsx table do not sum to its total |

## `ft_periods.csv`

| Column | Type | Description |
|---|---|---|
| `start_month` | date | First month of the billing period |
| `end_month` | date | Last month of the billing period (first day of that month) |
| `ft_satang_per_kwh` | number | Retail Ft in satang/kWh. **Main series.** For Jan-Apr 2023 this is the residential value; in all other periods ERC reports one value for all user types |
| `ft_other_types` | number | Retail Ft for non-residential user types. Equal to `ft_satang_per_kwh` except in Jan-Apr 2023 (154.92 vs 93.43) |
| `change_reported` | number | Change from the previous period as printed by ERC (residential series) |
| `change_other_reported` | number | Change for non-residential types as printed by ERC. Equal to `change_reported` except in Jan-Apr 2023 and May-Aug 2023 |
| `policy_note` | text | Short description of the ERC footnote attached to the period, if any (see below). `NA` if none |
| `period_label` | text | Period label as printed by ERC (Thai, Buddhist Era), cleaned of footnote asterisks |
| `source_url` | text | Page the value was taken from |

Periods are not always four months long. Between 2011 and 2015 ERC published some periods of one to three months (for example May 2012 alone, and Sep-Oct 2015 and Nov-Dec 2015). The first row, Jul-Aug 2011, has no reported change.

### Policy footnotes

ERC attaches footnotes to four periods. `policy_note` records the footnote; it does not claim to list every period in which policy affected Ft.

| Period | `policy_note` | Meaning (from the ERC footnote) |
|---|---|---|
| 2023-01 to 2023-04 | NEPC 8/2565: gas allocated to residential users first | National Energy Policy Council decision of 25 Nov 2022 to allocate Gulf of Thailand gas for residential electricity first, without raising tariffs from the then-current level |
| 2023-09 to 2023-12 | Cabinet 18 Sep 2023 relief measure | Cabinet-approved measure to reduce household electricity costs |
| 2024-01 to 2024-04 | Cabinet 19 Dec 2023 relief measure | Cabinet-approved measure to reduce household electricity costs |
| 2025-05 to 2025-08 | Cabinet 1 Apr 2025 target tariff <= 3.99 THB/kWh | Cabinet acknowledged a Ministry of Energy target of at most 3.99 baht/kWh for this period |

## `ft_monthly.csv`

| Column | Type | Description |
|---|---|---|
| `month` | date | First day of the month |
| `ft_satang_per_kwh` | number | Ft of the period containing this month (main series) |
| `ft_other_types` | number | Non-residential Ft of the period containing this month |
| `policy_note` | text | Footnote of the period containing this month, if any |

## `ft_annual.csv`

| Column | Type | Description |
|---|---|---|
| `year` | integer | Calendar year |
| `n_months` | integer | Number of months with an Ft value in that year |
| `ft_avg_satang_per_kwh` | number | Simple average of the monthly Ft values (each month counts equally). It is **not** weighted by electricity consumption |
| `is_full_year` | logical | `TRUE` if `n_months` is 12 |
| `is_complete_year` | logical | `TRUE` if the year is full and finished at the snapshot date (2026-12-05). Only 2012-2025 are `TRUE` |
| `coverage_note` | text | `complete`, `partial: ERC series starts Jul 2011` (2011), or `year not finished...` (2026) |

## `generation_annual.csv`

Source columns (GWh) are taken from the EPPO API (section 1.1, yearly totals). `oil_total_gwh` is computed here as fuel oil plus diesel, because the API does not report it.

| Column | Type | Description |
|---|---|---|
| `year` | integer | Calendar year, 2010-2025 |
| `natural_gas_gwh` | number | Generation from natural gas |
| `coal_lignite_total_gwh` | number | EPPO's combined "Coal & Lignite" category |
| `fuel_oil_gwh` | number | Generation from fuel oil |
| `diesel_gwh` | number | Generation from diesel |
| `oil_total_gwh` | number | Fuel oil plus diesel (computed here) |
| `hydropower_gwh` | number | Domestic hydropower, as a separate EPPO category |
| `imported_gwh` | number | Imported electricity. EPPO gives no breakdown by fuel or origin, so this is not counted as renewable |
| `renewable_gwh` | number | EPPO's "Renewable Energy" category. It is reported separately from `hydropower_gwh`. The API does not list which technologies it contains |
| `total_gwh` | number | EPPO's reported total |
| `pct_gas` | number | `100 * natural_gas_gwh / total_gwh` |
| `pct_coal_lignite` | number | `100 * coal_lignite_total_gwh / total_gwh` |
| `pct_oil` | number | `100 * oil_total_gwh / total_gwh` |
| `pct_hydro_domestic` | number | `100 * hydropower_gwh / total_gwh` |
| `pct_imported` | number | `100 * imported_gwh / total_gwh` |
| `pct_re_excl_hydro` | number | `100 * renewable_gwh / total_gwh`. Renewable share **excluding** hydropower |
| `pct_re_incl_domestic_hydro` | number | `100 * (renewable_gwh + hydropower_gwh) / total_gwh`. Imports are not included |
| `source` | text | Source of the values (the EPPO API endpoint) |
| `source_update_date` | date | Latest update date in the API response |

The shares are computed by this project from the GWh values. They were checked against EPPO's own share values (API section 2.1): gas and renewable shares agree to within 0.01 percentage points.

## `generation_annual_xlsx.csv`

The same table built from EPPO's downloadable xlsx (1986-2025, 40 rows), kept as a cross-check. It has the same columns as `generation_annual.csv`, plus `lignite_gwh` and `coal_gwh` (coal is empty for 1986-1994). Here `oil_total_gwh` is EPPO's own total of fuel oil and diesel. `renewable_gwh` is empty for 1986. `source_update_date` is 2026-12-04.

## `api_vs_xlsx_check.csv`

One row per year (2010-2025). Each column (`natural_gas_gwh`, `coal_lignite_total_gwh`, `fuel_oil_gwh`, `diesel_gwh`, `hydropower_gwh`, `imported_gwh`, `renewable_gwh`, `total_gwh`) is the API value minus the xlsx value, in GWh. In the current snapshot no difference exceeds 0.0001 GWh. Both channels are EPPO's, so this checks the extraction and the agreement between the two, not EPPO's figures against another organisation.

## `thailand_ft_generation_annual.csv`

All columns of `ft_annual.csv` and `generation_annual.csv`, joined on `year`, restricted to complete years (2012-2025, 14 rows).

## `ft_source_inconsistencies.csv`

| Column | Description |
|---|---|
| `start_month` | Period in which the inconsistency appears |
| `ft_other_types` | Non-residential Ft in that period |
| `implied_other` | Change implied by the difference between this and the previous period's value |
| `change_other_reported` | Change printed by ERC |

Currently one row: Jan-Apr 2023. The non-residential value is 154.92, which is 61.49 above the previous period's 93.43, but ERC prints +64.49. The next period (91.19, change -63.73) is consistent with 154.92, so the printed change may be a typo. This has not been confirmed with ERC. The main (residential) series is not affected.

## `generation_source_inconsistencies.csv`

| Column | Description |
|---|---|
| `year` | Year in which fuel categories do not sum to the total |
| `sum_components` | Sum of the eight fuel categories (`natural_gas`, `lignite`, `coal`, `fuel_oil`, `diesel`, `hydropower`, `imported`, `renewable`), in GWh |
| `total` | EPPO's reported total, in GWh |
| `diff_gwh` | `sum_components - total` |
| `diff_pct` | `diff_gwh` as a percentage of `total` |

Currently three rows (1999, 2000, 2001), found in the xlsx table (1986-2025), with a largest difference of -91.7 GWh (0.09% of the total). All lie before the 2012-2025 analysis window. The same check on the API data (2010-2025) found no difference above 1 GWh. Differences below 1 GWh are not listed; in 2012-2025 the largest is 0.04 GWh (2015).

## Known limitations of the data

- **Ft is not the electricity price.** It is the fuel-cost-related adjustment component of the tariff. The full retail price also includes the base tariff and VAT. Thailand has no public day-ahead or wholesale spot price, so Ft is used only as a tariff proxy.
- **Ft levels are not strictly comparable over time.** Several periods carry policy footnotes, and other periods may also reflect policy decisions that ERC does not footnote.
- **Annual averages hide within-year changes.** Ft changes up to three times a year, while generation data is annual.
- **EPPO series break around 2010.** EPPO's xlsx table notes that VSPP (very small power producers) data exist since January 2010, which affects the comparability of the renewable series before and after 2010. The analysis window starts in 2012.
- **API credentials.** Fetching new data from the EPPO API needs a key issued by EPPO. The tables are built from the stored raw JSON, so the pipeline can be re-run without a key.
