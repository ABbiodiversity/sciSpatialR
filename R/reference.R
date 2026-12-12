# ---
# title: reference — default Alberta reference bounds, grid, and CRS
# author: Brendan Casey
# created: 2026-08-12
# inputs:
#   inst/extdata/alberta.gpkg - Alberta provincial boundary (2020)
#   inst/extdata/grid_1km.tif - 1 km reference grid template
#   inst/extdata/grid_{50m,100m,250m,500m,5km,10km}.tif - nested
#     reference grids derived from the 1 km grid
# outputs: SpatVector boundary, SpatRaster grid, CRS string
# notes:
#   Accessors for the layers every harmonization function in this
#   package defaults to.  Alberta-focused workflows harmonize to the
#   ABMI 1 km grid in NAD83 / Alberta 10-TM Forest (EPSG:3400), so
#   these are the defaults rather than something each caller has to
#   supply.  ab_grid(res) also returns the nested grids, built by
#   scripts/r/reference_grids/01_make_reference_layers.R in the
#   research_cookbook repository.
#
#   Layers are read from disk on every call rather than cached in a
#   package environment: terra objects hold external pointers that
#   become invalid across sessions, and the files are small enough
#   (compressed presence masks) that re-reading costs little.
#   Raster values are not loaded until they are used.
#
#   See inst/extdata/README.md for provenance of both layers.
# ---

# 1. ab_crs -----------------------------------------------------

#' Default coordinate reference system for Alberta workflows
#'
#' Returns the CRS that sciSpatialR harmonizes to: NAD83 / Alberta
#' 10-TM (Forest), `EPSG:3400`.  This is the CRS of both
#' [ab_boundary()] and [ab_grid()].
#'
#' @return A length-one character string, `"EPSG:3400"`, suitable
#'   for [terra::project()], [sf::st_transform()], and friends.
#'
#' @examples
#' ab_crs()
#'
#' @export
ab_crs <- function() {
  "EPSG:3400"
}


# 2. ab_boundary ------------------------------------------------

#' Alberta provincial boundary
#'
#' Returns the 2020 revision of the Alberta provincial boundary as a
#' single dissolved polygon in [ab_crs()].  This is the default
#' boundary used by [mask_to_boundary()].
#'
#' @return A `SpatVector` containing one polygon.
#'
#' @seealso [mask_to_boundary()] to clip a raster to this boundary.
#'
#' @examples
#' \dontrun{
#' ab <- ab_boundary()
#' terra::ext(ab)
#' }
#'
#' @export
ab_boundary <- function() {
  terra::vect(.reference_path("alberta.gpkg"))
}


# 3. ab_grid ----------------------------------------------------

