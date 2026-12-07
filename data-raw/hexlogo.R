# Hex logo -----------------------------------------------------------------
#
# Generates the package hex logo (man/figures/logo.png): a Voronoi mosaic
# styled as a runoff map, where each cell is the area a polling place serves
# and its color is the vote share of a blue or an orange candidate. Colors
# come from ekioplot. A hemicycle alternative is kept, commented out, at the
# end of the file.
#
# Run from the package root: source("data-raw/hexlogo.R")

library(ggplot2)
library(sf)
library(ekioplot)

sf_use_s2(FALSE)

sysfonts::font_add_google("Host Grotesk", "Host Grotesk")
showtext::showtext_opts(dpi = 400)
showtext::showtext_auto()

# Colors -------------------------------------------------------------------

navy_dark <- unname(ekio_pal("blue")["800"])
white <- "#FFFFFF"
black <- "#000000"

runoff <- c(
  unname(ekio_pal("blue")[c("800", "600", "400", "300")]),
  unname(ekio_pal("orange")[c("200", "300", "400", "500")])
)

# Hexagon ------------------------------------------------------------------

# Pointy-top hexagon of radius 1
hex_xy <- function(r = 1) {
  angle <- (90 + 60 * 0:5) * pi / 180
  return(data.frame(x = r * cos(angle), y = r * sin(angle)))
}

hex_sf <- function(r = 1) {
  xy <- as.matrix(hex_xy(r))
  return(st_sfc(st_polygon(list(rbind(xy, xy[1, ])))))
}

hex <- hex_sf()

clip_band <- function(y0, y1) {
  rect <- st_polygon(list(rbind(
    c(-1, y0),
    c(1, y0),
    c(1, y1),
    c(-1, y1),
    c(-1, y0)
  )))
  return(st_sf(geometry = st_intersection(hex, st_sfc(rect))))
}

# Voronoi cells ------------------------------------------------------------

# Seeds sit on a jittered hexagonal grid, which avoids thin slivers
make_voronoi <- function(spacing, jitter) {
  grid <- st_make_grid(
    st_buffer(hex, 0.3),
    cellsize = spacing,
    square = FALSE,
    what = "centers"
  )
  xy <- st_coordinates(grid)
  xy <- xy + matrix(runif(length(xy), -jitter, jitter), ncol = 2)
  pts <- st_sfc(lapply(seq_len(nrow(xy)), \(i) st_point(xy[i, ])))

  cells <- st_voronoi(st_union(pts), envelope = st_buffer(hex, 1))
  cells <- st_sf(st_collection_extract(cells, "POLYGON"))
  return(cells)
}

# A smooth spatial field plus noise splits the cells between candidates
color_runoff <- function(cells) {
  xy <- st_coordinates(st_centroid(st_geometry(cells)))
  z <- sin(2.2 * xy[, 1] + 0.6) + 0.9 * xy[, 2] + rnorm(nrow(xy), 0, 0.35)
  breaks <- quantile(z, 0:8 / 8)
  cells$fill <- runoff[cut(z, breaks, include.lowest = TRUE)]
  return(cells)
}

# The seed fixes both the cell layout and the colors
set.seed(8)
cells <- make_voronoi(spacing = 0.26, jitter = 0.09)
cells <- color_runoff(cells)
cells <- st_intersection(cells, hex)

band <- clip_band(-0.16, 0.18)

# Plot ---------------------------------------------------------------------

logo <- ggplot() +
  geom_sf(data = cells, aes(fill = fill), color = white, linewidth = 0.9) +
  geom_sf(data = band, fill = navy_dark, color = white, linewidth = 0.9) +
  annotate(
    "text",
    x = 0,
    y = 0.01,
    label = "eleicoesbr",
    family = "Host Grotesk",
    fontface = "bold",
    color = white,
    size = 6.2
  ) +
  geom_polygon(
    data = hex_xy(),
    aes(x, y),
    fill = NA,
    color = black,
    linewidth = 1.6
  ) +
  scale_fill_identity() +
  coord_sf(
    xlim = c(-0.88, 0.88),
    ylim = c(-1.02, 1.02),
    expand = FALSE,
    clip = "off",
    datum = NA
  ) +
  theme_void() +
  theme(
    plot.background = element_rect(fill = "transparent", color = NA),
    legend.position = "none",
    plot.margin = margin(4, 4, 4, 4)
  )

# Save ---------------------------------------------------------------------

# Same size as a hexSticker sticker
ggsave(
  here::here("man", "figures", "logo.png"),
  logo,
  width = 43.9,
  height = 50.8,
  units = "mm",
  dpi = 400,
  bg = "transparent"
)

cli::cli_alert_success("Saved {.path man/figures/logo.png}")

# Backup: hemicycle --------------------------------------------------------
#
# Seats on concentric arcs, one wedge per party, on a cream background.
# Uncomment to render it to man/figures/logo-hemicycle.png.
#
# cream <- "#EFE8DC"
# navy <- unname(ekio_pal("blue")["700"])
# full <- unname(unclass(ekio_pal("full")))
# party_cols <- c(
#   full[5], # red
#   full[2], # orange
#   full[4], # gold
#   unname(ekio_pal("gray")["400"]),
#   unname(ekio_pal("blue")["400"]),
#   navy,
#   full[3] # teal
# )
# party_share <- c(0.08, 0.17, 0.12, 0.2, 0.15, 0.18, 0.1)
#
# # Ordering seats by angle across rows makes each party a wedge
# make_hemicycle <- function(r_in, r_out, rows, n, dy) {
#   radii <- seq(r_in, r_out, length.out = rows)
#   per_row <- round(radii / sum(radii) * n)
#   seats <- do.call(rbind, lapply(seq_len(rows), function(i) {
#     data.frame(theta = seq(pi, 0, length.out = per_row[i]), r = radii[i])
#   }))
#   seats$x <- seats$r * cos(seats$theta)
#   seats$y <- seats$r * sin(seats$theta) + dy
#   pos <- rank(-seats$theta, ties.method = "first") / nrow(seats)
#   party <- findInterval(pos, cumsum(party_share), left.open = TRUE) + 1
#   seats$fill <- party_cols[party]
#   return(seats)
# }
#
# seats <- make_hemicycle(0.3, 0.74, rows = 6, n = 105, dy = -0.08)
#
# logo_hemicycle <- ggplot() +
#   geom_sf(data = st_sf(geometry = hex), fill = cream, color = NA) +
#   geom_point(data = seats, aes(x, y, color = fill), size = 1.45) +
#   annotate(
#     "text",
#     x = 0,
#     y = -0.47,
#     label = "eleicoesbr",
#     family = "Host Grotesk",
#     fontface = "bold",
#     color = navy,
#     size = 6
#   ) +
#   geom_polygon(
#     data = hex_xy(),
#     aes(x, y),
#     fill = NA,
#     color = "#191A1C",
#     linewidth = 1.6
#   ) +
#   scale_color_identity() +
#   coord_sf(
#     xlim = c(-0.88, 0.88),
#     ylim = c(-1.02, 1.02),
#     expand = FALSE,
#     clip = "off",
#     datum = NA
#   ) +
#   theme_void() +
#   theme(
#     plot.background = element_rect(fill = "transparent", color = NA),
#     legend.position = "none",
#     plot.margin = margin(4, 4, 4, 4)
#   )
#
# ggsave(
#   here::here("man", "figures", "logo-hemicycle.png"),
#   logo_hemicycle,
#   width = 43.9,
#   height = 50.8,
#   units = "mm",
#   dpi = 400,
#   bg = "transparent"
# )
