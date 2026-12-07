# Argument checks ------------------------------------------------------------

ufs <- c(
  "AC",
  "AL",
  "AM",
  "AP",
  "BA",
  "CE",
  "DF",
  "ES",
  "GO",
  "MA",
  "MG",
  "MS",
  "MT",
  "PA",
  "PB",
  "PE",
  "PI",
  "PR",
  "RJ",
  "RN",
  "RO",
  "RR",
  "RS",
  "SC",
  "SE",
  "SP",
  "TO"
)

#' Elections happen every even year; general (federal and state) elections
#' in years divisible by four plus two, municipal ones in the others. Each
#' dataset starts in its own first published year.
#' @noRd
check_year <- function(year, dataset, call = rlang::caller_env()) {
  first_year <- tse_datasets[[dataset]]$first_year
  ok <- is.numeric(year) &&
    length(year) == 1 &&
    !is.na(year) &&
    year %% 2 == 0 &&
    year >= first_year
  if (!ok) {
    cli::cli_abort(
      "{.arg year} must be a single election year from {first_year} on, not {.val {year}}.",
      call = call
    )
  }
  return(invisible(year))
}

check_uf <- function(uf, year, call = rlang::caller_env()) {
  if (!is.character(uf) || length(uf) != 1 || !uf %in% c(ufs, "BR")) {
    cli::cli_abort(
      "{.arg uf} must be a state abbreviation such as {.val SP}, or {.val BR} for president.",
      call = call
    )
  }
  if (uf == "BR" && year %% 4 != 2) {
    cli::cli_abort(
      c(
        "{.arg uf} = {.val BR} only exists in general elections.",
        "i" = "{year} was a municipal election; pick a state instead."
      ),
      call = call
    )
  }
  return(invisible(uf))
}

check_round <- function(round, call = rlang::caller_env()) {
  if (!is.null(round) && !(length(round) == 1 && round %in% c(1, 2))) {
    cli::cli_abort(
      "{.arg round} must be {.val {1}}, {.val {2}} or {.code NULL}.",
      call = call
    )
  }
  return(invisible(round))
}

check_code_muni <- function(code_muni_tse, call = rlang::caller_env()) {
  if (!is.null(code_muni_tse) && !is.numeric(code_muni_tse)) {
    cli::cli_abort(
      "{.arg code_muni_tse} must be numeric TSE municipality codes or {.code NULL}.",
      call = call
    )
  }
  return(invisible(code_muni_tse))
}
