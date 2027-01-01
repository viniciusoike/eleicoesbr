#' Read votes by electoral section
#'
#' Downloads TSE results by electoral section (`votacao_secao`) on first use,
#' caches them as Parquet, and returns the requested rows.
#'
#' TSE publishes presidential votes in a separate national file, read with
#' `uf = "BR"`. State files hold every other office.
#'
#' @param year Election year, from 2008 on.
#' @param uf State abbreviation, or `"BR"` for president. The national file
#'   exists only in general-election years (2010, 2014, ...).
#' @param round Election round, `1` or `2`. `NULL`, the default, keeps both.
#' @param code_muni_tse TSE municipality codes to keep. `NULL`, the default,
#'   keeps all. TSE codes differ from IBGE codes. São Paulo, for example, is
#'   `71072`.
#' @param code_muni IBGE municipality codes to keep, with 7 digits, as in
#'   geobr. São Paulo is `3550308`. Use either `code_muni` or
#'   `code_muni_tse`.
#' @param lazy If `TRUE`, return a lazy DuckDB table to filter further and
#'   [dplyr::collect()] yourself. Useful for large files, which can hold tens
#'   of millions of rows.
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase, so `cd_municipio` holds the TSE municipality
#'   code. `code_muni`, right after it, holds the IBGE code from
#'   [municipios]. It is `NA` for sections abroad.
#' @export
#' @examples
#' # Real TSE files, cut to two small municipalities, so this runs offline
#' cache <- file.path(tempdir(), "extdata")
#' file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#' old <- options(eleicoesbr.cache_dir = cache)
#'
#' # 2022 presidential runoff in Borá (SP)
#' read_votes(2022, uf = "BR", round = 2, code_muni = 3507209)
#'
#' # The same, with the TSE code
#' read_votes(2022, uf = "BR", round = 2, code_muni_tse = 62430)
#'
#' options(old)
#' unlink(cache, recursive = TRUE)
#'
#' \dontrun{
#' # São Paulo city, from the full file (a 270 MB download)
#' read_votes(2022, uf = "BR", round = 2, code_muni = 3550308)
#' }
read_votes <- function(
  year,
  uf,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
) {
  check_year(year, "votes")
  check_uf(uf, year)
  check_round(round)
  check_code_muni_tse(code_muni_tse)
  check_code_muni(code_muni, code_muni_tse)
  check_lazy(lazy)

  path <- tse_parquet("votes", year, uf)
  votes <- add_code_muni(parquet_tbl(path))

  if (!is.null(round)) {
    votes <- dplyr::filter(votes, .data$nr_turno == !!round)
  }
  votes <- filter_muni(votes, code_muni, code_muni_tse)

  return(maybe_collect(votes, lazy))
}
