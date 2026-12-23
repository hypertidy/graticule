# graticule 0.5.0

BREAKING CHANGES

* `graticule()` and `graticule_labels()` now return a data frame with a 'wk' geometry column, rather than
 sp objects. There are `plot()` and `text()` methods for these, and see `?graticule` for conversion to sf and terra. 
 
* `lonlat()` now returns a SpatRaster with layers 'lon' and 'lat', and requires the terra package (in Suggests).
 
* The sp, raster, and geosphere packages are no longer required, and sp is no longer attached. 

BUG FIXES AND IMPROVEMENTS

* Tiles now use the actual values of `lons` and `lats`, previously irregular values were replaced by 
 regular spacing over the same range. 

* Zero-length lines are no longer created, so a single meridian or parallel is possible (#12, thanks to 
 @M-Colley for the fix in #24). 

* Lines are no longer traced twice (there and back), and parallels spanning 360 degrees are now properly segmentized. 
 
* `nverts` is now the actual number of vertices in each line, and is used for the edges of tiles. 

* Lines are broken where not visible in a projection, and tiles not entirely visible are dropped with a warning. 
 
* Lines have a `type` column, 'meridian' or 'parallel'. 

* `proj` may be a string, an EPSG integer, or a CRS object from sf or sp. 

* `lonlat(lat = TRUE, add = FALSE)` now creates a new plot. 

# graticule 0.4.0

* Fixed namespace doc thanks to CRAN.

# graticule 0.3.0

* Remove checks for tests upset by package startup messages. 

# graticule 0.2.0

* Now return values of functions are documented. 

* Now import the reproj package for the coordinate transformation support. 

* Removed function `pathologicule()`, no one will miss it. Might reappear as {gridicule} when we have
better PROJ support. 

* Removed unused methods package from Imports. 

* Removed rgdal, maptools, rworldmap, oce from Suggests, and tested check succeeds without
 those being installed. 

* New function `lonlat()` for quick and dirty plots and to generate fields of longitude and  
 latitude. 

* update for #16, not great still but better



# graticule 0.1.6

* Release to fix problems on CRAN, unused LazyData and dep on rmarkdown. 

* Remove warnings from geosphere about longitude, thanks to @Maschette for the suggestion. 

* Fix bug caused by new tile creation. https://github.com/AustralianAntarcticDivision/SOmap/issues/66

* Tile and line graticules are now created by the same process, which discretizes
to a default value of 5e4m (50km). This is settable with `options(graticule.mindist = )`. 

* graticule no longer shares the extra dependency from raster on rgeos, rasterToPolygons is no longer used

* Added supporting information to the package. 


     VERSION 0.1.2

o specify LCC standard parallels explicitly to avoid problems from some PROJ.4 installations

     VERSION 0.1.0

o new function pathologicule to draw the other projection

    VERSION 0.0.3

o upgraded for release

o added ice file raw data for vignette

    VERSION 0.0.2

o added tiles option to graticule to return polygons

o added a readme for the GitHub front page

    VERSION 0.0.1

o basics working

