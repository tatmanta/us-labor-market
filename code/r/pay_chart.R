# pay_chart.R -- Chart 6 for the Dec 10, 2026 CPI update: wages vs prices, year-over-year, 2015-Nov 2026.
# Reuses the setup block of post_charts.R (packages through save_tt). Data: code/fetch_pay.py -> data/raw/bls_pay.csv
# Run: Rscript code/r/pay_chart.R
local({ f <- gsub("~+~", " ", sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)), fixed = TRUE)
        setwd(file.path(dirname(f[1]), "..", "..")) })
pc <- readLines("code/r/post_charts.R")                       # shared setup: packages, palette, theme, save_tt
eval(parse(text = pc[grep("^suppressPackageStartupMessages", pc)[1]:(grep("^# -+ data", pc)[1] - 1)]))
CREATED <- "Dec 10, 2026"

pay <- read.csv("data/raw/bls_pay.csv") |> mutate(d = as.Date(sprintf("%d-%02d-01", year, month))) |>
  select(var, d, value) |> pivot_wider(names_from = var, values_from = value) |> arrange(d)
pay <- tibble(d = seq(min(pay$d), max(pay$d), by = "month")) |> left_join(pay, by = "d")
yoy <- function(v) 100 * (v / dplyr::lag(v, 12) - 1)
pay <- pay |> mutate(w = yoy(ahe), p = yoy(cpi), r = yoy(real_ahe)) |> filter(d >= as.Date("2015-01-01"))
last <- tail(filter(pay, !is.na(w), !is.na(p)), 1)
cat(sprintf("Latest %s: wages %.2f, prices %.2f, real %.2f\n", d2l(last$d), last$w, last$p, last$r))
shade <- pay |> filter(!is.na(w), !is.na(p)) |> mutate(lo = w, hi = pmax(w, p))

labs_end <- tibble(d = last$d + 75, y = c(last$p + 0.35, last$w - 0.35),
                   txt = c(sprintf("Prices **%.1f%%**", last$p), sprintf("Wages **%.1f%%**", last$w)))
p <- ggplot(pay, aes(d)) +
  geom_ribbon(data = shade, aes(ymin = lo, ymax = hi), fill = RED, alpha = 0.17) +
  geom_hline(yintercept = 0, colour = AXIS, linewidth = 0.3) +
  geom_line(aes(y = p), colour = RED, linewidth = LW, na.rm = TRUE) +
  geom_line(aes(y = w), colour = BLUE, linewidth = LW, na.rm = TRUE) +
  geom_point(data = last, aes(y = p), colour = RED, size = 2.4) +
  geom_point(data = last, aes(y = w), colour = BLUE, size = 2.4) +
  geom_richtext(data = labs_end, aes(d, y, label = txt), hjust = 0, fill = NA, label.colour = NA,
                family = FAM, size = 3.6, colour = INK, label.padding = unit(0, "pt")) +
  annotate("richtext", x = last$d + 75, y = last$w - 1.25,
           label = sprintf("<span style='color:#666666'>Pay after<br>inflation</span> **%s%%**", mns(sprintf("%.1f", last$r))),
           hjust = 0, vjust = 0.5, family = FAM, size = 3.4, colour = INK, fill = NA,
           label.colour = NA, label.padding = unit(0, "pt"), lineheight = 1.15) +
  annotate("text", x = as.Date("2021-09-01"), y = 8.9, label = "Prices", hjust = 1, family = FAM, size = 3.3, colour = RED) +
  annotate("text", x = as.Date("2016-01-01"), y = 3.2, label = "Wages", hjust = 0, family = FAM, size = 3.3, colour = BLUE) +
  annotate("text", x = as.Date("2022-03-01"), y = 0.9, label = "Shaded: prices rising\nfaster than pay",
           hjust = 0, family = FAM, size = 3.0, colour = INK3, lineheight = 0.95) +
  scale_y_continuous(breaks = seq(-2, 10, 2), labels = \(x) paste0(mns(as.character(x)), "%"),
                     limits = c(-1, 10), expand = expansion(0)) +
  scale_x_date(breaks = as.Date(paste0(seq(2015, 2025, 2), "-01-01")), date_labels = "%Y",
               limits = c(as.Date("2015-01-01"), as.Date("2029-03-01")), expand = expansion(0)) +
  coord_cartesian(clip = "off") +
  labs(title = "Prices are rising faster than pay again",
       subtitle = head_txt(sprintf("Over the past year, wages rose %.1f%% and prices %.1f%%", last$w, last$p),
                           "Change from a year earlier, 2015–Nov 2026"),
       caption = foot_txt("Wages = average hourly earnings, private workers; the 2020 spike is low-paid workers losing jobs first. Prices = CPI-U. Pay after inflation = BLS real earnings. No Oct 2025 CPI (shutdown).",
                          "BLS CES and CPI")) +
  theme_tt()
save_tt(p, "tatman_06_pay-vs-prices", h_in = 5.2)
