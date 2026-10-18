# TSE files ------------------------------------------------------------------

tse_base_url <- "https://cdn.tse.jus.br/estatistica/sead/odsele"

# Folder on the TSE CDN and file prefix for each dataset. `by_uf` datasets
# ship one archive per state (plus "BR" for president); the others ship one
# national archive.
tse_datasets <- list(
  votes = list(
    folder = "votacao_secao",
    prefix = "votacao_secao",
    by_uf = TRUE
  ),
  polling_places = list(
    folder = "eleitorado_locais_votacao",
    prefix = "eleitorado_local_votacao",
    by_uf = FALSE
  )
)

#' TSE archive name, without extension
#' @noRd
tse_file_name <- function(dataset, year, uf = NULL) {
  spec <- tse_datasets[[dataset]]
  parts <- c(spec$prefix, year, if (spec$by_uf) uf)
  return(paste(parts, collapse = "_"))
}

#' Download URL of a TSE archive
#' @noRd
tse_url <- function(dataset, year, uf = NULL) {
  spec <- tse_datasets[[dataset]]
  file <- paste0(tse_file_name(dataset, year, uf), ".zip")
  return(paste(tse_base_url, spec$folder, file, sep = "/"))
}

#' Local Parquet copy of a TSE archive
#'
#' Downloads the archive unless it is already cached, then converts its CSV
#' to Parquet once. Later calls return the cached Parquet file. Column names
#' are lowercased during conversion.
#'
#' @return Path to the Parquet file.
#' @noRd
tse_parquet <- function(dataset, year, uf = NULL) {
  parquet <- cache_path(dataset, year, uf, ext = "parquet")
  if (file.exists(parquet)) {
    return(parquet)
  }

  zip <- cache_path(dataset, year, uf, ext = "zip")
  if (!file.exists(zip)) {
    download_tse(tse_url(dataset, year, uf), zip)
  }

  csv_to_parquet(zip, parquet)
  return(parquet)
}

#' Download a file into the cache
#' @noRd
download_tse <- function(url, dest) {
  dir.create(dirname(dest), showWarnings = FALSE, recursive = TRUE)
  cli::cli_inform(c("i" = "Downloading {.url {url}}"))
  withr::local_options(timeout = max(3600, getOption("timeout")))
  status <- utils::download.file(url, dest, mode = "wb", quiet = TRUE)
  if (status != 0) {
    unlink(dest)
    cli::cli_abort("Download failed for {.url {url}}.")
  }
  return(invisible(dest))
}

#' Convert the CSV inside a TSE zip to Parquet
#'
#' TSE CSVs are Latin-1 and semicolon-separated. The CSV is extracted to a
#' temporary folder and deleted afterwards, since the larger ones take
#' several GB.
#' @noRd
csv_to_parquet <- function(zip, parquet) {
  files <- utils::unzip(zip, list = TRUE)$Name
  csv <- files[grepl("\\.csv$", files)][1]

  tmp <- withr::local_tempdir()
  utils::unzip(zip, files = csv, exdir = tmp)

  cli::cli_inform(c("i" = "Converting {.file {csv}} to Parquet."))
  con <- duckdb_con()
  sql <- sprintf(
    "COPY (SELECT * FROM read_csv('%s', delim = ';', encoding = 'latin-1',
       normalize_names = true)) TO '%s' (FORMAT parquet)",
    file.path(tmp, csv),
    parquet
  )
  DBI::dbExecute(con, sql)
  return(invisible(parquet))
}
