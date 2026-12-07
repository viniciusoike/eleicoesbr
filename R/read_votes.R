#' Read votes by electoral section
#'
#' Downloads TSE results by electoral section (`votacao_secao`) on first use,
#' caches them as Parquet, and returns the requested rows.
#'
#' Presidential votes ship in a separate national archive: use `uf = "BR"`
#' for them. State archives hold every other office.
#'
#' @param year Election year, from 2008 on.
#' @param uf State abbreviation, or `"BR"` for president (general elections
#'   only).
#' @param round Election round, `1` or `2`. `NULL` keeps both.
#' @param code_muni_tse TSE municipality codes to keep. `NULL` keeps all.
#'   TSE codes differ from IBGE codes; São Paulo is `71072`.
#' @param lazy If `TRUE`, return a lazy DuckDB table to filter further and
#'   [dplyr::collect()] yourself. Useful for whole-state files, which can
#'   hold tens of millions of rows.
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase.
#' @export
#' @examples
#' \dontrun{
#' # 2022 presidential runoff in São Paulo city
#' read_votes(2022, uf = "BR", round = 2, code_muni_tse = 71072)
#' }
read_votes <- function(
  year,
  uf,
  round = NULL,
  code_muni_tse = NULL,
  lazy = FALSE
) {
  check_year(year, "votes")
  check_uf(uf, year)
  check_round(round)
  check_code_muni(code_muni_tse)

  path <- tse_parquet("votes", year, uf)
  votes <- parquet_tbl(path)

  if (!is.null(round)) {
    votes <- dplyr::filter(votes, .data$nr_turno == !!round)
  }
  if (!is.null(code_muni_tse)) {
    codes <- as.integer(code_muni_tse)
    votes <- dplyr::filter(
      votes,
      as.integer(.data$cd_municipio) %in% !!codes
    )
  }

  return(maybe_collect(votes, lazy))
}
