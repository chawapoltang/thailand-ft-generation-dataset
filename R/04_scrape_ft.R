# อ่านตารางค่า Ft จากหน้าเว็บ ERC, ตรวจสอบ และสร้างตารางรายงวด/รายเดือน/รายปี
library(dplyr)
library(readr)
library(tidyr)
library(lubridate)
library(rvest)

# ============ ตั้งค่า (แก้ตรงนี้) ============
url           <- "https://www.erc.or.th/th/automatic"
snapshot_date <- as.Date("2026-12-05")   # วันที่ดึงข้อมูล (ใช้ตั้งชื่อไฟล์ HTML)
refresh       <- FALSE   # FALSE = ใช้ไฟล์ HTML ที่เก็บไว้ถ้ามี | TRUE = โหลดหน้าเว็บใหม่
html_file     <- NULL    # หรือใส่ path ของไฟล์ HTML ที่เซฟเอง
min_periods   <- 49      # จำนวนงวดขั้นต่ำที่ต้องเจอ (ตารางมีแต่จะเพิ่ม)
# =============================================

dir.create("data/raw/erc", recursive = TRUE, showWarnings = FALSE)
dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)

# ---------- 1. เอาหน้าเว็บมาเก็บเป็นไฟล์ HTML ----------
if (is.null(html_file)) {
  html_file <- paste0("data/raw/erc/erc_ft_", format(snapshot_date, "%Y%m%d"), ".html")
  if (refresh || !file.exists(html_file)) {
    message("โหลดหน้าเว็บ ERC ใหม่: ", url)
    download.file(url, destfile = html_file, mode = "wb", quiet = TRUE)
  } else {
    message("ใช้ไฟล์ HTML ที่เก็บไว้: ", html_file)
  }
}

# ---------- 2. อ่านตารางจากไฟล์ ----------
page   <- read_html(html_file, encoding = "UTF-8")
tables <- page %>% html_elements("table") %>% html_table(header = FALSE, convert = FALSE)

if (length(tables) == 0) {
  stop("ไม่เจอตารางในหน้านี้ ให้เปิดหน้าใน browser แล้วกด Ctrl+S เซฟ แล้วใส่ path ที่ html_file")
}

# เลือกตารางที่มีแถวมากที่สุด
tab <- tables[[which.max(sapply(tables, nrow))]]
tab <- tab[, 1:3]
names(tab) <- c("label", "ft_cell", "change_cell")

# เก็บเฉพาะแถวที่ชื่องวดมีตัวเลขปี 4 หลัก (ตัดแถวหัวตารางทิ้ง)
tab <- tab %>% filter(grepl("[0-9]{4}", label))

# ---------- 3. ฟังก์ชันช่วย ----------
# ชื่อเดือนไทย เรียงตามลำดับเดือน (ตำแหน่งในลิสต์ = เลขเดือน)
month_names <- c("มกราคม", "กุมภาพันธ์", "มีนาคม", "เมษายน", "พฤษภาคม", "มิถุนายน",
                 "กรกฎาคม", "สิงหาคม", "กันยายน", "ตุลาคม", "พฤศจิกายน", "ธันวาคม")

# ดึงตัวเลขตัวที่ position ออกจากข้อความ
# เช่น get_number("(บ้านอยู่อาศัย : 93.43) (ประเภทอื่นๆ : 154.92)", 2) ได้ 154.92
get_number <- function(text, position = 1) {
  text    <- gsub("[\u2013\u2014\u2212]", "-", text)   # เปลี่ยนขีดแบบต่างๆ เป็น -
  numbers <- regmatches(text, gregexpr("-?[0-9]+\\.?[0-9]*", text))[[1]]
  if (length(numbers) >= position) as.numeric(numbers[position]) else NA_real_
}

# ---------- 4. ทำความสะอาดและแปลงเป็นตารางที่ใช้งานได้ ----------
ft <- tab %>%
  mutate(
    # นับดอกจัน (ใช้บอกว่างวดนี้มีมาตรการรัฐ)
    n_star = nchar(label) - nchar(gsub("\\*", "", label)),

    # ล้างชื่องวดให้สะอาด: ตัดดอกจัน, เปลี่ยนขีดเป็น " - ", ลบช่องว่างซ้ำ
    label_clean = label %>%
      gsub("\\*", "", .) %>%
      gsub("[\u2013\u2014\u2212]", "-", .) %>%
      gsub("[[:space:]\u00a0]+", " ", .) %>%
      gsub(" ?- ?", " - ", .) %>%
      trimws(),

    # แยกปี พ.ศ. (4 ตัวท้าย) กับข้อความเดือน (ส่วนที่เหลือ)
    year_be     = as.numeric(substr(label_clean, nchar(label_clean) - 3, nchar(label_clean))),
    months_text = trimws(substr(label_clean, 1, nchar(label_clean) - 4))
  ) %>%
  # แยก "กันยายน - ธันวาคม" เป็น 2 คอลัมน์ (ถ้ามีเดือนเดียว end_name จะเป็น NA)
  separate(months_text, into = c("start_name", "end_name"), sep = " - ",
           fill = "right", extra = "merge") %>%
  mutate(
    end_name    = coalesce(end_name, start_name),     # งวดเดือนเดียว: เดือนเริ่ม = เดือนจบ
    year        = year_be - 543,                      # แปลง พ.ศ. เป็น ค.ศ.
    start_month = make_date(year, match(start_name, month_names), 1),
    end_month   = make_date(year, match(end_name,   month_names), 1),

    # ค่า Ft: ตัวเลขแรก = บ้านอยู่อาศัย, ตัวเลขที่สอง (ถ้ามี) = ประเภทอื่นๆ
    ft_satang_per_kwh = sapply(ft_cell, get_number, position = 1, USE.NAMES = FALSE),
    ft_other_types    = coalesce(sapply(ft_cell, get_number, position = 2, USE.NAMES = FALSE),
                                 ft_satang_per_kwh),

    # ค่าเปลี่ยนแปลงที่ ERC รายงาน (ไว้ตรวจสอบ)
    change_reported       = sapply(change_cell, get_number, position = 1, USE.NAMES = FALSE),
    change_other_reported = coalesce(sapply(change_cell, get_number, position = 2, USE.NAMES = FALSE),
                                     change_reported),

    # หมายเหตุมาตรการรัฐ ตามจำนวนดอกจัน
    policy_note = case_when(
      n_star == 1 ~ "NEPC 8/2565: gas allocated to residential users first",
      n_star == 2 ~ "Cabinet 18 Sep 2023 relief measure",
      n_star == 3 ~ "Cabinet 19 Dec 2023 relief measure",
      n_star == 4 ~ "Cabinet 1 Apr 2025 target tariff <= 3.99 THB/kWh",
      TRUE ~ NA_character_
    ),
    period_label = label_clean,
    source_url   = url
  ) %>%
  select(start_month, end_month, ft_satang_per_kwh, ft_other_types,
         change_reported, change_other_reported, policy_note, period_label, source_url) %>%
  arrange(start_month)