#' ABMI reference grids, 50 m to 10 km
#'
#' Returns an Alberta reference grid as a template `SpatRaster` in
#' [ab_crs()].  The default is the ABMI 1 km grid: 1234 rows by 695
#' columns of 1000 m cells.  Cells belonging to the grid hold the
#' value 1; cells outside it are `NA`.
#'
#' The 1 km grid is the default reference grid for
#' [check_alignment()], [resample_to_grid()], and [harmonize_crs()],
#' so harmonized layers share one CRS, extent, resolution, and
#' origin by default.  Pass any other grid as their `ref` (or
#' `raster`) argument, e.g. `resample_to_grid(x, ref = ab_grid(250))`.
#'
#' The 1 km template is snapped to the lattice of the source grid
#' polygons, so a cell's raster row and column reproduce its source
#' `GRID_LABEL` (`"<row>_<col>"`, row 1 at the north edge, column 1
#' at the west edge).
#'
#' @section Nesting:
#' Every grid nests exactly in every coarser grid whose cell size
#' it divides, so layers on different grids stack after a plain
#' [terra::aggregate()], with no resampling:
#'
#' | Cell | Nests in |
#' |---|---|
#' | 50 m | 100 m, 250 m, 500 m, 1 km, 5 km, 10 km |
#' | 100 m | 500 m, 1 km, 5 km, 10 km (not 250 m) |
#' | 250 m | 500 m, 1 km, 5 km, 10 km |
#' | 500 m | 1 km, 5 km, 10 km |
#' | 1 km | 5 km, 10 km |
#' | 5 km | 10 km |
#'
#' Grids of 1 km and finer share the 1 km grid's extent and
#' north-west corner, and a fine cell is 1 wherever its 1 km parent
#' is.  The 5 km and 10 km grids sit on the lattice of ABMI's 10 km
#' groups (`GRID_LABEL_10` in the source geodatabase), whose corner
#' lies 1 km west and 1 km north of the 1 km corner, so the 10 km
#' grid reproduces those groups cell for cell.  Their extent is
#' therefore wider than the 1 km grid's (70 x 124 cells of 10 km);
#' pad a fine layer to it with [terra::extend()] before aggregating.
#' A coarse cell is 1 if it holds any 1 km cell.
#'
#' [terra::origin()] differs between grids because it is reported
#' modulo the cell size; it is not a sign of misalignment.
#'
#' The same grids, as polygons clipped to the provincial boundary
#' and carrying every coarser grid's label for attribute joins, are
#' held on the ABMI science share in
#' `spatial_data/location/GRID_NESTED_AB2020_gdb`.
#'
#' @param res Numeric; cell size in metres.  One of 50, 100, 250,
#'   500, 1000 (default), 5000, or 10000.
#'
#' @return A `SpatRaster` with a single layer named after the grid,
#'   e.g. `grid_1km` or `grid_250m`.
#'
#' @seealso [resample_to_grid()] to harmonize a layer onto a grid;
#'   [check_alignment()] to test a layer against one.
#'
#' @examples
#' \dontrun{
#' ref <- ab_grid()
#' terra::res(ref)
#' terra::ext(ref)
#'
#' # A 250 m layer stacks on the 1 km grid after aggregation
#' fine <- ab_grid(250)
#' terra::compareGeom(terra::aggregate(fine, 4), ref)
#'
#' # Coarse grids: pad first, then aggregate
#' grid_10km <- ab_grid(10000)
#' padded <- terra::extend(ref, terra::ext(grid_10km))
#' terra::compareGeom(terra::aggregate(padded, 10), grid_10km)
#' }
#'
#' @export
ab_grid <- function(res = 1000) {
  terra::rast(.reference_path(.grid_file(res)))
}


# Internal helpers ------------------------------------------------

#' File name of the packaged reference grid for a cell size
#'
#' @param res Numeric; cell size in metres.
#' @return A file name within `inst/extdata`.
#' @noRd
.grid_file <- function(res) {
  sizes <- c(50, 100, 250, 500, 1000, 5000, 10000)
  files <- c(
    "grid_50m.tif", "grid_100m.tif", "grid_250m.tif",
    "grid_500m.tif", "grid_1km.tif", "grid_5km.tif",
    "grid_10km.tif"
  )
  if (!is.numeric(res) || length(res) != 1 || is.na(res) ||
      !res %in% sizes) {
    stop(
      "`res` must be one of ", paste(sizes, collapse = ", "),
      " (metres). Other sizes do not nest in the ABMI 1 km grid.",
      call. = FALSE
    )
  }
  files[match(res, sizes)]
}

#' Resolve the path to a packaged reference layer
#'
#' @param file Character; file name within `inst/extdata`.
#' @return An absolute file path.
#' @noRd
.reference_path <- function(file) {
  path <- system.file("extdata", file, package = "sciSpatialR")
  if (!nzchar(path) || !file.exists(path)) {
    stop(
      "Reference layer '", file, "' not found in the installed ",
      "package. Reinstall sciSpatialR.",
      call. = FALSE
    )
  }
  path
}

# End of script ----
