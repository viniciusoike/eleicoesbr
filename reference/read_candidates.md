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

`sq_candidato` identifies a candidate within an election. Join to
[`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md)
on `sq_candidato` and `nr_turno`, so runoff votes meet the runoff
outcome. The case of `ds_cargo` differs between the two, as in
`"GOVERNADOR"` here and `"Governador"` there, so do not join on it.

## Examples

``` r
if (FALSE) { # \dontrun{
# Candidates for governor of São Paulo in 2022
read_candidates(2022, uf = "SP") |>
  dplyr::filter(ds_cargo == "GOVERNADOR")
} # }
```
