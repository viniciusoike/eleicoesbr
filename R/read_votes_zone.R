#' Read votes by municipality and electoral zone
#'
#' Downloads the TSE results by municipality and zone
#' (`votacao_candidato_munzona`) on first use, caches them as Parquet, and
#' returns one row per round, zone, office and candidate. The file covers
#' every office, president included, and is much smaller than the results
#' by section in [read_votes()].
#'
#' @param year Election year, from 1994 on.
#' @param uf State abbreviation. `NULL`, the default, keeps all states, and
#'   also votes cast abroad (`sg_uf` = `"ZZ"`).
#' @inheritParams read_votes
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase, so `cd_municipio` holds the TSE municipality
#'   code. `code_muni`, right after it, holds the IBGE code from
#'   [municipios]. It is `NA` for votes cast abroad.
#' @export
#' @examples
#' \dontrun{
#' # 2022 presidential runoff by zone in São Paulo city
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
