# ขั้นดึงข้อมูลจาก EPPO API (ต้องมี key ใน .Renviron)
# ผลลัพธ์: ไฟล์ JSON ดิบใน data/raw/eppo/ (ไม่มี key ในไฟล์)
library(httr2)
library(dplyr)

# ============ ตั้งค่า ============
base_url   <- "https://api.eppo.go.th/v1/openAPI"
start_year <- "2010"   # ปีเริ่มต้น (ลองเปลี่ยนเป็นปีเก่ากว่านี้ได้ถ้า API มีข้อมูล)
end_year   <- "2025"   # ปีสุดท้ายที่ต้องการ
# =================================

if (file.exists(".Renviron")) readRenviron(".Renviron")
auth <- Sys.getenv("EPPO_AUTH")
if (auth == "") stop("ยังไม่ได้ตั้ง EPPO_AUTH ใน .Renviron")

# ---------- 1. ขอ access_token (POST ไป /oauth/token) ----------
token_resp <- request(paste0(base_url, "/oauth/token")) %>%
  req_method("POST") %>%
  req_headers(Authorization = paste("Basic", auth)) %>%
  req_error(is_error = function(r) FALSE) %>%
  req_perform()

if (resp_status(token_resp) != 200) {
  stop("ขอ token ไม่สำเร็จ: HTTP ", resp_status(token_resp))
}
token <- resp_body_json(token_resp)$access_token   # เอาเฉพาะ token ไม่เก็บข้อมูลส่วนตัวอื่น
if (is.null(token)) stop("ไม่พบ access_token ใน response")

# ---------- 2. ดึงข้อมูล generation รายปี (POST) ----------
data_resp <- request(paste0(base_url, "/electricity/power-generation-classified-by-fuel-type/year")) %>%
  req_auth_bearer_token(token) %>%
  req_body_json(list(startYear = start_year, endYear = end_year)) %>%
  req_error(is_error = function(r) FALSE) %>%
  req_perform()

if (resp_status(data_resp) != 200) {
  stop("เรียกข้อมูลไม่สำเร็จ: HTTP ", resp_status(data_resp))
}

# ---------- 3. เก็บข้อมูลดิบ (ห้ามแก้ไฟล์นี้) ----------
dir.create("data/raw/eppo", recursive = TRUE, showWarnings = FALSE)
raw_file <- paste0("data/raw/eppo/eppo_api_gen_year_", format(Sys.Date(), "%Y%m%d"), ".json")
writeLines(resp_body_string(data_resp), raw_file)

message("เสร็จ: บันทึกที่ ", raw_file)
