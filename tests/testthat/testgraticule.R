gtype <- function(x) unique(as.character(wk::wk_geometry_type_label(wk::wk_meta(x$geometry)$geometry_type)))
bb <- function(x) unlist(unclass(wk::wk_bbox(x$geometry)))
lons <- seq(100, 240, by = 15)
lats <- seq(-85, -30, by = 15)
## EPSG codes can't be used if PROJ has no proj.db
skip_if_no_proj_db <- function() {
  ok <- !inherits(try(reproj::reproj_xy(cbind(0, -80), "EPSG:3031", source = "EPSG:4326"), silent = TRUE), "try-error")
  skip_if_not(ok, "proj.db available")
}
laea <- "+proj=laea +lat_0=-90 +datum=WGS84"

test_that("graticule creation is successful", {
  g <- graticule(lons, lats)
  expect_s3_class(g, c("graticule", "data.frame"), exact = TRUE)
  expect_equal(gtype(g), "linestring")
  expect_equal(g$type, rep(c("meridian", "parallel"), c(length(lons), length(lats))))
  expect_equal(wk::wk_crs(g), "OGC:CRS84")
  expect_equal(nrow(graticule()), 25 + 19)
})

test_that("nverts is the number of vertices", {
  n <- function(...) as.vector(table(wk::wk_coords(graticule(c(0, 20), c(-60, -40), ...)$geometry)$feature_id))
  expect_equal(n(nverts = 20), rep(20, 4))
  expect_equal(n(nverts = 10, tiles = TRUE), 4 * 9 + 1)
})

test_that("lines are traced once, and full parallels are segmentized", {
  g <- graticule(0, c(-60, -30), xlim = c(-180, 180))
  xy <- wk::wk_coords(g$geometry)
  expect_true(all(diff(xy$y[xy$feature_id == 1]) > 0))
  expect_true(all(diff(xy$x[xy$feature_id == 2]) > 0))
  expect_gt(sum(xy$feature_id == 2), 300)
})

test_that("zero-length lines aren't created", {
  g <- graticule(100, seq(-75, -30, by = 10), ylim = c(-75, -30), proj = laea)
  expect_equal(g$type, "meridian")
  expect_equal(graticule(seq(100, 180, by = 10), -50)$type, "parallel")
  expect_equal(nrow(graticule(100, c(-75, -30), xlim = c(100, 180))), 3L)
  expect_equal(nrow(graticule(numeric(0), c(-75, -30), xlim = c(100, 180))), 2L)
  expect_equal(nrow(graticule(c(100, 180), numeric(0), ylim = c(-75, -30))), 2L)
  expect_error(graticule(100, -50), "no non-zero-length lines")
})

test_that("tiles is sensible ", {
  g <- graticule(seq(-180, 180, by = 15), lat = c(-45, -43), tiles = TRUE)
  expect_equal(nrow(g), 24)
  expect_equal(gtype(g), "polygon")
  expect_equal(unname(bb(g)), c(-180, -45, 180, -43))
  expect_error(graticule(89, tiles = TRUE))
  expect_error(graticule(c(10, 11), 5, tiles = TRUE))
  expect_warning(graticule(c(10, 11), c(5, 6), xlim = c(0, 1), tiles = TRUE), "ignored")
})

test_that("tiles use the values given", {
  lats <- c(-80, -73.77, -68, -55, -45)
  g <- graticule(c(0, 5, 20), lats, tiles = TRUE)
  b <- unclass(wk::wk_envelope(g$geometry))
  expect_equal(b$ymin, rep(rev(lats)[-1], each = 2))
  expect_equal(b$ymax, rep(rev(lats)[-5], each = 2))
  expect_equal(b$xmin, rep(c(0, 5), 4))
})

test_that("no longitude warnings", {
  lon <- seq(170, 350, by = 10)
  lat <- c(-50, -40)
  expect_silent(g <- graticule(lon, lat))
  expect_equal(unname(bb(g)), c(170, -50, 350, -40))
  expect_silent(graticule(lon, lat, tiles = TRUE))
  expect_silent(graticule_labels(lon, lat))
})

