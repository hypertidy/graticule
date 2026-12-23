## graticule 0.5.0

This is a feature release with a breaking change. graticule() and graticule_labels()
now return a data frame with a 'wk' geometry column, rather than 'sp' objects.
The package no longer depends on or imports 'sp', 'raster', or 'geosphere'.

Thank you!

## Test environments

* Linux (Ubuntu 24.04) local, R 4.6.2
* GitHub Actions: Ubuntu (devel, release, oldrel-1), macOS (release), Windows (release)

## R CMD check results

0 errors | 0 warnings | 0 notes

## Reverse dependencies

There are no reverse dependencies on CRAN.
