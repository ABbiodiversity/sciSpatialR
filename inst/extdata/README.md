# Reference layers

The default reference bounds and grid that sciSpatialR harmonizes
to, and the nested grids derived from it. All are in **NAD83 /
Alberta 10-TM (Forest), EPSG:3400** — the CRS returned by
`ab_crs()`.

They are built outside the package, by the scripts in
`scripts/r/reference_grids/` of the
[research_cookbook](https://github.com/bgcasey/research_cookbook)
repository, which require access to the ABMI science share:
`01_make_reference_layers.R` writes the rasters here, and
`03_check_reference_layers.R` verifies them.

---

## `alberta.gpkg` — provincial boundary

Accessed with `ab_boundary()`; the default `boundary` argument of
`mask_to_boundary()`.

| | |
| --- | --- |
| Source | `\\ABMI-DATA2\science\spatial_data\boundaries\alberta\AB2020_provincial_boundary.shp` |
| Vintage | 2020 revision (source files dated 2023-12-04) |
| Geometry | 1 dissolved polygon |
| CRS | EPSG:3400 |
| Extent | 170844.33, 865133.52, 5425575.49, 6659344.34 (xmin, xmax, ymin, ymax) |
| Area | 6.6258e+11 m² (662,578 km²) |

Converted from the source shapefile set to a single-file GeoPackage.
The ArcGIS bookkeeping fields `Shape_Leng` and `Shape_Area` were
dropped, since they would go stale if the geometry were ever edited;
use `terra::expanse()` for area.

---

## `grid_1km.tif` — 1 km reference grid

Accessed with `ab_grid()`; the default `ref` argument of
`check_alignment()`, `resample_to_grid()`, `aggregate_to_grid()`, and
the default `raster` argument of `harmonize_crs()`.

| | |
| --- | --- |
| Source | `\\ABMI-DATA2\science\spatial_data\location\GRID1SQKM_AB2020_gdb\GRID1SQKM_AB2020.gdb`, layer `Grid_1KM_revAB2020` |
| Vintage | 2020 revision (source files dated 2023-08-30 / 2023-09-13) |
| CRS | EPSG:3400 |
| Dimensions | 1234 rows × 695 columns (857,630 cells) |
| Resolution | 1000 m × 1000 m |
| Extent | 170616.1822, 865616.1822, 5425532.4311, 6659532.4311 (xmin, xmax, ymin, ymax) |
| Values | `1` for the 664,762 cells of the source grid; `NA` elsewhere |
| Storage | `INT1U`, NoData 0, DEFLATE compressed (~7 KB) |

### Why a raster, not the source polygons

The source file geodatabase is roughly 340 MB — unsuitable for
version control — and every harmonization function in this package
consumes the reference grid as a `SpatRaster`. The template is
therefore built from the grid's own lattice rather than being
re-derived independently.

### Alignment guarantee

The template is snapped to the corner coordinates of the source
polygons, so a cell's raster row and column reproduce its source
`GRID_LABEL` (`"<row>_<col>"`, row 1 at the north edge, column 1 at
the west edge). The build script asserts that the anchor recovered
from several full-size cells agrees to within 1e-6 m, and that the
count of non-`NA` cells equals the 664,762 features in the source
layer.

Note that source cells along the provincial boundary are clipped
polygons of less than 1 km² (`GridArea` in the geodatabase), whereas
every raster cell is a full 1 km². Area-weighted work on edge cells
should go back to the source polygons.

### Not included

The geodatabase also holds `Grid_10KM_revAB2020` (the 1 km geometry
with a `GRID_LABEL_10` attribute) and the `linkid_1km_to_10km`
lookup, which are not packaged here. `GRID_LABEL_10` is reproduced by
`grid_10km.tif` below. Both remain on the network share, in the
source geodatabase listed above.

The raster shipped here is also catalogued on the share at
`\\ABMI-DATA2\science\spatial_data\location\GRID1SQKM_AB2020_raster\`
(as `GRID1SQKM_AB2020.tif`), with a `readme.txt` recording its
lineage from the geodatabase.

---

## `grid_<size>.tif` — nested reference grids

Accessed with `ab_grid(res)`, where `res` is the cell size in metres.
Every grid is derived from the 1 km grid in the same run of
`01_make_reference_layers.R`, so each one traces back to the
source geodatabase; none is read from an earlier output.

| File | `res` | Dimensions (rows × cols) | Filled cells | Size |
| --- | --- | --- | --- | --- |
| `grid_50m.tif` | 50 | 24680 × 13900 | 265,904,800 | 1.3 MB |
| `grid_100m.tif` | 100 | 12340 × 6950 | 66,476,200 | 343 KB |
| `grid_250m.tif` | 250 | 4936 × 2780 | 10,636,192 | 60 KB |
| `grid_500m.tif` | 500 | 2468 × 1390 | 2,659,048 | 18 KB |
| `grid_1km.tif` | 1000 | 1234 × 695 | 664,762 | 7 KB |
| `grid_5km.tif` | 5000 | 248 × 140 | 26,911 | 2 KB |
| `grid_10km.tif` | 10000 | 124 × 70 | 6,834 | 2 KB |

Storage, values, and CRS are as for `grid_1km.tif`: `INT1U`, NoData
0, DEFLATE compressed; `1` for cells in the grid, `NA` elsewhere.

### Fine grids (50 m to 500 m)

Each 1 km cell is split into whole cells (`terra::disagg()`), so the
fine grids share the 1 km extent and north-west corner, and a fine
cell is `1` wherever its 1 km parent is. Fine cells along the
provincial edge may therefore extend slightly outside Alberta, as the
1 km cells do.

Extent: 170616.1822, 865616.1822, 5425532.4311, 6659532.4311.

### Coarse grids (5 km, 10 km)

The coarse grids sit on the lattice of ABMI's 10 km groups
(`GRID_LABEL_10`). Every group is an exact 10 × 10 block of 1 km
cells — verified for all 664,762 cells — whose corner lies **one 1 km
cell west and one north** of the 1 km grid's corner: the 10 km
group of 1 km cell (*r*, *c*) is (⌊*r* / 10⌋ + 1, ⌊*c* / 10⌋ + 1).
`grid_10km.tif` therefore reproduces `GRID_LABEL_10` cell for cell,
and its row and column are the group's label. A coarse cell is `1`
if it holds any 1 km cell.

Extent: 169616.1822, 869616.1822, 5420532.4311, 6660532.4311 — the
1 km rectangle plus 1 km to the west and north, and enough to the
east and south to hold whole 10 km cells. Pad a finer layer to this
extent with `terra::extend()` before aggregating it.

### Nesting

A grid nests in a coarser one only when its cell size divides the
coarser size exactly. Within the set:

| Cell | Nests in |
| --- | --- |
| 50 m | 100 m (2 × 2), 250 m (5 × 5), 500 m, 1 km, 5 km, 10 km |
| 100 m | 500 m (5 × 5), 1 km, 5 km, 10 km — **not** 250 m (250 / 100 = 2.5) |
| 250 m | 500 m (2 × 2), 1 km (4 × 4), 5 km, 10 km |
| 500 m | 1 km (2 × 2), 5 km, 10 km |
| 1 km | 5 km (5 × 5), 10 km (10 × 10) |
| 5 km | 10 km (2 × 2) |

Sizes that do not divide 1000 m (30 m, 150 m, 300 m) or are not a
whole number of kilometres (2.5 km) would straddle 1 km cell edges
and are not provided.

`terra::origin()` differs between the grids because it is reported
modulo the cell size; this is not a sign of misalignment.

### On the share

The same files are catalogued at
`\\ABMI-DATA2\science\spatial_data\location\` as
`GRID50M_AB2020_raster`, `GRID100M_AB2020_raster`,
`GRID250M_AB2020_raster`, `GRID500M_AB2020_raster`,
`GRID5KM_AB2020_raster`, and `GRID10KM_AB2020_raster`, each holding
`<name>.tif` (byte-identical to the packaged file) and a
`readme.txt`.

Polygon versions, clipped to the provincial boundary like the source
grid and carrying the label of every coarser grid each cell nests in
(`GRID_LABEL_100M` … `GRID_LABEL_5KM`, `GRID_LABEL_10`) for joins
across sizes, are built by research_cookbook's
`02_make_nested_grid_gdb.R` into
`GRID_NESTED_AB2020_gdb\GRID_NESTED_AB2020.gdb`.
