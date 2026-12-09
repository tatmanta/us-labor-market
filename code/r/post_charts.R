# post_charts.R -- the five published charts for the Dec 9, 2026 Substack post (R/ggplot2).
# Charts 1-4 match the Stata drafts in code/14_post_charts.do (same inputs, same transforms, same numbers).
# Author: Travis A. Tatman. Reads finished Stata outputs only; no estimates are computed here.
# Static PNG/SVG for Substack (no hover layer). Layout: bold title / subtitle / italic gray units
# line on one left edge; two-line footnote bottom-left; Travis's logo card bottom-right.
# Run from anywhere:  Rscript code/r/post_charts.R [PROJECT_ROOT]  (00_master.do passes $PROJ)
suppressPackageStartupMessages({
  library(haven); library(dplyr); library(tidyr); library(ggplot2); library(ggdist)
  library(ggtext); library(patchwork); library(ragg); library(svglite); library(png); library(grid)
})

ROOT <- local({
  a <- commandArgs(trailingOnly = TRUE)
  if (length(a) && dir.exists(a[1])) return(normalizePath(a[1]))
  if (nzchar(Sys.getenv("PROJ"))) return(normalizePath(Sys.getenv("PROJ")))
  f <- gsub("~+~", " ", sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)), fixed = TRUE)
  if (length(f)) return(normalizePath(file.path(dirname(f[1]), "..", "..")))
  getwd()
})
setwd(ROOT)
LW   <- 0.65                                                   # one line width for every series (~2px)
OUT  <- "output/figures/r_post"; dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
LOGO <- png::readPNG("assets/tat-logo-card-942px.png")         # card background kept, used as-is
FAM  <- "Helvetica Neue"
INK <- "#191919"; INK2 <- "#666666"; INK3 <- "#808080"; GRID <- "#e6e6e6"; AXIS <- "#bebebe"
BLUE <- "#257de0"; RED <- "#ec4647"; GRAY <- "#9c9c9c"; ORANGE <- "#f47230"; BAND <- "#f3f3f3"
CREATED <- "Dec 9, 2026"
W_IN <- 7.28; DPI <- 400                                       # 2912 px wide = 4x Substack's column (same layout as 200 dpi)
mns  <- function(x) sub("^-", "−", x)                     # proper minus sign
m2d  <- function(m) as.Date(sprintf("%d-%02d-01", 1960 + m %/% 12, m %% 12 + 1))  # Stata %tm -> Date
d2l  <- function(d) format(d, "%b %Y")

# ---------------------------------------------------------------- shared theme + text blocks
head_txt <- function(sub, units)
  paste0(sub, "<br><span style='font-size:11.5pt;color:", INK2, "'>*", units, "*</span>")
foot_txt <- function(note, src)
  paste0("<span style='color:", INK2, "'>", note, "</span><br>",
         "<span style='font-size:8.5pt;color:", INK3, "'>Chart: Travis A. Tatman • Source: ", src,
         " • Created: ", CREATED, "</span>")
theme_tt <- function(base = 11.5) {
  theme_minimal(base_family = FAM, base_size = base) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.title    = element_text(face = "bold", size = 19, colour = INK, margin = margin(b = 6)),
        plot.subtitle = element_textbox_simple(size = 13, colour = INK, lineheight = 1.35,
                                               margin = margin(b = 16)),
        plot.caption  = element_textbox_simple(size = 9.5, colour = INK2, lineheight = 1.45, halign = 0,
                                               margin = margin(t = 16, r = 70)),  # right: room for the logo
        axis.text     = element_text(colour = "#3c3c3c", size = 11),
        axis.title    = element_blank(),
        panel.grid.minor = element_blank(),
        panel.grid.major.x = element_blank(),
        panel.grid.major.y = element_line(colour = GRID, linewidth = 0.3),
        axis.line.x   = element_line(colour = AXIS, linewidth = 0.3),
        axis.ticks    = element_blank(),
        plot.margin   = margin(20, 20, 22, 20),
        plot.background = element_rect(fill = "white", colour = NA))
}

