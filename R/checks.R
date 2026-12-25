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
    is.finite(year) &&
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

check_uf <- function(
  uf,
  year,
  allow_br = TRUE,
  call = rlang::caller_env()
) {
  if (!allow_br && identical(uf, "BR")) {
    cli::cli_abort(
      c(
        "{.arg uf} must be a state abbreviation, not {.val BR}.",
        "i" = "Presidential votes are in the rows of each state.",
        "i" = "Use {.code uf = NULL} for the whole country."
      ),
      call = call
    )
  }
  valid <- if (allow_br) c(ufs, "BR") else ufs
  if (!is.character(uf) || length(uf) != 1 || !uf %in% valid) {
    hint <- if (allow_br) ", or {.val BR} for president"
    cli::cli_abort(
      paste0(
        "{.arg uf} must be a state abbreviation such as {.val SP}",
        hint,
        "."
      ),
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
  ok <- is.numeric(round) && length(round) == 1 && round %in% c(1, 2)
  if (!is.null(round) && !ok) {
    cli::cli_abort(
      "{.arg round} must be {.val {1}}, {.val {2}} or {.code NULL}.",
      call = call
    )
  }
  return(invisible(round))
}

check_code_muni_tse <- function(code_muni_tse, call = rlang::caller_env()) {
  if (!is.null(code_muni_tse)) {
    check_codes(code_muni_tse, "code_muni_tse", "TSE", call)
  }
  return(invisible(code_muni_tse))
}

#' Municipality codes must be whole numbers that fit in an R integer, since
#' readers compare them with integer columns. An empty vector is an error
#' because it would silently match no rows.
#' @param arg Name of the argument, for the message.
#' @param source `"TSE"` or `"IBGE"`, for the message.
#' @noRd
check_codes <- function(codes, arg, source, call) {
  if (!is_whole(codes)) {
    cli::cli_abort(
      "{.arg {arg}} must be {source} municipality codes, as whole numbers, or {.code NULL}.",
      call = call
    )
  }
  if (length(codes) == 0) {
    cli::cli_abort(
      c(
        "{.arg {arg}} is empty.",
        "i" = "Use {.code NULL} to keep every municipality."
      ),
      call = call
    )
  }
  large <- codes[abs(codes) > .Machine$integer.max]
  if (length(large) > 0) {
    large <- format(large, scientific = FALSE, trim = TRUE)
    cli::cli_abort(
      c(
        "{.arg {arg}} must be {source} municipality codes.",
        "x" = "{large} {?is/are} too large to be {?a code/codes}."
      ),
      call = call
    )
  }
  return(invisible(codes))
}

#' Are all values finite whole numbers?
#' @noRd
is_whole <- function(x) {
  ok <- is.numeric(x) && all(is.finite(x)) && all(x == trunc(x))
  return(ok)
}

#' IBGE codes have 7 digits and TSE codes at most 5, so a short code passed
#' as `code_muni` is almost surely a TSE code.
#' @noRd
check_code_muni <- function(
  code_muni,
  code_muni_tse,
  call = rlang::caller_env()
) {
  if (is.null(code_muni)) {
    return(invisible(code_muni))
  }
  if (!is.null(code_muni_tse)) {
    cli::cli_abort(
      "Use {.arg code_muni} or {.arg code_muni_tse}, not both.",
      call = call
    )
  }
  check_codes(code_muni, "code_muni", "IBGE", call)
  # As text, so cli counts the codes instead of reading them as a quantity
  short <- as.character(code_muni[code_muni < 1e6])
  if (length(short) > 0) {
    cli::cli_abort(
      c(
        "{.arg code_muni} takes 7-digit IBGE codes.",
        "x" = "{short} look{?s/} like {?a TSE code/TSE codes}.",
        "i" = "Pass TSE codes to {.arg code_muni_tse} instead."
      ),
      call = call
    )
  }
  return(invisible(code_muni))
}

check_lazy <- function(lazy, call = rlang::caller_env()) {
  if (!rlang::is_bool(lazy)) {
    cli::cli_abort(
      "{.arg lazy} must be {.code TRUE} or {.code FALSE}.",
      call = call
    )
  }
  return(invisible(lazy))
}
