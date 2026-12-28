# Read polling places

Downloads the TSE polling-place file (`eleitorado_local_votacao`) on
first use, caches it as Parquet, and returns one row per round and
electoral section, with the address and coordinates of its polling
place.

## Usage

``` r
read_polling_places(
  year,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
)
```

## Arguments

- year:

  Election year, from 2010 on.

- round:

  Election round, `1` or `2`. `NULL`, the default, keeps both.

- code_muni_tse:

  TSE municipality codes to keep. `NULL`, the default, keeps all. TSE
  codes differ from IBGE codes. São Paulo, for example, is `71072`.

- code_muni:

  IBGE municipality codes to keep, with 7 digits, as in geobr. São Paulo
  is `3550308`. Use either `code_muni` or `code_muni_tse`.

- lazy:

  If `TRUE`, return a lazy DuckDB table to filter further and
  [`dplyr::collect()`](https://dplyr.tidyverse.org/reference/compute.html)
  yourself. Useful for large files, which can hold tens of millions of
  rows.

## Value

A tibble, or a lazy table when `lazy = TRUE`. Column names are the TSE
names in lowercase, plus `code_muni`, the IBGE code from
[municipios](https://viniciusoike.github.io/eleicoesbr/reference/municipios.md),
and numeric `lat` and `lon`. `cd_municipio` holds the TSE municipality
code.

## Details

TSE records missing coordinates as `-1`, and `lat` and `lon` return them
as `NA`.

## Examples

``` r
if (FALSE) { # \dontrun{
read_polling_places(2022, round = 2, code_muni_tse = 71072)
} # }
```