# save PNG (+ SVG) and stamp the logo card bottom-right, level with the footnote band
save_tt <- function(p, name, h_in = 5) {
  draw <- function() {
    print(p)
    lh <- 0.40                                                  # logo height, inches
    grid.raster(LOGO, x = unit(1, "npc") - unit(0.28, "in"), y = unit(0.20, "in"),
                height = unit(lh, "in"), just = c("right", "bottom"), interpolate = TRUE)
  }
  png_f <- file.path(OUT, paste0(name, "_r.png"))
  ragg::agg_png(png_f, width = W_IN, height = h_in, units = "in", res = DPI, background = "white")
  draw(); invisible(dev.off())
  svglite::svglite(file.path(OUT, paste0(name, "_r.svg")), width = W_IN, height = h_in)
  draw(); invisible(dev.off())
  cat("wrote", png_f, "\n")
}

# ---------------------------------------------------------------- data (same as 14_post_charts.do)
bls <- read_dta("data/clean/bls_monthly.dta") |> zap_labels()
bls <- tibble(date = seq(min(bls$date), max(bls$date))) |> left_join(bls, by = "date") |> arrange(date)

# ================================================================ P1 prime-age EPOP
p1d  <- bls |> filter(date >= 2015 * 12 - 1960 * 12 + 0) |> filter(date >= (2015 - 1960) * 12) |>
  transmute(d = m2d(date), m = date, y = epop_2554)
last1 <- max(p1d$m); v1 <- p1d$y[p1d$m == last1]
cat(sprintf("P1 latest %s: %.1f\n", d2l(m2d(last1)), v1))
p1 <- ggplot(p1d, aes(d, y)) +
  annotate("rect", xmin = as.Date("2023-01-01"), xmax = m2d(last1) + 20, ymin = -Inf, ymax = Inf,
           fill = BAND) +
  annotate("text", x = as.Date("2023-03-01"), y = 81.9, label = "Since 2023", hjust = 0,
           family = FAM, size = 3.3, colour = INK2) +
  geom_line(colour = BLUE, linewidth = LW, na.rm = TRUE) +
  geom_point(data = \(x) filter(x, m == last1), colour = BLUE, size = 2.6) +
  annotate("text", x = m2d(last1) + 110, y = v1, label = sprintf("%.1f%%", v1), hjust = 0,
           fontface = "bold", family = FAM, size = 3.9, colour = INK) +
  scale_y_continuous(breaks = seq(70, 82, 2), limits = c(68, 82.5), expand = expansion(0)) +
  scale_x_date(breaks = as.Date(paste0(seq(2015, 2025, 2), "-01-01")), date_labels = "%Y",
               limits = c(as.Date("2015-01-01"), as.Date("2028-03-01")), expand = expansion(0)) +
  coord_cartesian(clip = "off") +
  labs(title = "Prime-age employment has held steady",
       subtitle = head_txt("The share of 25–54s with a job has been flat since 2023, near its 2019 peak",
                           paste0("Share of people aged 25–54 with a job, percent, seasonally adjusted, through ",
                                  d2l(m2d(last1)))),
       caption = foot_txt("Shaded: January 2023 on. Gap: the October 2025 survey was not collected (shutdown).",
                          "BLS Current Population Survey")) +
  theme_tt()
save_tt(p1, "tatman_01_prime-age-employment")

# ================================================================ P2 ranked causes (ggdist)
summ  <- read.csv("output/tables/08_causes_summary.csv") |> filter(ord %in% 1:5)
draws <- read_dta("data/clean/08_draws.dta") |> zap_labels()
key   <- c(`1` = "c_tread", `2` = "c_immnet", `3` = "c_pace", `4` = "c_demand", `5` = "c_within")
lab   <- c(`1` = "Aging and retirement", `2` = "Immigration slowdown", `3` = "Normal population growth",
           `4` = "Fewer layoffs (net of slower hiring)", `5` = "Fewer people starting to look")
summ  <- summ |> mutate(label = lab[as.character(ord)], key = key[as.character(ord)], offset = ord == 3)
rk    <- summ |> filter(!offset) |> arrange(desc(abs(median)))
summ$y <- NA; summ$y[match(rk$ord, summ$ord)] <- 6:3; summ$y[summ$offset] <- 1
summ  <- summ |> mutate(col = ifelse(offset, GRAY, BLUE),
                        txt = mns(sprintf("%+.2f", median)))
stopifnot(all(abs(colMeans(draws[, "c_tread"]) - 0) < 5))   # sanity: draws loaded
slab  <- draws |> select(c_tread, c_immnet, c_demand) |>
  pivot_longer(everything(), names_to = "key", values_to = "pp") |>
  left_join(summ |> select(key, y), by = "key")
