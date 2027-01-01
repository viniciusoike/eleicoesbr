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
as `NA`. `nr_latitude` and `nr_longitude` keep the `-1`.

## Examples

``` r
# Real TSE files, cut to two small municipalities, so this runs offline
cache <- file.path(tempdir(), "extdata")
file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#> [1] TRUE
old <- options(eleicoesbr.cache_dir = cache)

# Polling places in Borá (SP) in the 2022 runoff
read_polling_places(2022, round = 2, code_muni = 3507209)
#> ℹ Converting eleitorado_local_votacao_2022.csv to Parquet.
#> # A tibble: 4 × 44
#>   dt_geracao hh_geracao aa_eleicao dt_eleicao ds_eleicao nr_turno sg_uf
#>   <date>     <drtn>          <dbl> <date>     <chr>         <dbl> <chr>
#> 1 2024-09-30 7232 secs        2022 2022-10-30 2º Turno          2 SP   
#> 2 2024-09-30 7232 secs        2022 2022-10-30 2º Turno          2 SP   
#> 3 2024-09-30 7232 secs        2022 2022-10-30 2º Turno          2 SP   
#> 4 2024-09-30 7232 secs        2022 2022-10-30 2º Turno          2 SP   
#> # ℹ 37 more variables: cd_municipio <int>, code_muni <int>, nm_municipio <chr>,
#> #   nr_zona <dbl>, nr_secao <dbl>, cd_tipo_secao_agregada <dbl>,
#> #   ds_tipo_secao_agregada <chr>, nr_secao_principal <dbl>,
#> #   nr_local_votacao <dbl>, nm_local_votacao <chr>, cd_tipo_local <dbl>,
#> #   ds_tipo_local <chr>, ds_endereco <chr>, nm_bairro <chr>, nr_cep <chr>,
#> #   nr_telefone_local <chr>, nr_latitude <dbl>, nr_longitude <dbl>,
#> #   cd_situ_local_votacao <dbl>, ds_situ_local_votacao <chr>, …

options(old)
unlink(cache, recursive = TRUE)

if (FALSE) { # \dontrun{
# São Paulo city, from the full file (a 24 MB download)
read_polling_places(2022, round = 2, code_muni = 3550308)
} # }
```