test_that("labels work", {
  labs <- graticule_labels(c(-180, -20, 0, 190), c(-30, 0), xline = 0, yline = 0)
  expect_equal(gtype(labs), "point")
  expect_equal(labs$lab, c("180*degree", "20*degree*W", "0*degree", "170*degree*W", "30*degree*S", "0*degree"))
  expect_equal(labs$islon, rep(c(TRUE, FALSE), c(4, 2)))
})

test_that("CRS input works", {
  skip_if_no_proj_db()
  a <- graticule(c(0, 20), c(-80, -60), proj = "EPSG:3031")
  expect_equal(wk::wk_crs(a), "EPSG:3031")
  expect_equal(bb(graticule(c(0, 20), c(-80, -60), proj = 3031L)), bb(a))
  expect_error(graticule(proj = NA_character_), "proj")
  skip_if_not_installed("sf")
  expect_equal(bb(graticule(c(0, 20), c(-80, -60), proj = sf::st_crs(3031))), bb(a))
  skip_if_not_installed("sp")
  expect_equal(bb(graticule(c(0, 20), c(-80, -60), proj = sp::CRS("EPSG:3031"))), bb(a))
})

test_that("other longlat systems are used, without wrapping", {
  ed50 <- "+proj=longlat +ellps=intl +towgs84=-87,-98,-121"
  g <- graticule(c(-180, 0, 180), c(-40, 40), proj = ed50)
  expect_equal(wk::wk_crs(g), ed50)
  expect_equal(unname(bb(g))[c(1, 3)], c(-180, 180), tolerance = 1e-4)
  expect_false(isTRUE(all.equal(bb(g), bb(graticule(c(-180, 0, 180), c(-40, 40))), tolerance = 1e-9)))
})

test_that("invisible parts are removed", {
  ortho <- "+proj=ortho +lon_0=147"
  g <- graticule(seq(-180, 150, by = 30), c(-30, 0, 30), xlim = c(-180, 180), proj = ortho)
  expect_true(all(is.finite(as.matrix(wk::wk_coords(g$geometry)[c("x", "y")]))))
  expect_equal(gtype(g), "multilinestring")
  expect_warning(tl <- graticule(seq(-180, 180, by = 30), c(-30, 0, 30), proj = ortho, tiles = TRUE), "dropping")
  expect_true(all(is.finite(bb(tl))))
})

test_that("methods work", {
  pdf(NULL)
  on.exit(dev.off())
  g <- graticule(lons, lats, proj = laea)
  labs <- graticule_labels(lons, lats, proj = laea)
  expect_silent(plot(g, col = 1:3, lty = 2))
  expect_silent(plot(graticule(lons, lats, proj = laea, tiles = TRUE), col = c("grey", "white"), add = TRUE))
  expect_silent(plot(graticule(seq(-180, 150, by = 30), 0, xlim = c(-180, 180), ylim = c(-80, 80), proj = "+proj=ortho +lon_0=147")))
  expect_silent(plot(labs, add = TRUE))
  expect_silent(text(labs[labs$islon, ], pos = 3))
  expect_error(text(g), "lab")
  expect_s3_class(g[1:2, ], "graticule")
  expect_equal(class(g["ID"]), "data.frame")
})

test_that("conversion works", {
  skip_if_no_proj_db()
  g <- graticule(lons, lats, proj = "EPSG:3031")
  if (requireNamespace("terra", quietly = TRUE)) {
    v <- terra::vect(unclass(wk::as_wkb(g$geometry)), crs = wk::wk_crs(g))
    expect_equal(nrow(v), nrow(g))
    expect_equal(terra::geomtype(v), "lines")
  }
  skip_if_not_installed("sf")
  s <- sf::st_as_sf(g)
  expect_equal(s$type, g$type)
  expect_equal(sf::st_crs(s), sf::st_crs(3031))
})