cat("P2 medians:", paste(summ$label, round(summ$median, 2), collapse = "; "), "\n")
p2 <- ggplot() +
  geom_vline(xintercept = 0, colour = "#969696", linewidth = 0.4) +
  annotate("segment", x = -Inf, xend = Inf, y = 1.9, yend = 1.9, colour = GRID, linewidth = 0.4) +
  annotate("text", x = -0.85, y = 1.62, label = "Offset", hjust = 0, family = FAM, size = 3.3, colour = INK2) +
  stat_slab(data = slab, aes(x = pp, y = y, group = key), fill = BLUE, alpha = 0.16,
            scale = 0.6, normalize = "groups", adjust = 1.2) +
  geom_segment(data = summ, aes(x = p5, xend = p95, y = y, yend = y, colour = col), linewidth = 0.55) +
  geom_segment(data = summ, aes(x = p25, xend = p75, y = y, yend = y, colour = col), linewidth = 2.6) +
  geom_point(data = summ, aes(x = median, y = y, fill = col), shape = 21, colour = "white",
             stroke = 0.9, size = 3.6) +
  geom_text(data = summ, aes(x = 0.98, y = y, label = txt), hjust = 1, fontface = "bold",
            family = FAM, size = 3.9, colour = INK) +
  scale_colour_identity() + scale_fill_identity() +
  scale_y_continuous(breaks = summ$y, labels = summ$label, expand = expansion(0)) +
  scale_x_continuous(breaks = seq(-0.8, 0.6, 0.2), labels = \(x) mns(sprintf("%.1f", x)),
                     expand = expansion(0)) +
  coord_cartesian(xlim = c(-0.85, 1.0), ylim = c(0.45, 6.75), clip = "on") +   # zoom, don't drop draws from the density
  labs(x = "Percentage points",
       title = "What pulled unemployment from 4.5% to 4.0%",
       subtitle = head_txt("Aging and slower immigration did most of the work",
                           "Change in the unemployment rate, Nov 2025 to Nov 2026, percentage points"),
       caption = foot_txt("Dot = median; bars = 50% and 90% ranges; shading = 10,000 simulations. Survey noise ±0.2.",
                          "BLS CPS; IPUMS-CPS; Census; CBO")) +
  theme_tt() +
  theme(axis.text.y = element_text(colour = INK, size = 11.5, hjust = 0, margin = margin(r = 10)),
        axis.title.x = element_text(colour = INK2, size = 10.5, margin = margin(t = 8)),
        panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = GRID, linewidth = 0.3))
save_tt(p2, "tatman_02_unemployment-drop-causes", h_in = 5.2)

# ================================================================ P3 layoffs vs job-finding (patchwork)
f3 <- bls |> mutate(layoff = 100 * f_eu / lag(emp), find = 100 * f_ue / lag(unemp))
ref <- f3 |> filter(date >= (2017 - 1960) * 12, date <= (2019 - 1960) * 12 + 11) |>
  summarise(layoff = mean(layoff, na.rm = TRUE), find = mean(find, na.rm = TRUE))
covid <- (2020 - 1960) * 12 + 2; covid_end <- (2021 - 1960) * 12 + 5
f3 <- f3 |> mutate(across(c(layoff, find), \(v) (v + lag(v) + lag(v, 2)) / 3, .names = "{.col}_ma")) |>
  mutate(across(ends_with("_ma"), \(v) ifelse(date >= covid & date <= covid_end, NA, v))) |>
  filter(date >= (2015 - 1960) * 12) |> mutate(d = m2d(date))
lastf <- max(f3$date[!is.na(f3$layoff_ma)])
lv <- f3$layoff_ma[f3$date == lastf]; fv <- f3$find_ma[f3$date == lastf]
cat(sprintf("P3 latest %s: layoff %.2f (ref %.2f), find %.1f (ref %.1f)\n",
            d2l(m2d(lastf)), lv, ref$layoff, fv, ref$find))
