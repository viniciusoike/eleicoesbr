#' Read votes by municipality and electoral zone
#'
#' Downloads the TSE results by municipality and zone
#' (`votacao_candidato_munzona`) on first use, caches them as Parquet, and
#' returns one row per round, municipality, zone, office and candidate. Zones
#' can span several municipalities. The file covers every office, president
#' included, and is much smaller than the results by section in
#' [read_votes()].
#'
#' `qt_votos_nominais` counts every vote cast for a candidate, including votes
#' that TSE annulled or that are still under appeal (*sub judice*).
#' `qt_votos_nominais_validos` counts only the votes valid for the candidate.
#' `nm_tipo_destinacao_votos` says how TSE counted the votes in each row, such
#' as `"Válido"`, `"Anulado"`, `"Anulado sub judice"` or `"Válido (legenda)"`,
#' for votes that went to the party. TSE leaves the last two columns out of
#' some years, such as 2002 to 2014. In 1998 and 2000, `qt_votos_nominais` is
#' zero, and the votes are in `qt_votos_nominais_validos`.
#'
#' Totals by zone can differ from totals by section in [read_votes()]. The
#' section files also hold blank, null and party votes, and may report annulled
#' votes under number 97, "Voto anulado e apurado em separado", instead of
#' under the candidate.
#'
#' TSE marks missing values with `-1` (blank) or `-3` (not recorded that
#' year) in numeric columns, such as `nr_zona` in early years, and with
#' `#NULO` or `#NE` in text columns.
#'
#' @param year Election year, from 1994 on.
#' @param uf State abbreviation. `NULL`, the default, keeps all states and
#'   votes cast abroad. Presidential votes are in the rows of each state, so
#'   `"BR"` is not accepted. For votes cast abroad only, keep the default and
#'   filter `sg_uf == "ZZ"`.
#' @inheritParams read_votes
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase, so `cd_municipio` holds the TSE municipality
#'   code. `code_muni`, right after it, holds the IBGE code from
#'   [municipios]. It is `NA` for votes cast abroad.
#' @export
#' @examples
#' # Real TSE files, cut to two small municipalities, so this runs offline
#' cache <- file.path(tempdir(), "extdata")
#' file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#' old <- options(eleicoesbr.cache_dir = cache)
#'
#' # 2022 presidential runoff by zone in Borá (SP)
#' read_votes_zone(2022, round = 2, code_muni = 3507209) |>
#'   dplyr::filter(ds_cargo == "Presidente")
#'
#' options(old)
#' unlink(cache, recursive = TRUE)
#'
#' \dontrun{
#' # São Paulo city, from the full file (a 580 MB download)
#' read_votes_zone(2022, round = 2, code_muni = 3550308) |>
#'   dplyr::filter(ds_cargo == "Presidente")
#' }
read_votes_zone <- function(
  year,
  uf = NULL,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
) {
  check_year(year, "votes_zone")
  if (!is.null(uf)) {
    check_uf(uf, year, allow_br = FALSE)
  }
  check_round(round)
  check_code_muni_tse(code_muni_tse)
  check_code_muni(code_muni, code_muni_tse)
  check_lazy(lazy)

  path <- tse_parquet("votes_zone", year)
  votes <- add_code_muni(parquet_tbl(path))

  if (!is.null(uf)) {
    votes <- dplyr::filter(votes, .data$sg_uf == !!uf)
  }
  if (!is.null(round)) {
    votes <- dplyr::filter(votes, .data$nr_turno == !!round)
  }
  votes <- filter_muni(votes, code_muni, code_muni_tse)

  return(maybe_collect(votes, lazy))
}
