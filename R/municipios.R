# Municipality codes ---------------------------------------------------------

#' Municipality codes from TSE and IBGE
#'
#' TSE identifies municipalities with its own codes, which differ from the
#' IBGE codes used by census data and maps. This table matches the two, one
#' row per municipality. Column names follow geobr, so `code_muni` joins
#' directly to the output of `geobr::read_municipality()`.
#'
#' Sections abroad have TSE codes but no IBGE code, so they are not in this
#' table.
#'
#' @format A tibble with one row per municipality:
#' \describe{
#'   \item{code_muni}{IBGE municipality code, 7 digits.}
#'   \item{name_muni}{Municipality name in IBGE records.}
#'   \item{code_state}{IBGE state code, 2 digits.}
#'   \item{abbrev_state}{State abbreviation.}
#'   \item{code_muni_tse}{TSE municipality code, as in `cd_municipio`.}
#'   \item{name_muni_tse}{Municipality name in TSE records. A few differ
#'     from IBGE spellings, so join on codes, not names.}
#' }
#' @source TSE, "Códigos oficiais de UF e municípios segundo o TSE e o IBGE",
#'   generated on 2026-12-06.
#'   <https://dadosabertos.tse.jus.br/dataset/codigos-oficiais-de-uf-e-municipios-segundo-o-tse-e-o-ibge>
#' @examples
#' municipios[municipios$code_muni_tse == 71072, ]
"municipios"

#' Add the IBGE code to a TSE table
#'
#' Casts `cd_municipio` to integer, since TSE stores it as a number in some
#' files and as zero-padded text in others, and adds `code_muni` right after
#' it. Rows without an IBGE code, such as sections abroad, get `NA`.
#'
#' @param tbl A lazy table on `duckdb_con()` with a `cd_municipio` column.
#' @noRd
add_code_muni <- function(tbl) {
  codes <- dplyr::tbl(duckdb_con(), "eleicoesbr_municipios")

  tbl <- dplyr::mutate(tbl, cd_municipio = as.integer(.data$cd_municipio))
  tbl <- dplyr::left_join(tbl, codes, by = c("cd_municipio" = "code_muni_tse"))
  tbl <- dplyr::relocate(tbl, "code_muni", .after = "cd_municipio")
  return(tbl)
}

#' Keep the rows of the requested municipalities
#'
#' Takes either IBGE or TSE codes, already validated, and filters on the TSE
#' code. Call after `add_code_muni()`, which makes `cd_municipio` an integer.
#' @noRd
filter_muni <- function(tbl, code_muni = NULL, code_muni_tse = NULL) {
  if (!is.null(code_muni)) {
    code_muni_tse <- tse_codes(code_muni)
  }
  if (is.null(code_muni_tse)) {
    return(tbl)
  }

  codes <- as.integer(code_muni_tse)
  tbl <- dplyr::filter(tbl, .data$cd_municipio %in% !!codes)
  return(tbl)
}

#' TSE codes of IBGE municipality codes
#'
#' Warns about IBGE codes that are not in `municipios` and drops them.
#' @noRd
tse_codes <- function(code_muni) {
  municipios <- eleicoesbr::municipios
  matched <- match(code_muni, municipios$code_muni)
  unknown <- as.character(code_muni[is.na(matched)])
  if (length(unknown) > 0) {
    cli::cli_warn(
      "No municipality has IBGE code{?s} {unknown}; skipping {?it/them}."
    )
  }
  return(municipios$code_muni_tse[matched[!is.na(matched)]])
}
