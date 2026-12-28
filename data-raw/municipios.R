# TSE-IBGE municipality crosswalk -------------------------------------------
#
# Builds `municipios` (data/municipios.rda) from TSE's official table of UF
# and municipality codes in both systems. Columns follow geobr names. Rerun
# when TSE adds a municipality, and update the generation date in
# R/municipios.R.
#
# Run from the package root: source("data-raw/municipios.R")

url <- paste0(
  "https://cdn.tse.jus.br/estatistica/sead/odsele/",
  "municipio_tse_ibge/municipio_tse_ibge.zip"
)

# Download --------------------------------------------------------------------

zip <- tempfile(fileext = ".zip")
utils::download.file(url, zip, mode = "wb", quiet = TRUE)

dir <- tempfile()
utils::unzip(zip, files = "municipio_tse_ibge.csv", exdir = dir)

raw <- utils::read.csv2(
  file.path(dir, "municipio_tse_ibge.csv"),
  fileEncoding = "latin1",
  colClasses = "character"
)

required <- c(
  "CD_MUNICIPIO_IBGE",
  "NM_MUNICIPIO_IBGE",
  "CD_UF_IBGE",
  "SG_UF",
  "CD_MUNICIPIO_TSE",
  "NM_MUNICIPIO_TSE"
)
missing <- setdiff(required, names(raw))
if (length(missing) > 0) {
  cli::cli_abort("The TSE file lacks column{?s} {.field {missing}}.")
}

# Clean -----------------------------------------------------------------------

municipios <- tibble::tibble(
  code_muni = as.integer(raw$CD_MUNICIPIO_IBGE),
  name_muni = raw$NM_MUNICIPIO_IBGE,
  code_state = as.integer(raw$CD_UF_IBGE),
  abbrev_state = raw$SG_UF,
  code_muni_tse = as.integer(raw$CD_MUNICIPIO_TSE),
  name_muni_tse = raw$NM_MUNICIPIO_TSE
)
municipios <- municipios[order(municipios$code_muni), ]

# Check -----------------------------------------------------------------------

checks <- c(
  "IBGE codes are unique" = anyDuplicated(municipios$code_muni) == 0,
  "TSE codes are unique" = anyDuplicated(municipios$code_muni_tse) == 0,
  "No codes are missing" = !anyNA(municipios$code_muni) &&
    !anyNA(municipios$code_muni_tse),
  "IBGE codes have 7 digits" = all(nchar(municipios$code_muni) == 7),
  "IBGE codes start with the state code" = all(
    municipios$code_muni %/% 1e5 == municipios$code_state
  ),
  "All 27 states are present" = length(unique(municipios$abbrev_state)) == 27
)

# TSE only creates municipalities, so a code in the current release that
# vanished from the new file means a truncated or broken download.
current <- here::here("data", "municipios.rda")
if (file.exists(current)) {
  previous <- new.env()
  load(current, envir = previous)
  checks["No TSE code dropped since the last build"] <- all(
    previous$municipios$code_muni_tse %in% municipios$code_muni_tse
  )
}

if (!all(checks)) {
  cli::cli_abort(c(
    "The TSE crosswalk failed some checks.",
    rlang::set_names(names(checks)[!checks], "x")
  ))
}

cli::cli_inform(c(
  "v" = "{nrow(municipios)} municipalities.",
  "i" = "TSE generated the file on {unique(raw$DT_GERACAO)}."
))

usethis::use_data(municipios, overwrite = TRUE)
