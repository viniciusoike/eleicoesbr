#' Read polling places
#'
#' Downloads the TSE polling-place file (`eleitorado_local_votacao`) on first
#' use, caches it as Parquet, and returns one row per round and electoral
#' section, with the address and coordinates of its polling place.
#'
#' TSE records missing coordinates as `-1`, and `lat` and `lon` return them
#' as `NA`.
#'
#' @param year Election year, from 2010 on.
#' @inheritParams read_votes
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase, plus numeric `lat` and `lon`.
#' @export
#' @examples
#' \dontrun{
#' read_polling_places(2022, round = 2, code_muni_tse = 71072)
#' }
read_polling_places <- function(
  year,
  round = NULL,
  code_muni_tse = NULL,
  lazy = FALSE
) {
  check_year(year, "polling_places")
  check_round(round)
  check_code_muni(code_muni_tse)

  path <- tse_parquet("polling_places", year)
  places <- parquet_tbl(path)

  if (!is.null(round)) {
    places <- dplyr::filter(places, .data$nr_turno == !!round)
  }
  if (!is.null(code_muni_tse)) {
    codes <- as.integer(code_muni_tse)
    places <- dplyr::filter(
      places,
      as.integer(.data$cd_municipio) %in% !!codes
    )
  }

  places <- dplyr::mutate(
    places,
    lat = dplyr::na_if(as.numeric(.data$nr_latitude), -1),
    lon = dplyr::na_if(as.numeric(.data$nr_longitude), -1)
  )

  return(maybe_collect(places, lazy))
}
