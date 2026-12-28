
<!-- README.md is generated from README.Rmd. Please edit that file -->

# eleicoesbr <img src="man/figures/logo.png" align="right" height="139" alt="eleicoesbr hex logo" />

<!-- badges: start -->

[![R-CMD-check](https://github.com/viniciusoike/eleicoesbr/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/viniciusoike/eleicoesbr/actions/workflows/R-CMD-check.yaml)
[![R-universe](https://viniciusoike.r-universe.dev/badges/eleicoesbr)](https://viniciusoike.r-universe.dev/eleicoesbr)
[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
<!-- badges: end -->

eleicoesbr downloads two datasets from the Brazilian Superior Electoral
Court (Tribunal Superior Eleitoral,
[TSE](https://dadosabertos.tse.jus.br/)): election results by electoral
section, and the polling place of each section. The package caches the
files locally as Parquet and queries them with DuckDB. Votes by section
are available from 2008 on, and polling places from 2010 on.

## Installation

``` r
# From R-universe
install.packages(
  "eleicoesbr",
  repos = c("https://viniciusoike.r-universe.dev", "https://cloud.r-project.org")
)

# Or from GitHub
# install.packages("remotes")
remotes::install_github("viniciusoike/eleicoesbr")
```

## Votes by section

`read_votes()` returns one row per round, section, office and candidate.
TSE publishes presidential votes in a national file, read with
`uf = "BR"`, and every other office in state files. The national file
exists only in general-election years (2010, 2014, …).

``` r
library(eleicoesbr)
library(dplyr)

# 2022 presidential runoff in São Paulo city (TSE code 71072)
votes <- read_votes(2022, uf = "BR", round = 2, code_muni_tse = 71072)

votes |>
  count(nm_votavel, wt = qt_votos, sort = TRUE)
#> # A tibble: 4 × 2
#>   nm_votavel                      n
#>   <chr>                       <dbl>
#> 1 LUIZ INÁCIO LULA DA SILVA 3677921
#> 2 JAIR MESSIAS BOLSONARO    3191484
#> 3 VOTO NULO                  348860
#> 4 VOTO BRANCO                153859
```

## Polling places

`read_polling_places()` returns one row per round and section, with the
polling place’s address, neighborhood and coordinates. Zone numbers
repeat across states, and section numbers repeat across zones and
rounds, so join on `nr_turno`, `sg_uf`, `nr_zona` and `nr_secao`.

``` r
places <- read_polling_places(2022, round = 2, code_muni_tse = 71072)

votes |>
  filter(nm_votavel == "LUIZ INÁCIO LULA DA SILVA") |>
  left_join(
    select(places, nr_turno, sg_uf, nr_zona, nr_secao, lat, lon),
    by = c("nr_turno", "sg_uf", "nr_zona", "nr_secao"),
    relationship = "many-to-one"
  ) |>
  summarise(
    lula = sum(qt_votos),
    .by = c(nm_local_votacao, lat, lon)
  ) |>
  arrange(desc(lula)) |>
  head(5)
#> # A tibble: 5 × 4
#>   nm_local_votacao                              lat   lon  lula
#>   <chr>                                       <dbl> <dbl> <dbl>
#> 1 FACULDADES OSWALDO CRUZ                     -23.5 -46.7  7716
#> 2 PUC - PONTIFÍCIA UNIVERSIDADE CATÓLICA      -23.5 -46.7  7702
#> 3 CEU BUTANTÃ - PROFª ELIZABETH GASPAR TUNALA -23.6 -46.7  6161
#> 4 UNIVERSIDADE SÃO JUDAS TADEU                -23.6 -46.7  5909
#> 5 AMELIA KERR NOGUEIRA PROFA - EE             -23.7 -46.8  5680
```

## IBGE codes

TSE numbers municipalities with its own codes, while census data and
maps use IBGE codes. Both read functions add `code_muni`, the IBGE code,
right after `cd_municipio`, the TSE code, and filter by either one. The
`municipios` table matches the two. Its column names follow geobr, so
results join directly to `geobr::read_municipality()`.

``` r
read_votes(2022, uf = "BR", round = 2, code_muni = 3550308) |>
  distinct(cd_municipio, code_muni, nm_municipio)
#> # A tibble: 1 × 3
#>   cd_municipio code_muni nm_municipio
#>          <int>     <int> <chr>       
#> 1        71072   3550308 SÃO PAULO
```

Sections abroad have no IBGE code, so `code_muni` is `NA` for them.

## Large files

The larger files hold tens of millions of rows. With `lazy = TRUE`, the
read functions return a lazy DuckDB table. Filter and aggregate it, then
`collect()` the result.

``` r
read_votes(2022, uf = "BR", round = 2, lazy = TRUE) |>
  filter(nm_votavel == "LUIZ INÁCIO LULA DA SILVA") |>
  summarise(lula = sum(qt_votos, na.rm = TRUE), .by = sg_uf) |>
  arrange(desc(lula)) |>
  collect() |>
  head(5)
#> # A tibble: 5 × 2
#>   sg_uf     lula
#>   <chr>    <dbl>
#> 1 SP    11519882
#> 2 MG     6190960
#> 3 BA     6097815
#> 4 RJ     4156217
#> 5 CE     3807891
```

## Cache

The first read of a file downloads the archive from TSE, converts it to
Parquet and deletes the archive. Later reads use the Parquet copy. An
archive you put in the cache folder yourself is also deleted once
converted, so keep your own copy elsewhere. Files live in
`tools::R_user_dir("eleicoesbr", "cache")`. To keep them elsewhere, such
as an external drive, set `options(eleicoesbr.cache_dir = "<folder>")`.
`eleicoesbr_cache_clear()` deletes the files eleicoesbr saved there and
keeps everything else.
