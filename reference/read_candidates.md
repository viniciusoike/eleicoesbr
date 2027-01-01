# Read candidates

Downloads the TSE candidate file (`consulta_cand`) on first use, caches
it as Parquet, and returns one row per candidate and round, with office,
party, coalition, candidacy status and outcome. Candidates in a runoff
appear once per round.

## Usage

``` r
read_candidates(year, uf = NULL, lazy = FALSE)
```

## Arguments

- year:

  Election year, from 1994 on.

- uf:

  State abbreviation, or `"BR"` for president and vice-president.
  `NULL`, the default, keeps all.

- lazy:

  If `TRUE`, return a lazy DuckDB table to filter further and
  [`dplyr::collect()`](https://dplyr.tidyverse.org/reference/compute.html)
  yourself. Useful for large files, which can hold tens of millions of
  rows.

## Value

A tibble, or a lazy table when `lazy = TRUE`. Column names are the TSE
names in lowercase.

## Details

Join to
[`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md)
on `cd_eleicao`, `sg_ue`, `sq_candidato` and `nr_turno`. `sq_candidato`
alone is not enough, since TSE gave the same number to several
candidates in some years, such as 2008. `nr_turno` makes runoff votes
meet the runoff outcome. The case of `ds_cargo` differs between the two,
as in `"GOVERNADOR"` here and `"Governador"` there, so do not join on
it.

`sg_ue` is where the candidate runs: a TSE municipality code in
municipal elections, and in general ones a state, or `"BR"` for
president. The votes of 2002 and 2010 hold the municipality instead. In
those years, first set `sg_ue` in the votes to `"BR"` for president and
to `sg_uf` for the other offices. A few votes match no candidate,
because the candidate file lacks them. The 2006 file, for example, has
no presidential runoff.

`dt_nascimento` is a date, and is `NA` where TSE has no birth date or
one that does not exist, such as 29/02/1961. Document numbers and codes
padded with zeros, such as `nr_cpf_candidato` and `cd_cor_raca`, are
text.

## Examples

``` r
# Real TSE files, cut to two small municipalities, so this runs offline
cache <- file.path(tempdir(), "extdata")
file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#> [1] TRUE
old <- options(eleicoesbr.cache_dir = cache)

# Candidates for governor of São Paulo in 2022. The sample hides their CPF
# and voter ID numbers.
read_candidates(2022, uf = "SP") |>
  dplyr::filter(ds_cargo == "GOVERNADOR")
#> ℹ Converting consulta_cand_2022_BRASIL.csv to Parquet.
#> # A tibble: 12 × 51
#>    dt_geracao hh_geracao ano_eleicao cd_tipo_eleicao nm_tipo_eleicao   nr_turno
#>    <date>     <drtn>           <dbl>           <dbl> <chr>                <dbl>
#>  1 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  2 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  3 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  4 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  5 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  6 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  7 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#>  8 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        2
#>  9 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#> 10 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#> 11 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#> 12 2026-12-31 11763 secs        2022               2 ELEIÇÃO ORDINÁRIA        1
#> # ℹ 45 more variables: cd_eleicao <dbl>, ds_eleicao <chr>, dt_eleicao <date>,
#> #   tp_abrangencia <chr>, sg_uf <chr>, sg_ue <chr>, nm_ue <chr>,
#> #   cd_cargo <dbl>, ds_cargo <chr>, sq_candidato <dbl>, nr_candidato <dbl>,
#> #   nm_candidato <chr>, nm_urna_candidato <chr>, nm_social_candidato <chr>,
#> #   nr_cpf_candidato <chr>, nr_cnpj_candidato <chr>, ds_email <chr>,
#> #   cd_situacao_candidatura <dbl>, ds_situacao_candidatura <chr>,
#> #   tp_agremiacao <chr>, nr_partido <dbl>, sg_partido <chr>, …

options(old)
unlink(cache, recursive = TRUE)
```
