# Shared layout for the workforce figures (fig3b US, fig3c NZ), so that they can be compared directly:
# every panel uses the same physical scale (inches per percentage point) and the same row height.
suppressPackageStartupMessages({ library(ggplot2); library(gtable); library(grid) })
IN_PER_PCT <- 0.045   # inches per percentage point on the x axis
ROW_IN     <- 0.30    # inches per agency row
X_BREAKS   <- seq(-60, 20, 20)

# Fix panel widths/heights in absolute units and save. xlim = c(min, max) of the x scale (no expansion);
# rows = number of rows in each facet row, top to bottom.
save_fixed <- function(p, file, xlim, rows, dpi = 300) {
  pdf(NULL)
  g <- ggplotGrob(p)
  pan <- g$layout[grepl("^panel", g$layout$name), ]
  for (l in unique(pan$l)) g$widths[l] <- unit(diff(xlim) * IN_PER_PCT, "in")
  ts <- sort(unique(pan$t))
  for (i in seq_along(ts)) g$heights[ts[i]] <- unit((rows[i] + 1.2) * ROW_IN, "in")
  w <- convertWidth(sum(g$widths), "in", valueOnly = TRUE)
  h <- convertHeight(sum(g$heights), "in", valueOnly = TRUE)
  dev.off()
  ggsave(file, g, width = w, height = h, dpi = dpi, bg = "white", limitsize = FALSE)
  invisible(c(width = w, height = h))
}
