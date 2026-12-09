# อ่านไฟล์ xlsx ที่ดาวน์โหลดจาก EPPO (ใช้เป็นชุดตรวจข้ามกับ API)
# ผลลัพธ์: data/processed/generation_annual_xlsx.csv
library(dplyr)
library(readr)
library(readxl)

# ============ ตั้งค่า ============
xlsx_file <- "data/raw/eppo/Power_Generation_Classified_by_Fuel_Type_(Detail)_Yearly.xlsx"
# =================================

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

# ชื่อคอลัมน์ตามลำดับในไฟล์ EPPO (คอลัมน์ A ถึง L)
col_names <- c("year", "natural_gas", "lignite", "coal", "coal_lignite_total",
               "fuel_oil", "diesel", "oil_total", "hydropower", "imported",
               "renewable", "total")

# ---------- 1. อ่านทั้งแผ่นเป็นข้อความ ----------
raw <- read_excel(xlsx_file, col_names = FALSE, col_types = "text")
raw <- raw[, 1:12]
names(raw) <- col_names

# ---------- 2. หาตำแหน่งบล็อก และวันที่อัปเดตของ EPPO ----------
share_row  <- which(raw$year == "Share (%)")
growth_row <- which(raw$year == "Growth Rate (%)")
if (length(share_row) != 1 || length(growth_row) != 1) {
  stop("หาหัวบล็อก 'Share (%)' หรือ 'Growth Rate (%)' ไม่เจอ รูปแบบไฟล์อาจเปลี่ยน")
}

update_line <- raw$year[grepl("^Update Date", raw$year)][1]
update_date <- as.Date(trimws(sub("Update Date *:", "", update_line)))

# ---------- 3. ตัดแต่ละบล็อกออกมา ----------
get_block <- function(from_row, to_row) {
  raw[from_row:to_row, ] %>%
    filter(grepl("^[0-9]{4}$", year)) %>%
    mutate(across(everything(), as.numeric))
}
gwh   <- get_block(1, share_row - 1)           # บล็อก GWh
share <- get_block(share_row, growth_row - 1)  # บล็อก Share %

# ---------- 4. ตรวจสอบ ----------
if (nrow(gwh) != nrow(share) || any(gwh$year != share$year)) {
  stop("ปีในบล็อก GWh กับ Share ไม่ตรงกัน")
}
if (any(diff(gwh$year) != 1)) stop("ปีไม่ต่อเนื่อง")

components <- c("natural_gas", "lignite", "coal", "fuel_oil", "diesel",
                "hydropower", "imported", "renewable")

check <- gwh %>%
  mutate(
    sum_components = rowSums(across(all_of(components)), na.rm = TRUE),
    diff_gwh       = sum_components - total,
    diff_pct       = 100 * diff_gwh / total
  ) %>%
  select(year, sum_components, total, diff_gwh, diff_pct)

big <- check %>% filter(abs(diff_pct) > 0.5)
if (nrow(big) > 0) {
  print(big)
  stop("ผลรวมหมวดต่างจาก Total เกิน 0.5%")
}

inconsistent <- check %>% filter(abs(diff_gwh) > 1)
if (nrow(inconsistent) > 0) {
  message("ผลรวมหมวดไม่ตรง Total ในต้นฉบับ EPPO (บันทึกไว้แล้ว):")
  print(inconsistent)
}
write_csv(inconsistent, "data/processed/generation_source_inconsistencies.csv")

subtotal_diff <- abs(rowSums(gwh[, c("lignite", "coal")], na.rm = TRUE) - gwh$coal_lignite_total)
if (max(subtotal_diff) > 0.01) stop("ยอดรวมลิกไนต์ + ถ่านหิน ไม่ตรง")

share_diff_gas <- abs(100 * gwh$natural_gas / gwh$total - share$natural_gas)
share_diff_re  <- abs(100 * gwh$renewable   / gwh$total - share$renewable)
if (max(share_diff_gas, na.rm = TRUE) > 0.001 || max(share_diff_re, na.rm = TRUE) > 0.001) {
  stop("Share ในไฟล์ไม่ตรงกับที่คำนวณจาก GWh")
}

# ---------- 5. คำนวณ % และตั้งชื่อคอลัมน์ ----------
gwh_cols <- c(components, "coal_lignite_total", "oil_total", "total")

generation_annual <- gwh %>%
  mutate(
    pct_gas                    = 100 * natural_gas / total,
    pct_coal_lignite           = 100 * coal_lignite_total / total,
    pct_oil                    = 100 * oil_total / total,
    pct_hydro_domestic         = 100 * hydropower / total,
    pct_imported               = 100 * imported / total,
    pct_re_excl_hydro          = 100 * renewable / total,
    pct_re_incl_domestic_hydro = 100 * (renewable + hydropower) / total
  ) %>%
  rename_with(~ paste0(.x, "_gwh"), all_of(gwh_cols)) %>%
  mutate(
    source             = "EPPO Table 5.2-4Y (xlsx download)",
    source_update_date = update_date
  )

# เขียนเป็นไฟล์แยก ไม่ทับ generation_annual.csv ของเวอร์ชัน API
write_csv(generation_annual, "data/processed/generation_annual_xlsx.csv")

message("เสร็จ: ปี ", min(generation_annual$year), "-", max(generation_annual$year),
        " (EPPO xlsx update ", update_date, ")")
