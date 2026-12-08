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

  State abbreviation, or `"BR"` for president. The national file exists
  only in general-election years (2010, 2014, ...).

- round:

  Election round, `1` or `2`. `NULL`, the default, keeps both.

- code_muni_tse:

  TSE municipality codes to keep. `NULL`, the default, keeps all. TSE
  codes differ from IBGE codes. São Paulo, for example, is `71072`.

- lazy:

  If `TRUE`, return a lazy DuckDB table to filter further and
  [`dplyr::collect()`](https://dplyr.tidyverse.org/reference/compute.html)
  yourself. Useful for large files, which can hold tens of millions of
  rows.

## Value

A tibble, or a lazy table when `lazy = TRUE`. Column names are the TSE
names in lowercase.

## Details

TSE publishes presidential votes in a separate national file, read with
`uf = "BR"`. State files hold every other office.

## Examples

``` r
if (FALSE) { # \dontrun{
# 2022 presidential runoff in São Paulo city
read_votes(2022, uf = "BR", round = 2, code_muni_tse = 71072)
} # }
```
