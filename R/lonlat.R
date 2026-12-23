#' Add longitude latitude lines to a plot
#'
#' Use the coordinates of the input raster to generate coordinate rasters, these are
#' then used in a contour plot.
#'
#' Plot is added to an existing plot by default. This function requires the terra package.
#'
#' @param x input SpatRaster, or an object that can be converted with [terra::rast()]
#' @param na.rm logical, remove missing values from generated coordinates
#' @param ... passed to [terra::contour()]
#' @param plot logical, plot the result
#' @param add logical, add to current plot or instantiate one
#' @param lon if TRUE, only longitude plotted
#' @param lat if TRUE (and `lon = FALSE`) only latitude plotted
#'
#' @export
#' @return (invisibly) SpatRaster with longitude and latitude values of the input as two layers 'lon' and 'lat',
#'  otherwise this function used for side-effect (drawing on a plot)
#' @examplesIf requireNamespace("terra", quietly = TRUE)
#' plot(c(-180, 180), c(-90, 90))
#' lonlat(terra::rast())
#'
#' p <- terra::project(terra::rast(), "+proj=igh")
#' lonlat(p, add = FALSE)
#' lonlat(p, levels = seq(-180, 180, by  =15), add = FALSE)
#'
#' lonlat(p, levels = seq(-180, 180, by = 5), add = FALSE, lon = TRUE)
#' lonlat(p, levels = seq(-180, 180, by = 15), add = TRUE, lat = TRUE)
lonlat <- function(x, na.rm = FALSE, lon = FALSE, lat = FALSE, ..., plot = TRUE, add = TRUE) {
  if (!requireNamespace("terra", quietly = TRUE)) stop("lonlat() requires the terra package")
  if (!inherits(x, "SpatRaster")) x <- terra::rast(x)
  x <- x[[1]]
  cell <- seq_len(terra::ncell(x))
  xy <- terra::xyFromCell(x, cell)
  crs <- terra::crs(x)
  if (is.na(crs) || !nzchar(crs)) {
    message("no projection metadata on raster, assuming longlat")
  } else if (!terra::is.lonlat(x)) {
    xy <- suppressWarnings(reproj::reproj_xy(xy, lonlat_proj(), source = crs))
  }
  xy[!is.finite(xy)] <- NA
  if (na.rm) xy[is.na(terra::values(x)[, 1L]), ] <- NA
  out <- terra::rast(x, nlyrs = 2L)
  terra::values(out) <- xy
  names(out) <- c("lon", "lat")
  if (plot) {
    dolon <- lon || !lat
    if (dolon) terra::contour(out[["lon"]], add = add, ...)
    if (!lon) terra::contour(out[["lat"]], add = add || dolon, ...)
  }
  invisible(out)
}
