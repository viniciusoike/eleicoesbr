# Read votes by electoral section

Downloads TSE results by electoral section (`votacao_secao`) on first
use, caches them as Parquet, and returns the requested rows.

## Usage

``` r
read_votes(year, uf, round = NULL, code_muni_tse = NULL, lazy = FALSE)
```

## Arguments

- year:

  Election year, from 2008 on.

- uf:

  State abbreviation, or `"BR"` for president (general elections only).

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

A tibble, or a lazy table when `lazy = TRUE`. Column names are the TSE
names in lowercase.

## Details

Presidential votes ship in a separate national archive: use `uf = "BR"`
for them. State archives hold every other office.

## Examples

``` r
if (FALSE) { # \dontrun{
# 2022 presidential runoff in São Paulo city
read_votes(2022, uf = "BR", round = 2, code_muni_tse = 71072)
} # }
```