panel3 <- function(var, refv, lastv, fmt, ylim, brk, ttl, sub) {
  ggplot(f3, aes(d, .data[[var]])) +
    annotate("rect", xmin = as.Date("2017-01-01"), xmax = as.Date("2019-12-31"), ymin = -Inf, ymax = Inf,
             fill = BAND) +
    geom_hline(yintercept = refv, colour = GRAY, linewidth = 0.45) +
    annotate("text", x = as.Date("2018-07-01"), y = ylim[1] + diff(ylim) * 0.04, label = "2017–19",
             family = FAM, size = 3, colour = INK2) +
    geom_line(colour = BLUE, linewidth = LW, na.rm = TRUE) +
    geom_point(data = \(x) filter(x, date == lastf), colour = BLUE, size = 2.4) +
    annotate("text", x = m2d(lastf) + 150, y = lastv, label = sprintf(paste0(fmt, "%%"), lastv),
             hjust = 0, fontface = "bold", family = FAM, size = 3.7, colour = INK) +
    scale_y_continuous(breaks = brk, limits = ylim, expand = expansion(0),
                       labels = \(x) sprintf(ifelse(fmt == "%.2f", "%.1f", "%.0f"), x)) +
    scale_x_date(breaks = as.Date(paste0(c(2015, 2018, 2021, 2024), "-01-01")), date_labels = "%Y",
                 limits = c(as.Date("2015-01-01"), as.Date("2029-03-01")), expand = expansion(0)) +
    coord_cartesian(clip = "off") +
    labs(title = ttl, subtitle = sub) +
    theme_tt() +
    theme(plot.title = element_text(face = "bold", size = 12.5, colour = INK, margin = margin(b = 3)),
          plot.subtitle = element_textbox_simple(size = 10, colour = INK2, margin = margin(b = 10)),
          plot.margin = margin(0, 38, 0, 0))
}
pa <- panel3("layoff_ma", ref$layoff, lv, "%.2f", c(0.7, 1.3), seq(0.8, 1.3, 0.1),
             "Layoffs into unemployment", sprintf("%% of employed; 2017–19 avg %.2f%%", ref$layoff))
pb <- panel3("find_ma", ref$find, fv, "%.1f", c(20, 31), seq(22, 30, 2),
             "Unemployed people finding a job", sprintf("%% of unemployed; 2017–19 avg %.1f%%", ref$find))
p3 <- (pa | pb) + plot_annotation(
  title = "Fewer layoffs, slower hiring",
  subtitle = head_txt("Fewer people are losing jobs, but finding one has gotten harder",
                      paste0("Percent per month, 3-month averages, through ", d2l(m2d(lastf)),
                             "; shaded, gray line = 2017–19")),
  caption = foot_txt("Mar 2020–Jun 2021 omitted (pandemic swings). Oct–Nov 2025 flows not published.",
                     "BLS CPS labor force flows"),
  theme = theme_tt())
save_tt(p3, "tatman_03_layoffs-vs-hiring")

# ================================================================ P4 full-time vs headline (IPUMS)
p4 <- read.csv("output/tables/10d_ft_epop_monthly.csv") |>
  mutate(y = as.integer(substr(date, 1, 4)), mo = as.integer(sub(".*m", "", date)),
         m = (y - 1960) * 12 + mo - 1) |> select(m, epop, ft_epop)
p4 <- tibble(m = seq(min(p4$m), max(p4$m))) |> left_join(p4, by = "m")
ma12 <- function(v) sapply(seq_along(v), \(i) {
  w <- v[max(1, i - 11):i]; if (i < 12 || sum(!is.na(w)) < 11) NA else mean(w, na.rm = TRUE) })
base <- p4 |> filter(m >= (2023 - 1960) * 12, m <= (2023 - 1960) * 12 + 11) |>
  summarise(e = mean(epop, na.rm = TRUE), f = mean(ft_epop, na.rm = TRUE))
p4 <- p4 |> mutate(d_e = ma12(epop) - base$e, d_f = ma12(ft_epop) - base$f) |>
  filter(m >= (2023 - 1960) * 12 + 11) |> mutate(d = m2d(m))
l4 <- max(p4$m[!is.na(p4$d_f)]); e4 <- p4$d_e[p4$m == l4]; f4 <- p4$d_f[p4$m == l4]
cat(sprintf("P4 latest %s: all jobs %+.1f, full-time %+.1f\n", d2l(m2d(l4)), e4, f4))
lab4 <- tibble(d = m2d(l4) + 40, y = c(e4, f4),
               txt = c(paste0("All jobs **", mns(sprintf("%+.1f", e4)), "**"),
                       paste0("Full-time only **", mns(sprintf("%+.1f", f4)), "**")))
