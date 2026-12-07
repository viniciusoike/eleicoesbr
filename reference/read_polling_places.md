# Read polling places

Downloads the TSE polling-place file (`eleitorado_local_votacao`) on
first use, caches it as Parquet, and returns one row per electoral
section with the coordinates of its polling place.

## Usage

``` r
read_polling_places(year, round = NULL, code_muni_tse = NULL, lazy = FALSE)
```

## Arguments

- year:

  Election year, from 2010 on.

- round:

  Election round, `1` or `2`. `NULL` keeps both.

- code_muni_tse:

  TSE municipality codes to keep. `NULL` keeps all. TSE codes differ
  from IBGE codes; São Paulo is `71072`.

- lazy:

  If `TRUE`, return a lazy DuckDB table to filter further and
  [`dplyr::collect()`](https://dplyr.tidyverse.org/reference/compute.html)
  yourself. Useful for whole-state files, which can hold tens of
  millions of rows.

## Value

A tibble, or a lazy table when `lazy = TRUE`, with the TSE columns in
lowercase plus numeric `lat` and `lon`.

## Details

TSE codes missing coordinates as `-1`; these come back as `NA` in `lat`
and `lon`.

## Examples

``` r
if (FALSE) { # \dontrun{
read_polling_places(2022, round = 2, code_muni_tse = 71072)
} # }
```
