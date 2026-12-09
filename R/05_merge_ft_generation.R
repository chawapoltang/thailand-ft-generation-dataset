# รวม Ft รายปี กับ generation mix รายปี (เฉพาะปีที่จบแล้ว และมี Ft ครบ 12 เดือน)
library(dplyr)
library(readr)

ft_annual <- read_csv("data/processed/ft_annual.csv", show_col_types = FALSE)
gen       <- read_csv("data/processed/generation_annual.csv", show_col_types = FALSE)

merged <- ft_annual %>%
  inner_join(gen, by = "year") %>%
  filter(is_complete_year)

if (any(is.na(merged$ft_avg_satang_per_kwh)) || any(is.na(merged$pct_gas))) {
  stop("มีค่าว่างในตารางรวม")
}
message("ปีที่รวมได้: ", min(merged$year), "-", max(merged$year), " (", nrow(merged), " ปี)")

write_csv(merged, "data/processed/thailand_ft_generation_annual.csv")

# correlation แบบ descriptive (แสดงครบทุกคอลัมน์)
merged %>%
  summarise(
    years              = n(),
    r_ft_gas           = cor(ft_avg_satang_per_kwh, pct_gas),
    r_ft_re_excl_hydro = cor(ft_avg_satang_per_kwh, pct_re_excl_hydro),
    r_ft_re_incl_hydro = cor(ft_avg_satang_per_kwh, pct_re_incl_domestic_hydro),
    r_ft_imported      = cor(ft_avg_satang_per_kwh, pct_imported)
  ) %>%
  print(width = Inf)
