# Run the whole pipeline from the repository root.
# Usage in R:  setwd("path/to/repo");  source("run_all.R")

# TRUE = ดึงข้อมูลใหม่จาก EPPO API (ต้องมี EPPO_AUTH ใน .Renviron)
# FALSE = ใช้ไฟล์ JSON ดิบที่เก็บไว้แล้วใน data/raw/eppo/ (ไม่ต้องใช้ key)
fetch_api <- FALSE

scripts <- c(
  "R/01_read_eppo_xlsx.R",         # generation จากไฟล์ xlsx (ชุดตรวจข้าม)
  if (fetch_api) "R/02_fetch_eppo_api.R",   # ดึงจาก API (ต้องใช้ key)
  "R/03_build_generation.R",       # สร้างตาราง generation จาก JSON + เทียบกับ xlsx
  "R/04_scrape_ft.R",              # Ft จาก ERC
  "R/05_merge_ft_generation.R",    # รวมตามปี
  "R/06_plots.R"                   # กราฟ
)

for (s in scripts) {
  message("== ", s)
  source(s)
}

message("Done. See data/processed/ and outputs/figures/")
