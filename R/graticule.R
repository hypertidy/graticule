## default lon,lat CRS used for input, and for output when `proj` is not given
lonlat_crs <- function() "OGC:CRS84"

## the same for transformations, a PROJ string doesn't need proj.db (missing in some binary builds of PROJ)
lonlat_proj <- function() "+proj=longlat +datum=WGS84"

## text definition of a CRS from a string, an EPSG integer, or an sf or sp CRS
crs_string <- function(proj) {
  if (is.null(proj)) return(lonlat_crs())
  if (isS4(proj) && methods::is(proj, "CRS")) {
    ## sp::CRS, WKT is stored in the comment
    out <- comment(proj)
    if (is.null(out)) out <- methods::slot(proj, "projargs")
  } else {
    out <- wk::wk_crs_proj_definition(proj)
  }
  out <- as.character(out)
  if (length(out) != 1L || is.na(out) || !nzchar(out)) {
    stop("'proj' must be a single, valid coordinate reference system")
  }
  out
}

## project a matrix of lon,lat
to_proj <- function(xy, proj) {
  xy <- unname(as.matrix(xy))
  if (identical(proj, lonlat_crs()) || nrow(xy) < 1L) return(xy)
  out <- reproj::reproj_xy(xy, proj, source = lonlat_proj())
  out <- unname(as.matrix(out)[, 1:2, drop = FALSE])
  ## datum shifts between longlat systems can wrap at the antimeridian, keep the input continuous
  shift <- out - xy
  turns <- round(shift[, 1L] / 360)
  if (all(is.finite(out)) && all(abs(shift - cbind(turns * 360, 0)) < 1)) {
    out[, 1L] <- out[, 1L] - turns * 360
  }
  out
}

graticule_mindist <- function() {
  mindist <- getOption("graticule.mindist")
  if (!is.numeric(mindist) || length(mindist) != 1L || !is.finite(mindist) || mindist <= 0) {
    mindist <- 5e4
    warning(sprintf("option('graticule.mindist') is malformed, using %fm", mindist))
  }
  mindist
}

## vertices along a meridian (constant lon) or a parallel (constant lat), both are rhumb lines
## so the distance is simple, and it doesn't wrap for parallels longer than 180 degrees
segmentize <- function(lon, lat, nverts = NULL) {
  if (is.null(nverts)) {
    rad <- pi / 180
    dist <- 6378137 * rad * max(abs(diff(lat)), abs(diff(lon)) * cos(lat[1L] * rad))
    nverts <- ceiling(dist / graticule_mindist()) + 1
  }
  nverts <- max(nverts, 3)
  cbind(seq(lon[1L], lon[2L], length.out = nverts),
        seq(lat[1L], lat[2L], length.out = nverts))
}

## a set of attributes with a wk geometry column
new_graticule <- function(x, geometry) {
  x$geometry <- geometry
  rownames(x) <- NULL
  class(x) <- c("graticule", "data.frame")
  x
}

## list of matrices to wk lines, broken where vertices have no projected location
## returns the geometry and an index of which lines remain
wk_lines <- function(x, crs) {
  parts <- lapply(x, function(m) {
    ok <- is.finite(m[, 1L]) & is.finite(m[, 2L])
    runs <- split(which(ok), cumsum(!ok)[ok])
    lapply(runs[lengths(runs) > 1L], function(i) m[i, , drop = FALSE])
  })
  n <- lengths(parts)
  feature <- rep(seq_along(parts), n)
  parts <- unlist(parts, recursive = FALSE, use.names = FALSE)
  if (length(parts) < 1L) stop("no part of the graticule is visible in this projection")
  xy <- do.call(rbind, parts)
  geom <- wk::wk_linestring(wk::xy(xy[, 1L], xy[, 2L], crs = crs),
                            feature_id = rep(seq_along(parts), vapply(parts, nrow, 1L)))
  if (any(n > 1L)) {
    geom <- wk::wk_collection(geom, geometry_type = wk::wk_geometry_type("multilinestring"),
                              feature_id = feature)
  }
  list(geometry = geom, index = which(n > 0L))
}

