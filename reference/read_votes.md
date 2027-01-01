# Read votes by electoral section

Downloads TSE results by electoral section (`votacao_secao`) on first
use, caches them as Parquet, and returns the requested rows.

## Usage

``` r
read_votes(
  year,
  uf,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
)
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
names in lowercase, so `cd_municipio` holds the TSE municipality code.
`code_muni`, right after it, holds the IBGE code from
[municipios](https://viniciusoike.github.io/eleicoesbr/reference/municipios.md).
It is `NA` for sections abroad.

## Details

TSE publishes presidential votes in a separate national file, read with
`uf = "BR"`. State files hold every other office.

## Examples

``` r
# Real TSE files, cut to two small municipalities, so this runs offline
cache <- file.path(tempdir(), "extdata")
file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#> [1] TRUE
old <- options(eleicoesbr.cache_dir = cache)

# 2022 presidential runoff in Borá (SP)
read_votes(2022, uf = "BR", round = 2, code_muni = 3507209)
#> ℹ Converting votacao_secao_2022_BR.csv to Parquet.
#> # A tibble: 16 × 27
#>    dt_geracao hh_geracao ano_eleicao cd_tipo_eleicao nm_tipo_eleicao   nr_turno
#>    <date>     <drtn>           <dbl>           <dbl> <chr>                <dbl>
#>  1 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  2 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  3 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  4 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  5 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  6 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  7 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  8 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  9 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 10 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 11 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 12 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 13 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 14 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 15 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 16 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> # ℹ 21 more variables: cd_eleicao <dbl>, ds_eleicao <chr>, dt_eleicao <date>,
#> #   tp_abrangencia <lgl>, sg_uf <chr>, sg_ue <chr>, nm_ue <chr>,
#> #   cd_municipio <int>, code_muni <int>, nm_municipio <chr>, nr_zona <dbl>,
#> #   nr_secao <dbl>, cd_cargo <dbl>, ds_cargo <chr>, nr_votavel <dbl>,
#> #   nm_votavel <chr>, qt_votos <dbl>, nr_local_votacao <dbl>,
#> #   sq_candidato <dbl>, nm_local_votacao <chr>, ds_local_votacao_endereco <chr>

# The same, with the TSE code
read_votes(2022, uf = "BR", round = 2, code_muni_tse = 62430)
#> # A tibble: 16 × 27
#>    dt_geracao hh_geracao ano_eleicao cd_tipo_eleicao nm_tipo_eleicao   nr_turno
#>    <date>     <drtn>           <dbl>           <dbl> <chr>                <dbl>
#>  1 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  2 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  3 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  4 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  5 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  6 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  7 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  8 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  9 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 10 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 11 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 12 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 13 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 14 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 15 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> 16 2022-11-01 57925 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#> # ℹ 21 more variables: cd_eleicao <dbl>, ds_eleicao <chr>, dt_eleicao <date>,
#> #   tp_abrangencia <lgl>, sg_uf <chr>, sg_ue <chr>, nm_ue <chr>,
#> #   cd_municipio <int>, code_muni <int>, nm_municipio <chr>, nr_zona <dbl>,
#> #   nr_secao <dbl>, cd_cargo <dbl>, ds_cargo <chr>, nr_votavel <dbl>,
#> #   nm_votavel <chr>, qt_votos <dbl>, nr_local_votacao <dbl>,
#> #   sq_candidato <dbl>, nm_local_votacao <chr>, ds_local_votacao_endereco <chr>

options(old)
unlink(cache, recursive = TRUE)

if (FALSE) { # \dontrun{
# São Paulo city, from the full file (a 270 MB download)
read_votes(2022, uf = "BR", round = 2, code_muni = 3550308)
} # }
```
