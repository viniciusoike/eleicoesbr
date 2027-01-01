#' Read polling places
#'
#' Downloads the TSE polling-place file (`eleitorado_local_votacao`) on first
#' use, caches it as Parquet, and returns one row per round and electoral
#' section, with the address and coordinates of its polling place.
#'
#' TSE records missing coordinates as `-1`, and `lat` and `lon` return them
#' as `NA`. `nr_latitude` and `nr_longitude` keep the `-1`.
#'
#' @param year Election year, from 2010 on.
#' @inheritParams read_votes
#'
#' @return A tibble, or a lazy table when `lazy = TRUE`. Column names are the
#'   TSE names in lowercase, plus `code_muni`, the IBGE code from
#'   [municipios], and numeric `lat` and `lon`. `cd_municipio` holds the TSE
#'   municipality code.
#' @export
#' @examples
#' # Real TSE files, cut to two small municipalities, so this runs offline
#' cache <- file.path(tempdir(), "extdata")
#' file.copy(system.file("extdata", package = "eleicoesbr"), tempdir(), recursive = TRUE)
#' old <- options(eleicoesbr.cache_dir = cache)
#'
#' # Polling places in Borá (SP) in the 2022 runoff
#' read_polling_places(2022, round = 2, code_muni = 3507209)
#'
#' options(old)
#' unlink(cache, recursive = TRUE)
#'
#' \dontrun{
#' # São Paulo city, from the full file (a 24 MB download)
#' read_polling_places(2022, round = 2, code_muni = 3550308)
#' }
read_polling_places <- function(
  year,
  round = NULL,
  code_muni_tse = NULL,
  code_muni = NULL,
  lazy = FALSE
) {
  check_year(year, "polling_places")
  check_round(round)
  check_code_muni_tse(code_muni_tse)
  check_code_muni(code_muni, code_muni_tse)
  check_lazy(lazy)

  path <- tse_parquet("polling_places", year)
  places <- add_code_muni(parquet_tbl(path))

  if (!is.null(round)) {
    places <- dplyr::filter(places, .data$nr_turno == !!round)
  }
  places <- filter_muni(places, code_muni, code_muni_tse)

  # TSE writes a decimal comma in 2026 and a point in earlier years. DuckDB
  # runs replace(), not base R.
  places <- dplyr::mutate(
    places,
    nr_latitude = replace(as.character(.data$nr_latitude), ",", "."),
    nr_longitude = replace(as.character(.data$nr_longitude), ",", "."),
    nr_latitude = as.numeric(.data$nr_latitude),
    nr_longitude = as.numeric(.data$nr_longitude),
    lat = dplyr::na_if(.data$nr_latitude, -1),
    lon = dplyr::na_if(.data$nr_longitude, -1)
  )

  return(maybe_collect(places, lazy))
}
