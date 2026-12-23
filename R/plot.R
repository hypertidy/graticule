#' Plot graticules and labels
#'
#' Base graphics methods for the output of [graticule()] and [graticule_labels()].
#'
#' Graphical parameters `col`, `border`, `lty`, `lwd`, `pch`, and `cex` are recycled along the rows of `x`.
#' @param x object from [graticule()] or [graticule_labels()]
#' @param y ignored
#' @param ... graphical parameters passed to [graphics::lines()], [graphics::polygon()],
#'  [graphics::points()], or [graphics::text()]
#' @param add if `TRUE` add to the current plot
#' @param asp,axes,xlab,ylab,xlim,ylim used to set up a new plot, see [graphics::plot.default()]
#' @param labels text to plot, by default the `lab` column parsed as plotmath expressions
#' @return `x`, invisibly
#' @name plot.graticule
#' @export
#' @examples
#' prj <- "+proj=aea +lat_1=-18 +lat_2=-36 +lon_0=132 +ellps=GRS80"
#' g <- graticule(seq(100, 160, by = 10), seq(-60, -20, by = 10), proj = prj, tiles = TRUE)
#' plot(g, col = c("grey", "white"))
#' text(graticule_labels(seq(100, 160, by = 10), xline = 100, yline = -60, proj = prj))
plot.graticule <- function(x, y, ..., add = FALSE, asp = 1, axes = FALSE, xlab = "", ylab = "",
                           xlim = NULL, ylim = NULL) {
  geom <- x$geometry
  if (!add) {
    bbox <- unclass(wk::wk_bbox(geom))
    if (is.null(xlim)) xlim <- c(bbox$xmin, bbox$xmax)
    if (is.null(ylim)) ylim <- c(bbox$ymin, bbox$ymax)
    graphics::plot(NA, xlim = xlim, ylim = ylim, asp = asp, axes = axes, xlab = xlab, ylab = ylab)
  }
  if (nrow(x) < 1L) return(invisible(x))

  dots <- list(...)
  vary <- names(dots) %in% c("col", "border", "lty", "lwd", "pch", "cex") & lengths(dots) > 0L
  dots[vary] <- lapply(dots[vary], rep_len, nrow(x))
  type <- wk::wk_meta(geom)$geometry_type[1L]
  draw <- if (type == 1L) graphics::points else if (type == 3L) graphics::polygon else graphics::lines
  coords <- wk::wk_coords(geom)
  for (i in split(seq_len(nrow(coords)), coords$feature_id)) {
    ## separate the parts of multi-part lines
    i <- utils::head(unlist(lapply(split(i, coords$part_id[i]), c, NA)), -1L)
    args <- dots
    args[vary] <- lapply(dots[vary], `[`, coords$feature_id[i[1L]])
    do.call(draw, c(list(coords$x[i], coords$y[i]), args))
  }
  invisible(x)
}

#' @rdname plot.graticule
#' @export
text.graticule <- function(x, labels = parse(text = x$lab), ...) {
  if (is.null(x$lab) && missing(labels)) stop("no 'lab' column, 'x' should be from graticule_labels()")
  xy <- wk::wk_coords(x$geometry)
  graphics::text(xy$x, xy$y, labels = labels, ...)
  invisible(x)
}

#' @export
`[.graticule` <- function(x, ...) {
  out <- NextMethod()
  ## without geometry it's just a data frame
  if (is.data.frame(out) && is.null(out[["geometry"]])) class(out) <- "data.frame"
  out
}
