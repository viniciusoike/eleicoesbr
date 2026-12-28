#' Read candidates
#'
#' Downloads the TSE candidate file (`consulta_cand`) on first use, caches it
#' as Parquet, and returns one row per candidate and round, with office,
#' party, coalition, candidacy status and outcome. Candidates in a runoff
#' appear once per round.
#'
#' `sq_candidato` identifies a candidate within an election. Join to
#' [read_votes_zone()] on `sq_candidato` and `nr_turno`, so runoff votes meet
#' the runoff outcome. The case of `ds_cargo` differs between the two, as in
#' `"GOVERNADOR"` here and `"Governador"` there, so do not join on it.
#'
#' @param year Election year, from 1994 on.
#' @param uf State abbreviation, or `"BR"` for president and vice-president.
#'   `NULL`, the default, keeps all.
#' @inheritParams read_votes
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase.
#' @export
#' @examples
#' \dontrun{
#' # Candidates for governor of São Paulo in 2022
#' read_candidates(2022, uf = "SP") |>
#'   dplyr::filter(ds_cargo == "GOVERNADOR")
#' }
read_candidates <- function(year, uf = NULL, lazy = FALSE) {
  check_year(year, "candidates")
  if (!is.null(uf)) {
    check_uf(uf, year)
  }
  check_lazy(lazy)

  path <- tse_parquet("candidates", year)
  candidates <- parquet_tbl(path)

  if (!is.null(uf)) {
    candidates <- dplyr::filter(candidates, .data$sg_uf == !!uf)
  }

  return(maybe_collect(candidates, lazy))
}