long4 <- p4 |> select(d, m, d_e, d_f) |> pivot_longer(c(d_e, d_f)) |>
  mutate(col = ifelse(name == "d_e", BLUE, ORANGE))
p4g <- ggplot(long4, aes(d, value, colour = col, group = name)) +
  geom_hline(yintercept = 0, colour = "#969696", linewidth = 0.4) +
  geom_line(linewidth = LW, na.rm = TRUE) +
  geom_point(data = \(x) filter(x, m == l4), size = 2.6) +
  geom_richtext(data = lab4, aes(d, y, label = txt), inherit.aes = FALSE, hjust = 0, fill = NA,
                label.colour = NA, family = FAM, size = 3.9, colour = INK, label.padding = unit(0, "pt")) +
  scale_colour_identity() +
  scale_y_continuous(breaks = seq(-0.8, 0, 0.2), labels = \(x) mns(sprintf("%.1f", x)),
                     limits = c(-0.85, 0.05), expand = expansion(0)) +
  scale_x_date(breaks = as.Date(paste0(2024:2026, "-01-01")), date_labels = "%Y",
               limits = c(m2d((2023 - 1960) * 12 + 11), as.Date("2027-11-01")),
               expand = expansion(mult = c(0.04, 0))) +
  coord_cartesian(clip = "off") +
  labs(title = "Fewer prime-age adults in full-time work",
       subtitle = head_txt("All jobs barely moved since 2023; full-time jobs fell much further",
                           "Share of 25–54s employed, change since the 2023 average, percentage points, 12-month avg"),
       caption = foot_txt(paste0("Full-time = usually works 35+ hours a week. IPUMS data through ", d2l(m2d(l4)), "."),
                          "IPUMS-CPS")) +
  theme_tt()
save_tt(p4g, "tatman_04_full-time-work")

# ================================================================ P5 hiring gap (line chart; replaced the annual scatter Dec 9)
# Expected hiring = the 2001-19 ANNUAL fit (hires ~ ur) applied to the
# monthly unemployment rate (3-month avg). Gap in people = (actual - expected) x payroll jobs.
lng5 <- read.csv("data/raw/bls_long.csv") |> filter(var %in% c("ur", "jolts_hires", "ces_emp"))
a5 <- lng5 |> filter(year >= 2001, var != "ces_emp") |> group_by(var, year) |>
  summarise(v = mean(value, na.rm = TRUE), .groups = "drop") |>
  pivot_wider(names_from = var, values_from = v) |> rename(hires = jolts_hires)
fit5 <- lm(hires ~ ur, data = filter(a5, year <= 2019))
cat(sprintf("P5 2001-19 annual fit: hires = %.2f %+.3f*ur, resid SD %.3f\n", coef(fit5)[1], coef(fit5)[2], sigma(fit5)))
m5 <- lng5 |> mutate(m = (year - 1960) * 12 + month - 1) |> select(var, m, value) |>
  pivot_wider(names_from = var, values_from = value)
m5 <- tibble(m = seq(min(m5$m), max(m5$m))) |> left_join(m5, by = "m") |> arrange(m)
ma3 <- function(v) sapply(seq_along(v), \(i) { w <- v[max(1, i - 2):i]; if (i < 3 || sum(!is.na(w)) < 2) NA else mean(w, na.rm = TRUE) })
m5 <- m5 |> mutate(h3 = ma3(jolts_hires), u3 = ma3(ur), e3 = predict(fit5, tibble(ur = u3)),
                   d = m2d(m)) |> filter(d >= as.Date("2015-01-01"))
covid <- m5$d >= as.Date("2020-03-01") & m5$d <= as.Date("2021-06-01")
m5$h3[covid] <- NA; m5$e3[covid] <- NA
m5$h3[is.na(m5$jolts_hires)] <- NA                                            # no JOLTS yet for that month
l5 <- max(m5$m[!is.na(m5$h3) & !is.na(m5$e3)]); r5 <- filter(m5, m == l5)
emp5 <- mean(m5$ces_emp[m5$m > l5 - 12 & m5$m <= l5], na.rm = TRUE)          # thousands, last 12 months
gap5 <- (r5$h3 - r5$e3) / 100 * emp5 * 1000
cat(sprintf("P5 latest %s: actual %.2f, expected %.2f, gap %.2f pts = %.0f hires/month\n",
            d2l(m2d(l5)), r5$h3, r5$e3, r5$h3 - r5$e3, gap5))
