# สร้าง generation_annual.csv จากไฟล์ JSON ที่ดึงจาก EPPO API (ไม่ต้องใช้ key)
library(dplyr)
library(readr)
library(jsonlite)

# ============ ตั้งค่า ============
raw_dir <- "data/raw/eppo"
# =================================

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

# ---------- 1. หาไฟล์ JSON ล่าสุด ----------
json_files <- list.files(raw_dir, pattern = "^eppo_api_gen_year_.*\\.json$", full.names = TRUE)
if (length(json_files) == 0) {
  stop("ไม่พบไฟล์ JSON ใน ", raw_dir, " ให้รัน R/02_fetch_eppo_api.R ก่อน")
}
json_file <- sort(json_files, decreasing = TRUE)[1]
message("อ่านไฟล์: ", json_file)

# ---------- 2. แปลง JSON เป็นตาราง ----------
parsed <- fromJSON(json_file)
if (is.data.frame(parsed)) {
  api <- parsed
} else {
  parts <- parsed[sapply(parsed, is.data.frame)]
  if (length(parts) == 0) stop("ไม่พบตารางใน JSON")
  api <- parts[[1]]
}

needed <- c("section", "unit", "update_date", "year_en", "period_no",
            "Natural Gas", "Coal & Lignite", "Fuel Oil", "Diesel",
            "Hydropower", "Imported", "Renewable Energy", "Total")
missing_cols <- setdiff(needed, names(api))
if (length(missing_cols) > 0) {
  stop("ไม่พบคอลัมน์ใน API: ", paste(missing_cols, collapse = ", "))
}

# ---------- 3. เอาเฉพาะยอดรวมทั้งปี (period_no = 99) ----------
# section 1.1 = GWh, section 2.1 = สัดส่วน (%)
gwh   <- api %>% filter(section == 1.1, period_no == 99) %>% arrange(year_en)
share <- api %>% filter(section == 2.1, period_no == 99) %>% arrange(year_en)

if (nrow(gwh) == 0) stop("ไม่พบแถว section 1.1 period 99")
if (!all(grepl("GWh", gwh$unit))) stop("หน่วยของ section 1.1 ไม่ใช่ GWh")
if (any(duplicated(gwh$year_en))) stop("มีปีซ้ำในข้อมูล")
if (any(diff(gwh$year_en) != 1)) stop("ปีไม่ต่อเนื่อง")
if (nrow(share) != nrow(gwh) || any(share$year_en != gwh$year_en)) {
  stop("ปีใน section 1.1 กับ 2.1 ไม่ตรงกัน")
}

update_date <- as.Date(max(substr(gwh$update_date, 1, 10)))

if ("year_remark" %in% names(gwh) && any(gwh$year_remark != "", na.rm = TRUE)) {
  message("ปีที่ EPPO ใส่หมายเหตุ (year_remark):")
  print(gwh %>% filter(year_remark != "") %>% select(year_en, year_remark))
}

# ---------- 4. จัดคอลัมน์ ให้ชื่อเหมือนเวอร์ชัน xlsx ----------
gen <- gwh %>%
  transmute(
    year                   = year_en,
    natural_gas_gwh        = `Natural Gas`,
    coal_lignite_total_gwh = `Coal & Lignite`,
    fuel_oil_gwh           = `Fuel Oil`,
    diesel_gwh             = Diesel,
    oil_total_gwh          = `Fuel Oil` + Diesel,
    hydropower_gwh         = Hydropower,
    imported_gwh           = Imported,
    renewable_gwh          = `Renewable Energy`,
    total_gwh              = Total
  )

# ---------- 5. ตรวจสอบ ----------
components <- c("natural_gas_gwh", "coal_lignite_total_gwh", "fuel_oil_gwh", "diesel_gwh",
                "hydropower_gwh", "imported_gwh", "renewable_gwh")

check <- gen %>%
  mutate(
    sum_components = rowSums(across(all_of(components)), na.rm = TRUE),
    diff_gwh       = sum_components - total_gwh,
    diff_pct       = 100 * diff_gwh / total_gwh
  ) %>%
  select(year, sum_components, total_gwh, diff_gwh, diff_pct)

big <- check %>% filter(abs(diff_pct) > 0.5)
if (nrow(big) > 0) {
  print(big)
  stop("ผลรวมหมวดต่างจาก Total เกิน 0.5%")
}
small <- check %>% filter(abs(diff_gwh) > 1)
if (nrow(small) > 0) {
  message("ผลรวมหมวดไม่ตรง Total เกิน 1 GWh (ในข้อมูล API):")
  print(small)
}

# สัดส่วนของ EPPO (section 2.1) ต้องตรงกับที่คำนวณเองจาก GWh
diff_gas <- abs(100 * gen$natural_gas_gwh / gen$total_gwh - share$`Natural Gas`)
diff_re  <- abs(100 * gen$renewable_gwh / gen$total_gwh - share$`Renewable Energy`)
if (max(diff_gas, na.rm = TRUE) > 0.01 || max(diff_re, na.rm = TRUE) > 0.01) {
  stop("สัดส่วนใน API (section 2.1) ไม่ตรงกับที่คำนวณจาก GWh")
}

# ---------- 6. คำนวณ % และบันทึก ----------
generation_annual <- gen %>%
  mutate(
    pct_gas                    = 100 * natural_gas_gwh / total_gwh,
    pct_coal_lignite           = 100 * coal_lignite_total_gwh / total_gwh,
    pct_oil                    = 100 * oil_total_gwh / total_gwh,
    pct_hydro_domestic         = 100 * hydropower_gwh / total_gwh,
    pct_imported               = 100 * imported_gwh / total_gwh,
    pct_re_excl_hydro          = 100 * renewable_gwh / total_gwh,
    pct_re_incl_domestic_hydro = 100 * (renewable_gwh + hydropower_gwh) / total_gwh,
    source                     = "EPPO API (power-generation-classified-by-fuel-type/year)",
    source_update_date         = update_date
  )

write_csv(generation_annual, "data/processed/generation_annual.csv")
message("เสร็จ: ปี ", min(generation_annual$year), "-", max(generation_annual$year),
        " (EPPO update ", update_date, ")")

# ---------- 7. เทียบกับเวอร์ชันที่อ่านจากไฟล์ xlsx (ถ้ามี) ----------
xlsx_csv <- "data/processed/generation_annual_xlsx.csv"
if (file.exists(xlsx_csv)) {
  x    <- read_csv(xlsx_csv, show_col_types = FALSE)
  cols <- c("natural_gas_gwh", "coal_lignite_total_gwh", "fuel_oil_gwh", "diesel_gwh",
            "hydropower_gwh", "imported_gwh", "renewable_gwh", "total_gwh")

  both <- inner_join(gen %>% select(year, all_of(cols)),
                     x   %>% select(year, all_of(cols)),
                     by = "year", suffix = c("_api", "_xlsx"))

  diffs <- tibble(year = both$year)
  for (col in cols) {
    diffs[[col]] <- both[[paste0(col, "_api")]] - both[[paste0(col, "_xlsx")]]
  }
  write_csv(diffs, "data/processed/api_vs_xlsx_check.csv")

  message("\nเทียบ API กับไฟล์ xlsx: ", nrow(diffs), " ปี (", min(diffs$year), "-", max(diffs$year), ")")
  message("ค่าต่างสูงสุด (GWh) ของแต่ละหมวด:")
  print(round(sapply(diffs[cols], function(v) max(abs(v), na.rm = TRUE)), 4))
} else {
  message("ไม่พบ ", xlsx_csv, " ข้ามขั้นเทียบกับไฟล์ xlsx")
}