# ---------- 5. ตรวจสอบความถูกต้อง ----------
# 5.1 จำนวนงวดต้องไม่น้อยกว่าที่เคยเจอ
if (nrow(ft) < min_periods) {
  stop("เจอแค่ ", nrow(ft), " งวด (ควรมีอย่างน้อย ", min_periods, ") เว็บอาจเปลี่ยนรูปแบบ")
}

# 5.2 ต้องไม่มีค่าว่างหรืองวดซ้ำ
if (any(is.na(ft$start_month)) || any(is.na(ft$ft_satang_per_kwh))) {
  stop("มีงวดหรือค่า Ft ที่อ่านไม่ออก ดูด้วย: ft %>% filter(is.na(start_month) | is.na(ft_satang_per_kwh))")
}
if (any(duplicated(ft$start_month))) stop("มีงวดซ้ำ")

# 5.3 ค่า Ft ที่เปลี่ยนจากงวดก่อน ต้องตรงกับคอลัมน์ "เปลี่ยนแปลง" ของ ERC
bad_change <- ft %>%
  mutate(implied_change = round(ft_satang_per_kwh - lag(ft_satang_per_kwh), 2)) %>%
  filter(!is.na(implied_change), !is.na(change_reported),
         abs(implied_change - change_reported) > 0.011)
if (nrow(bad_change) > 0) {
  print(bad_change %>% select(start_month, ft_satang_per_kwh, implied_change, change_reported))
  stop("ค่า Ft ไม่ตรงกับคอลัมน์เปลี่ยนแปลง")
}

# 5.4 งวดต้องต่อกันพอดี ไม่มีช่องว่าง
gap <- ft %>%
  mutate(expected_start = lag(end_month) + months(1)) %>%
  filter(!is.na(expected_start), start_month != expected_start)
if (nrow(gap) > 0) {
  print(gap %>% select(start_month, end_month, expected_start))
  stop("งวดไม่ต่อเนื่อง")
}

# 5.5 กลุ่ม "ประเภทอื่นๆ": ถ้าไม่ตรง แค่เตือน (เป็นความไม่สอดคล้องของต้นฉบับ ERC)
inconsistent <- ft %>%
  mutate(implied_other = round(ft_other_types - lag(ft_other_types), 2)) %>%
  filter(!is.na(implied_other), !is.na(change_other_reported),
         abs(implied_other - change_other_reported) > 0.011) %>%
  select(start_month, ft_other_types, implied_other, change_other_reported)
if (nrow(inconsistent) > 0) {
  message("พบความไม่สอดคล้องในต้นฉบับ ERC (บันทึกไว้แล้ว):")
  print(inconsistent)
}

# ---------- 6. ขยายเป็นรายเดือน ----------
monthly_list <- list()
for (i in 1:nrow(ft)) {
  months_in_period <- seq(ft$start_month[i], ft$end_month[i], by = "month")
  monthly_list[[i]] <- tibble(
    month             = months_in_period,
    ft_satang_per_kwh = ft$ft_satang_per_kwh[i],
    ft_other_types    = ft$ft_other_types[i],
    policy_note       = ft$policy_note[i]
  )
}
ft_monthly <- bind_rows(monthly_list)

if (any(duplicated(ft_monthly$month))) stop("เดือนซ้ำใน ft_monthly")

# ---------- 7. เฉลี่ยรายปี ----------
ft_annual <- ft_monthly %>%
  group_by(year = year(month)) %>%
  summarise(n_months = n(),
            ft_avg_satang_per_kwh = mean(ft_satang_per_kwh),
            .groups = "drop") %>%
  mutate(
    is_full_year     = n_months == 12,
    is_complete_year = is_full_year & year < year(snapshot_date),
    coverage_note = case_when(
      !is_full_year     ~ "partial: ERC series starts Jul 2011",
      !is_complete_year ~ "year not finished: Ft announced for all periods but generation incomplete",
      TRUE              ~ "complete"
    )
  )

# ---------- 8. บันทึกไฟล์ ----------
write_csv(ft,           "data/processed/ft_periods.csv")
write_csv(ft_monthly,   "data/processed/ft_monthly.csv")
write_csv(ft_annual,    "data/processed/ft_annual.csv")
write_csv(inconsistent, "data/processed/ft_source_inconsistencies.csv")

print(ft_annual, n = Inf)
message("เสร็จ: ", nrow(ft), " งวด, ", nrow(ft_monthly), " เดือน")
