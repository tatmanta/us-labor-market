# p2_causes_ggplot.R -- R/ggplot2 + ggdist version of the post chart P2 (ranked causes),
# built as a head-to-head test against the Stata version. Static PNG for Substack (no hover).
# Run from the project root:  Rscript code/r/p2_causes_ggplot.R
suppressPackageStartupMessages({
  library(haven); library(dplyr); library(tidyr); library(ggplot2)
  library(ggdist); library(ggtext); library(scales); library(ragg); library(svglite)
})
d <- read_dta("data/clean/08_draws.dta")

rows <- c(c_tread  = "Aging and retirement",
          c_immnet = "Immigration slowdown",
          c_demand = "Fewer layoffs (net of slower hiring)",
          c_within = "Fewer people starting to look",
          c_pace   = "Offset: normal population growth")
long <- d |> select(all_of(names(rows))) |>
  pivot_longer(everything(), names_to = "key", values_to = "pp") |>
  mutate(label = rows[key], offset = key == "c_pace")

med <- long |> group_by(key, label, offset) |> summarise(m = median(pp), .groups = "drop")
lvl <- c(med |> filter(!offset) |> arrange(desc(abs(m))) |> pull(label), rows[["c_pace"]])
lvl <- c(lvl[5], " ", lvl[4:1])            # bottom-to-top; blank spacer row above the offset
pos <- setNames(seq_along(lvl), lvl)       # numeric rows: robust ordering, spacer = empty row
long$y <- pos[long$label]; med$y <- pos[med$label]
brk <- pos[names(pos) != " "]
med <- med |> mutate(txt = sprintf("%+.2f pts", m) |> sub("^-", "−", x = _),
                     col = ifelse(offset, "#9c9c9c", ifelse(m < 0, "#257de0", "#ec4647")))
long <- long |> left_join(med |> select(key, col), by = "key")

ink <- "#191919"; ink2 <- "#666666"; grid <- "#e6e6e6"; fam <- "Helvetica"
p <- ggplot(long, aes(x = pp, y = y)) +
  geom_vline(xintercept = 0, colour = "#bdbdbd", linewidth = 0.4) +
  stat_slab(aes(fill = col, group = key), alpha = 0.22, height = 0.8, normalize = "groups",
            data = long |> filter(!key %in% c("c_pace", "c_within"))) +
  stat_pointinterval(aes(colour = col, group = key), .width = c(.5, .9), point_size = 3.2,
                     interval_size_range = c(0.7, 2.2)) +
  scale_fill_identity() + scale_colour_identity() +
  scale_y_continuous(breaks = brk, labels = names(brk), expand = expansion(add = c(0.5, 0.75)),
                     sec.axis = dup_axis(labels = med$txt[match(names(brk), as.character(med$label))])) +
  scale_x_continuous(breaks = seq(-0.8, 0.6, 0.2), expand = expansion(0),
                     labels = function(x) sub("^-", "\u2212", sprintf("%.1f", x))) +
  coord_cartesian(xlim = c(-0.85, 0.65), clip = "on") +
  labs(title = "What pulled unemployment from 4.5% to 4.0%",
       subtitle = paste0("Contribution to the change, percentage points. Causes that ",
                         "<span style='color:#257de0'>**lowered**</span> it ranked by size; ",
                         "the gray <span style='color:#9c9c9c'>**offset**</span> pushed it up"),
       x = NULL, y = NULL,
       caption = paste0("Dot = median; bars = 50% and 90% ranges; shading = full distribution of 10,000 draws under stated assumptions. ",
                        "Survey noise ±0.2 pts. Nov 2025 to Nov 2026. Sources: BLS, IPUMS-CPS, Census, CBO.")) +
  theme_minimal(base_family = fam, base_size = 13) +
  theme(plot.title.position = "plot", plot.caption.position = "plot",
        plot.title = element_text(face = "bold", size = 20, colour = ink, margin = margin(b = 4)),
        plot.subtitle = element_textbox_simple(size = 12.5, colour = ink2, margin = margin(b = 14), lineheight = 1.2),
        plot.caption = element_textbox_simple(size = 9.5, colour = ink2, lineheight = 1.25, margin = margin(t = 12)),
        axis.text.y.left = element_text(size = 13, colour = ink, hjust = 0),
        axis.text.y.right = element_text(size = 13, colour = ink, hjust = 1, margin = margin(l = 10)),
        axis.title.y.right = element_blank(),
        axis.text.x = element_text(size = 11, colour = ink2),
        panel.grid.major.y = element_blank(), panel.grid.minor = element_blank(),
        panel.grid.major.x = element_line(colour = grid, linewidth = 0.35),
        plot.margin = margin(18, 18, 12, 18), plot.background = element_rect(fill = "white", colour = NA))

dir.create("output/figures/r_test", showWarnings = FALSE)
ggsave("output/figures/r_test/p2_causes_ggplot.png", p, device = ragg::agg_png,
       width = 7.28, height = 4.6, dpi = 200, bg = "white")
ggsave("output/figures/r_test/p2_causes_ggplot.svg", p, device = svglite::svglite, width = 7.28, height = 4.6)
ggsave("output/figures/r_test/p2_causes_ggplot.pdf", p, device = cairo_pdf, width = 7.28, height = 4.6)
cat("wrote output/figures/r_test/p2_causes_ggplot.{png,svg,pdf}\n")