graticule_tiles <- function(lons, lats, nverts = NULL, proj = lonlat_crs()) {
  lons <- sort(unique(lons))
  lats <- sort(unique(lats), decreasing = TRUE)
  if (length(lons) < 2) stop("tiles need at least 2 unique values in `lons`")
  if (length(lats) < 2) stop("tiles need at least 2 unique values in `lats`")
  if (is.null(nverts)) nverts <- 24

  ## raster order, west to east along each row from the north
  tile <- expand.grid(i = seq_len(length(lons) - 1L), j = seq_len(length(lats) - 1L))
  rings <- lapply(seq_len(nrow(tile)), function(k) {
    x <- lons[tile$i[k] + 0:1]
    y <- lats[tile$j[k] + 1:0]
    edges <- list(segmentize(x, y[c(1, 1)], nverts), segmentize(x[c(2, 2)], y, nverts),
                  segmentize(rev(x), y[c(2, 2)], nverts), segmentize(x[c(1, 1)], rev(y), nverts))
    ring <- do.call(rbind, lapply(edges, function(e) e[-nrow(e), , drop = FALSE]))
    to_proj(rbind(ring, ring[1L, ]), proj)
  })
  ok <- vapply(rings, function(m) all(is.finite(m)), TRUE)
  if (!any(ok)) stop("no complete tile is visible in this projection")
  if (!all(ok)) warning(sprintf("dropping %i tiles not entirely visible in this projection", sum(!ok)))
  rings <- rings[ok]
  xy <- do.call(rbind, rings)
  geom <- wk::wk_polygon(wk::xy(xy[, 1L], xy[, 2L], crs = proj),
                         feature_id = rep(seq_along(rings), vapply(rings, nrow, 1L)))
  new_graticule(data.frame(ID = as.character(seq_along(rings)), type = "tile"), geom)
}

## as per sp::degreeLabelsEW / sp::degreeLabelsNS
degreeLabelsEW <- function(x) {
  x <- ifelse(x > 180, x - 360, x)
  pos <- sign(x) + 2L
  pos[abs(x) == 180] <- 2L
  paste0(abs(x), "*degree", c("*W", "", "*E")[pos])
}

degreeLabelsNS <- function(x) {
  paste0(abs(x), "*degree", c("*S", "", "*N")[sign(x) + 2L])
}

#' Create graticule lines.
#'
#' Specify the creation of lines along meridians by specifying their placement
#' at particular \code{lons} (longitudes) and \code{lats} (latitudes) and their extents
#' with \code{xlim} (extent of parallel line in longitude) and \code{ylim} (extent of meridional line in latitude).
#'
#' Provide a coordinate reference system in \code{proj} to return the graticule lines in this projection. If this is
#' not specified the graticule lines are returned in longitude latitude, \code{"OGC:CRS84"}.
#'
#' All segments are discretized as rhumb lines at \code{getOption("graticule.mindist")} metres, which
#' defaults to \code{5e4}, unless \code{nverts} is given. For tiles each edge has 24 vertices by default.
#'
#' The arguments \code{xlim} and \code{ylim} are ignored if \code{tiles} is \code{TRUE}. Tile boundaries are
#' exactly the values in \code{lons} and \code{lats}.
#'
#' Lines that would have zero length are not created, so a single meridian can be created with one value in
#' \code{lons} and a range in \code{ylim} or \code{lats}. Lines are broken where they aren't visible in the
#' projection, and tiles that aren't entirely visible are dropped with a warning.
#'
#' The geometry column is a 'wk' vector, so the result can be used with any package that works with those. Use
#' \code{sf::st_as_sf(x)} to convert to sf, or \code{terra::vect(unclass(wk::as_wkb(x$geometry)), crs = wk::wk_crs(x))}
#' for the geometry in terra. Note that terra also has a function called \code{graticule}, so use
#' \code{graticule::graticule()} if both packages are attached.
#' @param lons longitudes for meridional lines
#' @param lats latitudes for parallel lines
#' @param nverts number of discrete vertices for each line, or for each edge of a tile (minimum 3)
#' @param xlim maximum range of parallel lines
#' @param ylim maximum range of meridional lines
#' @param proj optional coordinate reference system for output object, a string accepted by PROJ (such as 'EPSG:3031',
#'  a PROJ.4 string, or WKT), an EPSG integer, or a CRS object from sf or sp
#' @param tiles if \code{TRUE} return polygons as output
#' @return data frame of class 'graticule' with columns \code{ID}, \code{type} ("meridian", "parallel", or "tile")
#'  and \code{geometry}, a wk vector of lines or polygons
#' @seealso [plot.graticule()]
#' @export
#' @examples
#' graticule()
#' plot(graticule(seq(-180, 165, by = 15), seq(-80, -40, by = 10),
#'    xlim = c(-180, 180), proj = "+proj=stere +lat_0=-90 +lat_ts=-71 +datum=WGS84"))
graticule <- function(lons, lats, nverts = NULL, xlim, ylim, proj = NULL, tiles = FALSE) {
  proj <- crs_string(proj)
  if (missing(lons)) lons <- seq(-180, 180, by = 15)
  if (missing(lats)) lats <- seq(-90, 90, by = 10)

  if (tiles) {
    if (!missing(xlim)) warning("xlim is ignored if 'tiles = TRUE'")
    if (!missing(ylim)) warning("ylim is ignored if 'tiles = TRUE'")
    return(graticule_tiles(lons, lats, nverts = nverts, proj = proj))
  }

  xlim <- if (!missing(xlim)) range(xlim) else if (length(lons)) range(lons) else c(0, 0)
  ylim <- if (!missing(ylim)) range(ylim) else if (length(lats)) range(lats) else c(0, 0)
  ## don't create zero-length lines
  if (!isTRUE(diff(ylim) > 0)) lons <- numeric(0)
  if (!isTRUE(diff(xlim) > 0)) lats <- numeric(0)
  if (length(lons) + length(lats) < 1L) {
    stop("cannot create graticule: no non-zero-length lines")
  }

  xy <- c(lapply(lons, function(x) segmentize(c(x, x), ylim, nverts)),
          lapply(lats, function(y) segmentize(xlim, c(y, y), nverts)))
  type <- rep(c("meridian", "parallel"), c(length(lons), length(lats)))
  l <- wk_lines(lapply(xy, to_proj, proj = proj), crs = proj)
  new_graticule(data.frame(ID = as.character(seq_along(l$index)), type = type[l$index]), l$geometry)
}

