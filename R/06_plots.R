# กราฟ 3 รูป: Ft ตามเวลา, generation mix, Ft เทียบกับสัดส่วนเชื้อเพลิง
library(dplyr)
library(readr)
library(tidyr)
library(ggplot2)
library(ggrepel)

dir.create("outputs/figures", recursive = TRUE, showWarnings = FALSE)

# ---------- กราฟ 1: Ft ตามเวลา ----------
ft_monthly <- read_csv("data/processed/ft_monthly.csv", show_col_types = FALSE)
ft_periods <- read_csv("data/processed/ft_periods.csv", show_col_types = FALSE)

# งวดที่มีหมายเหตุมาตรการรัฐ ใช้ทำแถบสีพื้นหลัง
policy_periods <- ft_periods %>%
  filter(!is.na(policy_note)) %>%
  mutate(band_end = end_month + 31)

p1 <- ggplot() +
  geom_rect(data = policy_periods,
            aes(xmin = start_month, xmax = band_end, ymin = -Inf, ymax = Inf),
            fill = "orange", alpha = 0.25) +
  geom_step(data = ft_monthly, aes(x = month, y = ft_satang_per_kwh)) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y") +
  labs(
    title = "Thailand retail Ft, 2011-2026",
    subtitle = paste0("Shaded: periods with a policy footnote from ERC\n",
                      "(gas allocation decision in 2023; cabinet measures in 2023, 2024 and 2025)"),
    x = NULL,
    y = "Ft (satang per kWh)",
    caption = paste0("Source: ERC (snapshot 2026-12-05).\n",
                     "Ft is one component of the tariff, not the full electricity price.\n",
                     "Shading marks only periods where ERC gives a footnote.")
  ) +
  theme(
    plot.title.position   = "plot",
    plot.caption.position = "plot",
    plot.caption = element_text(hjust = 0)
  )

ggsave("outputs/figures/01_ft_timeseries.png", plot = p1, width = 9, height = 5.5, dpi = 150)

# ---------- กราฟ 2: generation mix รายปี ----------
gen <- read_csv("data/processed/generation_annual.csv", show_col_types = FALSE) %>%
  filter(year >= 2012)

mix <- gen %>%
  select(year, pct_gas, pct_coal_lignite, pct_oil,
         pct_hydro_domestic, pct_imported, pct_re_excl_hydro) %>%
  pivot_longer(-year, names_to = "source", values_to = "share") %>%
  mutate(source = factor(source,
    levels = c("pct_gas", "pct_coal_lignite", "pct_oil",
               "pct_hydro_domestic", "pct_imported", "pct_re_excl_hydro"),
    labels = c("Natural gas", "Coal & lignite", "Oil",
               "Hydropower (domestic)", "Imported", "Renewable energy (excl. hydro)")))

p2 <- ggplot(mix, aes(x = year, y = share, fill = source)) +
  geom_col() +
  scale_x_continuous(breaks = seq(2012, 2025, 2)) +
  labs(
    title = "Thailand electricity generation mix, 2012-2025",
    x = NULL, y = "Share (%)", fill = NULL,
    caption = paste0("Source: EPPO open API (updated 2026-12-08).\n",
                     "'Renewable energy' follows EPPO's category and excludes domestic hydropower.\n",
                     "'Imported' is reported by EPPO without a fuel breakdown.")
  ) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.caption = element_text(hjust = 0), legend.position = "bottom")

ggsave("outputs/figures/02_generation_mix.png", plot = p2, width = 9, height = 6, dpi = 150)

# ---------- กราฟ 3: Ft เทียบกับสัดส่วนก๊าซและ RE ----------
merged <- read_csv("data/processed/thailand_ft_generation_annual.csv", show_col_types = FALSE)

long <- merged %>%
  select(year, ft_avg_satang_per_kwh, pct_gas, pct_re_excl_hydro) %>%
  pivot_longer(c(pct_gas, pct_re_excl_hydro), names_to = "variable", values_to = "share")

r_values <- long %>%
  group_by(variable) %>%
  summarise(r = cor(ft_avg_satang_per_kwh, share), .groups = "drop")

long <- long %>%
  left_join(r_values, by = "variable") %>%
  mutate(panel = paste0(
    ifelse(variable == "pct_gas", "Gas share of generation", "Renewable share (excl. hydro)"),
    "  (r = ", round(r, 2), ")"))

p3 <- ggplot(long, aes(x = share, y = ft_avg_satang_per_kwh)) +
  geom_point() +
  geom_text_repel(aes(label = year), size = 3) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  scale_y_continuous(expand = expansion(mult = c(0.05, 0.12))) +
  facet_wrap(~ panel, scales = "free_x") +
  labs(
    title = "Annual average Ft vs generation mix, 2012-2025 (14 years)",
    subtitle = "Descriptive only: 14 points, no controls, and both series trend over time",
    x = "Share of generation (%)", y = "Ft (satang/kWh)",
    caption = paste0("Sources: ERC (Ft, snapshot 2026-12-05); EPPO open API (generation, updated 2026-12-08).\n",
                     "Ft is one component of the tariff, not the full electricity price.")
  ) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.caption = element_text(hjust = 0))

ggsave("outputs/figures/03_ft_vs_mix.png", plot = p3, width = 10, height = 5.5, dpi = 150)

message("เสร็จ: บันทึกกราฟ 3 รูปที่ outputs/figures/")
