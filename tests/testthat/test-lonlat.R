test_that("lonlat works", {
  skip_if_not_installed("terra")
  pdf(NULL)
  on.exit(dev.off())
  r <- terra::rast(terra::ext(0, 40, -60, -20), nrows = 10, ncols = 10, crs = "EPSG:4326", vals = 1:100)
  r[1:20] <- NA
  ll <- lonlat(r, plot = FALSE)
  expect_equal(names(ll), c("lon", "lat"))
  expect_equal(unname(terra::values(ll)), unname(terra::xyFromCell(r, 1:100)))
  expect_equal(sum(is.na(terra::values(lonlat(r, na.rm = TRUE, plot = FALSE)[["lat"]]))), 20)
  ## nothing plotted yet
  expect_silent(lonlat(r, lat = TRUE, add = FALSE))

  p <- terra::rast(terra::ext(-1e6, 1e6, -1e6, 1e6), nrows = 5, ncols = 5, crs = "EPSG:3031")
  expect_equal(terra::values(lonlat(p, plot = FALSE))[13, "lat"], c(lat = -90))
  terra::crs(r) <- ""
  expect_message(lonlat(r, plot = FALSE), "assuming longlat")
})