#' Create graticule labels.
#'
#' Returns a set of points with labels, for plotting in conjuction with \code{\link{graticule}}.
#'
#' Points are returned in the projection of \code{proj} if given, or longitude latitude.
#' @param lons longitudes for meridional labels
#' @param lats latitudes for parallel labels
#' @param xline meridian/s for placement of parallel labels
#' @param yline parallel/s for placement of meridian labels
#' @inheritParams graticule
#' @export
#' @return data frame of class 'graticule' with columns \code{lab} (text for use with \code{parse()}), \code{islon}
#'  (\code{TRUE} for longitude labels), and \code{geometry}, a wk vector of points
#' @seealso [text.graticule()]
#' @examples
#' xx <- c(100, 120, 160, 180)
#' yy <- c(-80,-70,-60, -50,-45, -30)
#' prj <- "+proj=lcc +lon_0=150 +lat_0=-80 +lat_1=-85 +lat_2=-75 +ellps=WGS84"
#' plot(graticule(lons = xx, lats = yy,  proj = prj))
#' labs <- graticule_labels(lons = xx, lats = yy, xline = 100, yline = -80,  proj = prj)
#' op <- par(xpd = NA)
#' text(labs, pos = c(2, 1)[labs$islon + 1])
#' par(op)
graticule_labels <- function(lons, lats, xline, yline, proj = NULL) {
  proj <- crs_string(proj)
  if (missing(lons)) lons <- seq(-180, 180, by = 15)
  if (missing(lats)) lats <- seq(-90, 90, by = 10)
  if (missing(xline)) xline <- lons
  if (missing(yline)) yline <- lats

  lonlabs <- expand.grid(x = lons, y = yline)
  latlabs <- expand.grid(x = xline, y = lats)
  xy <- to_proj(rbind(lonlabs, latlabs), proj)
  d <- data.frame(lab = c(degreeLabelsEW(lonlabs$x), degreeLabelsNS(latlabs$y)),
                  islon = rep(c(TRUE, FALSE), c(nrow(lonlabs), nrow(latlabs))))
  ok <- is.finite(xy[, 1L]) & is.finite(xy[, 2L])
  new_graticule(d[ok, , drop = FALSE], wk::xy(xy[ok, 1L], xy[ok, 2L], crs = proj))
}
