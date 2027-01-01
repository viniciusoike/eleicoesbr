# eleicoesbr

eleicoesbr downloads election data from the Brazilian Superior Electoral
Court (Tribunal Superior Eleitoral,
[TSE](https://dadosabertos.tse.jus.br/)) and caches it locally as
Parquet, queried with DuckDB. The package reads four datasets.

| Function | Data | Since |
|----|----|----|
| [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md) | Votes by electoral section | 2008 |
| [`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md) | Votes by municipality and zone | 1994 |
| [`read_candidates()`](https://viniciusoike.github.io/eleicoesbr/reference/read_candidates.md) | Candidates, parties and outcomes | 1994 |
| [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md) | Polling place of each section, with coordinates | 2010 |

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

[`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
returns one row per round, section, office and candidate. TSE publishes
presidential votes in a national file, read with `uf = "BR"`, and every
other office in state files. The national file exists only in
general-election years (2010, 2014, …).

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

[`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md)
returns one row per round and section, with the polling place’s address,
neighborhood and coordinates. Zone numbers repeat across states, and
section numbers repeat across zones, rounds and, in some years,
municipalities, so join on `nr_turno`, `sg_uf`, `cd_municipio`,
`nr_zona` and `nr_secao`. In 2010, TSE lists section 227 of zone 2 in
Aracaju at two polling places. Drop the one it marks as blocked,
`nr_local_votacao` 1074, before this join.

``` r

places <- read_polling_places(2022, round = 2, code_muni_tse = 71072)

votes |>
  filter(nm_votavel == "LUIZ INÁCIO LULA DA SILVA") |>
  left_join(
    select(places, nr_turno, sg_uf, cd_municipio, nr_zona, nr_secao, lat, lon),
    by = c("nr_turno", "sg_uf", "cd_municipio", "nr_zona", "nr_secao"),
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

## Votes by zone and candidates

[`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md)
returns one row per round, municipality, zone, office and candidate for
every office, president included. It is much smaller than the results by
section, and enough for most analyses at the municipal level.

``` r

# 2024 mayoral race in São Paulo city, first round
read_votes_zone(2024, round = 1, code_muni = 3550308) |>
  filter(ds_cargo == "Prefeito") |>
  count(nm_urna_candidato, wt = qt_votos_nominais, sort = TRUE) |>
  head(3)
#> # A tibble: 3 × 2
#>   nm_urna_candidato       n
#>   <chr>               <dbl>
#> 1 RICARDO NUNES     1801139
#> 2 GUILHERME BOULOS  1776127
#> 3 PABLO MARÇAL      1719274
```

`qt_votos_nominais` includes votes that TSE annulled or that are still
under appeal (*sub judice*). For valid votes only, use
`qt_votos_nominais_validos`. `nm_tipo_destinacao_votos` says how TSE
counted the votes in each row. Some years, such as 2002 to 2014, lack
these two columns. In 1998 and 2000, `qt_votos_nominais` is zero, and
the votes are in `qt_votos_nominais_validos`. Totals by zone can differ
from totals by section.

[`read_candidates()`](https://viniciusoike.github.io/eleicoesbr/reference/read_candidates.md)
returns one row per candidate and round, with party, coalition and
outcome. Join candidates to
[`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md)
on `cd_eleicao`, `sg_ue`, `sq_candidato` and `nr_turno`. In 2002 and
2010, `sg_ue` needs a change first, described in
[`?read_candidates`](https://viniciusoike.github.io/eleicoesbr/reference/read_candidates.md).

``` r

read_candidates(2022, uf = "SP") |>
  filter(ds_cargo == "GOVERNADOR", nr_turno == 2) |>
  select(nm_urna_candidato, sg_partido, ds_sit_tot_turno)
#> # A tibble: 2 × 3
#>   nm_urna_candidato sg_partido   ds_sit_tot_turno
#>   <chr>             <chr>        <chr>           
#> 1 FERNANDO HADDAD   PT           NÃO ELEITO      
#> 2 TARCÍSIO          REPUBLICANOS ELEITO
```

## IBGE codes

TSE numbers municipalities with its own codes, while census data and
maps use IBGE codes. The vote and polling-place functions add
`code_muni`, the IBGE code, right after `cd_municipio`, the TSE code,
and filter by either one. The `municipios` table matches the two. Its
column names follow geobr, so results join directly to
`geobr::read_municipality()`.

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
[`collect()`](https://dplyr.tidyverse.org/reference/compute.html) the
result.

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
[`eleicoesbr_cache_clear()`](https://viniciusoike.github.io/eleicoesbr/reference/eleicoesbr_cache_clear.md)
deletes the files eleicoesbr saved there and keeps everything else.
