# Read votes by municipality and electoral zone

Downloads the TSE results by municipality and zone
(`votacao_candidato_munzona`) on first use, caches them as Parquet, and
returns one row per round, municipality, zone, office and candidate.
Zones can span several municipalities. The file covers every office,
president included, and is much smaller than the results by section in
[`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md).

## Usage

``` r
read_votes_zone(
  year,
  uf = NULL,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
)
```

## Arguments

- year:

  Election year, from 1994 on.

- uf:

  State abbreviation. `NULL`, the default, keeps all states and votes
  cast abroad. Presidential votes are in the rows of each state, so
  `"BR"` is not accepted. For votes cast abroad only, keep the default
  and filter `sg_uf == "ZZ"`.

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
It is `NA` for votes cast abroad.

## Details

`qt_votos_nominais` counts every vote cast for a candidate, including
votes that TSE annulled or that are still under appeal (*sub judice*).
`qt_votos_nominais_validos` counts only the votes valid for the
candidate. `nm_tipo_destinacao_votos` says how TSE counted the votes in
each row, such as `"Válido"`, `"Anulado"`, `"Anulado sub judice"` or
`"Válido (legenda)"`, for votes that went to the party. TSE leaves the
last two columns out of some years, such as 2002 to 2014.

Totals by zone can differ from totals by section in
[`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md).
The section files also hold blank, null and party votes, and may report
annulled votes under number 97, "Voto anulado e apurado em separado",
instead of under the candidate.

TSE marks missing values with `-1` (blank) or `-3` (not recorded that
year) in numeric columns, such as `nr_zona` in early years, and with
`#NULO` or `#NE` in text columns.

## Examples

``` r
if (FALSE) { # \dontrun{
# 2022 presidential runoff by zone in São Paulo city
read_votes_zone(2022, round = 2, code_muni = 3550308) |>
  dplyr::filter(ds_cargo == "Presidente")
} # }
```
