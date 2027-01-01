#' Read candidates
#'
#' Downloads the TSE candidate file (`consulta_cand`) on first use, caches it
#' as Parquet, and returns one row per candidate and round, with office,
#' party, coalition, candidacy status and outcome. Candidates in a runoff
#' appear once per round.
#'
#' Join to [read_votes_zone()] on `cd_eleicao`, `sg_ue`, `sq_candidato` and
#' `nr_turno`. `sq_candidato` alone is not enough, since TSE gave the same
#' number to several candidates in some years, such as 2008. `nr_turno` makes
#' runoff votes meet the runoff outcome. The case of `ds_cargo` differs between
#' the two, as in `"GOVERNADOR"` here and `"Governador"` there, so do not join
#' on it.
#'
#' `sg_ue` is where the candidate runs: a TSE municipality code in municipal
#' elections, and in general ones a state, or `"BR"` for president. The votes
#' of 2002 and 2010 hold the municipality instead. In those years, first set
#' `sg_ue` in the votes to `"BR"` for president and to `sg_uf` for the other
#' offices. A few votes match no candidate, because the candidate file lacks
#' them. The 2006 file, for example, has no presidential runoff.
#'
#' `dt_nascimento` is a date, and is `NA` where TSE has no birth date or one
#' that does not exist, such as 29/02/1961. Document numbers and codes padded
#' with zeros, such as `nr_cpf_candidato` and `cd_cor_raca`, are text.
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
#' # Real TSE files, cut to two small municipalities, so this runs offline
#' cache <- file.path(tempdir(), "extdata")
#' file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#' old <- options(eleicoesbr.cache_dir = cache)
#'
#' # Candidates for governor of São Paulo in 2022. The sample hides their CPF
#' # and voter ID numbers.
#' read_candidates(2022, uf = "SP") |>
#'   dplyr::filter(ds_cargo == "GOVERNADOR")
#'
#' options(old)
#' unlink(cache, recursive = TRUE)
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