gapk <- round(-gap5 / 10000) * 10                                              # e.g. 870 (thousand)
shade <- m5 |> filter(d >= as.Date("2023-01-01"), !is.na(h3), !is.na(e3)) |>
  mutate(lo = pmin(h3, e3), hi = e3)
lab5 <- tibble(d = m2d(l5) + 120, y = c(r5$h3 - 0.055, r5$e3 + 0.055), col = c(BLUE, INK2),
               txt = c(sprintf("Actual **%.1f%%**", r5$h3), sprintf("Expected **%.1f%%**", r5$e3)))
p5 <- ggplot(m5, aes(d)) +
  geom_ribbon(data = shade, aes(ymin = lo, ymax = hi), fill = RED, alpha = 0.17) +
  geom_line(aes(y = e3), colour = GRAY, linewidth = 0.5, na.rm = TRUE) +
  geom_line(aes(y = h3), colour = BLUE, linewidth = LW, na.rm = TRUE) +
  geom_point(data = r5, aes(y = h3), colour = BLUE, size = 2.6) +
  geom_point(data = r5, aes(y = e3), colour = GRAY, size = 2.2) +
  geom_richtext(data = lab5, aes(d, y, label = txt), hjust = 0, fill = NA, label.colour = NA,
                family = FAM, size = 3.6, colour = INK, lineheight = 1.1, label.padding = unit(0, "pt")) +
  # bracket at the right end: expected (top) to actual (bottom), gap label beside it
  annotate("segment", x = m2d(l5) + 75, xend = m2d(l5) + 75, y = r5$h3, yend = r5$e3, colour = INK, linewidth = 0.35) +
  annotate("segment", x = m2d(l5) + 45, xend = m2d(l5) + 75, y = r5$e3, yend = r5$e3, colour = INK, linewidth = 0.35) +
  annotate("segment", x = m2d(l5) + 45, xend = m2d(l5) + 75, y = r5$h3, yend = r5$h3, colour = INK, linewidth = 0.35) +
  annotate("richtext", x = m2d(l5) + 120, y = (r5$h3 + r5$e3) / 2,
           label = sprintf("**≈%s**<br><span style='color:%s'>fewer hires<br>a month</span>",
                           format(gapk * 1000, big.mark = ","), INK2),
           hjust = 0, vjust = 0.5, family = FAM, size = 3.4, colour = INK, fill = NA,
           label.colour = NA, label.padding = unit(0, "pt"), lineheight = 1.15) +
  annotate("text", x = as.Date("2015-03-01"), y = 4.04, label = "Expected, given unemployment", hjust = 0,
           family = FAM, size = 3.3, colour = INK2) +
  annotate("text", x = as.Date("2015-03-01"), y = 3.50, label = "Actual hiring", hjust = 0,
           family = FAM, size = 3.3, colour = INK) +
  annotate("text", x = as.Date("2020-09-01"), y = 4.30, label = "COVID\nomitted", family = FAM,
           size = 3.0, colour = INK3, lineheight = 0.95) +
  scale_y_continuous(breaks = seq(3.2, 4.6, 0.2), labels = \(x) sprintf("%.1f%%", x),
                     limits = c(3.1, 4.65), expand = expansion(0)) +
  scale_x_date(breaks = as.Date(paste0(seq(2015, 2025, 2), "-01-01")), date_labels = "%Y",
               limits = c(as.Date("2015-01-01"), as.Date("2029-03-01")), expand = expansion(0)) +
  coord_cartesian(clip = "off") +
  labs(title = "A 4% job market with 2013-style hiring",
       subtitle = head_txt("Hiring has fallen well below what today's unemployment would normally bring",
                           "Hires as a % of jobs per month, 3-month average, 2015–2026"),
       caption = foot_txt("Expected = hiring the 2001–19 link with unemployment predicts. Mar 2020–Jun 2021 omitted.",
                          "BLS JOLTS and CPS")) +
  theme_tt()
save_tt(p5, "tatman_05_hiring-gap", h_in = 5.2)
