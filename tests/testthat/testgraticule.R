context("Basic function")

test_that("graticule creation is successful", {
  expect_that(graticule(seq(100, 240, by = 15), seq(-85, -30, by = 15)), is_a("SpatialLinesDataFrame"))
  expect_that(graticule(seq(100, 240, by = 15), seq(-85, -30, by = 15), nverts = 20), is_a("SpatialLinesDataFrame"))
  expect_that(graticule(seq(100, 240, by = 15), seq(-85, -30, by = 15), nverts = 100, xlim = c(-180, 180), ylim = c(-60, -30)), is_a("SpatialLinesDataFrame"))

})

test_that("labels work", {
  expect_that(graticule_labels(seq(100, 240, by = 15), seq(-85, -30, by = 15)), is_a("SpatialPointsDataFrame"))
})

test_that("single line / zero-extent axis does not create degenerate lines", {
  proj <- "+proj=lcc +lon_0=140 +lat_0=-50 +lat_1=-70 +lat_2=-40 +datum=WGS84"
  g_lon <- graticule(100, seq(-75, -30, by = 10), ylim = c(-75, -30), proj = proj)
  expect_s4_class(g_lon, "SpatialLinesDataFrame")
  expect_equal(length(g_lon), 1L)
  expect_true(all(sp::SpatialLinesLengths(g_lon) > 0))

  g_lat <- graticule(seq(100, 180, by = 10), -50, xlim = c(100, 180), proj = proj)
  expect_s4_class(g_lat, "SpatialLinesDataFrame")
  expect_equal(length(g_lat), 1L)
  expect_true(all(sp::SpatialLinesLengths(g_lat) > 0))

  g_explicit <- graticule(100, c(-75, -30), xlim = c(100, 180), ylim = c(-75, -30))
  expect_equal(length(g_explicit), 3L)
  expect_true(all(sp::SpatialLinesLengths(g_explicit) > 0))

  expect_equal(length(graticule(lons = numeric(0), lats = c(-75, -30), xlim = c(100, 180))), 2L)
  expect_equal(length(graticule(lons = c(100, 180), lats = numeric(0), ylim = c(-75, -30))), 2L)

  expect_error(graticule(100, -50))
  expect_error(graticule(c(100, 180), c(-75, -30), xlim = c(100, 100), ylim = c(-50, -50)))
})

