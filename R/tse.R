# TSE files ------------------------------------------------------------------

tse_base_url <- "https://cdn.tse.jus.br/estatistica/sead/odsele"

# Folder on the TSE CDN, file prefix, first published year and the columns
# each reader needs, for each dataset. `by_uf` datasets ship one archive per
# state (plus "BR" for president); the others ship one national archive.
tse_datasets <- list(
  votes = list(
    folder = "votacao_secao",
    prefix = "votacao_secao",
    by_uf = TRUE,
    first_year = 2008,
    columns = c("nr_turno", "cd_municipio")
  ),
  polling_places = list(
    folder = "eleitorado_locais_votacao",
    prefix = "eleitorado_local_votacao",
    by_uf = FALSE,
    first_year = 2010,
    columns = c(
      "sg_uf",
      "nr_turno",
      "cd_municipio",
      "nr_latitude",
      "nr_longitude"
    )
  ),
  candidates = list(
    folder = "consulta_cand",
    prefix = "consulta_cand",
    by_uf = FALSE,
    first_year = 1994,
    columns = c("sg_uf", "nr_turno", "sq_candidato")
  ),
  votes_zone = list(
    folder = "votacao_candidato_munzona",
    prefix = "votacao_candidato_munzona",
    by_uf = FALSE,
    first_year = 1994,
    columns = c("sg_uf", "nr_turno", "cd_municipio", "sq_candidato")
  )
)

#' TSE archive name, without extension
#' @noRd
tse_file_name <- function(dataset, year, uf = NULL) {
  spec <- tse_datasets[[dataset]]
  parts <- c(spec$prefix, year, if (spec$by_uf) uf)
  return(paste(parts, collapse = "_"))
}

#' Names the CSV to read inside a TSE archive may have, in order of preference
#'
#' Archives hold a CSV named after them, or, for national archives, one CSV
#' per state plus their union, `<archive>_BRASIL.csv`. TSE moved some
#' datasets to the national layout over time, such as polling places in 2026.
#' @noRd
tse_csv_names <- function(dataset, year, uf = NULL) {
  name <- tse_file_name(dataset, year, uf)
  return(paste0(name, c("_BRASIL", ""), ".csv"))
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
#' to Parquet once and deletes the archive. Later calls return the cached
#' Parquet file, deleting any archive left next to it. Column names are
#' lowercased during conversion.
#'
#' Both steps write to a unique staging file and rename it when done, so a
#' failed, interrupted or concurrent run never leaves a truncated file under
#' the final name. A failed conversion keeps the archive, so the next call
#' converts it without downloading again. When another reader publishes the
#' Parquet file while this one downloads or converts, a failure in either
#' step returns that reader's file instead.
#'
#' eleicoesbr 0.1.0 cached some files incorrectly, and `drop_outdated()`
#' deletes such a file first, so it is built again.
#'
#' @return Path to the Parquet file.
#' @noRd
tse_parquet <- function(dataset, year, uf = NULL) {
  parquet <- cache_path(dataset, year, uf, ext = "parquet")
  zip <- cache_path(dataset, year, uf, ext = "zip")
  drop_outdated(parquet, dataset)
  if (file.exists(parquet)) {
    remove_archive(zip)
    return(parquet)
  }

  if (!file.exists(zip)) {
    downloaded <- unless_published(
      download_tse(tse_url(dataset, year, uf), zip),
      parquet
    )
    if (!downloaded) {
      return(parquet)
    }
  }

  part <- staging_path(parquet)
  withr::defer(delete_file(part))
  csv <- tse_csv_names(dataset, year, uf)
  converted <- unless_published(csv_to_parquet(zip, part, csv), parquet)
  if (converted) {
    check_columns(part, tse_datasets[[dataset]]$columns, zip)
    publish_file(part, parquet)
  }
  remove_archive(zip)
  return(parquet)
}

#' Delete a Parquet file that an earlier version cached incorrectly
#'
#' Deletes the file before it is rebuilt, so that a failed download raises an
#' error instead of falling back to it.
#' @noRd
drop_outdated <- function(parquet, dataset) {
  if (!file.exists(parquet)) {
    return(invisible(parquet))
  }
  problem <- outdated_problem(parquet, dataset)
  if (is.null(problem)) {
    return(invisible(parquet))
  }
  if (!delete_file(parquet)) {
    cli::cli_abort(
      c(
        "{.file {basename(parquet)}} in the cache {problem}.",
        "x" = "An earlier version of eleicoesbr saved it, and it could not be deleted.",
        "i" = "Delete it yourself, then read it again: {.path {parquet}}"
      ),
      class = "eleicoesbr_error_cache",
      call = NULL
    )
  }
  cli::cli_inform(c(
    "!" = "{.file {basename(parquet)}} in the cache {problem}.",
    "i" = "An earlier version of eleicoesbr saved it. Building it again."
  ))
  return(invisible(parquet))
}

#' What is wrong with a cached Parquet file
#'
#' eleicoesbr 0.1.0 made two mistakes. It converted the first CSV in an
#' archive, and since 2026 the polling-place archive holds one CSV per state
#' plus their union, so it cached one state under the national name. It also
#' let DuckDB read text columns with only "F" or "N" as logical.
#'
#' @return A phrase to follow the file name, or `NULL` if nothing is wrong.
#' @noRd
outdated_problem <- function(parquet, dataset) {
  if (dataset == "polling_places" && is_single_state(parquet)) {
    return("holds only one state")
  }
  if (has_logical(parquet)) {
    return("has text saved as TRUE or FALSE")
  }
  return(NULL)
}

#' Does a Parquet file have logical columns?
#'
#' `csv_to_parquet()` never creates them.
#' @noRd
has_logical <- function(parquet) {
  con <- duckdb_con()
  sql <- paste(parquet_sql(con, parquet), "LIMIT 0")
  columns <- DBI::dbGetQuery(con, sql)
  return(any(vapply(columns, is.logical, logical(1))))
}

#' Do all rows of a Parquet file belong to one state?
#' @noRd
is_single_state <- function(parquet) {
  con <- duckdb_con()
  sql <- sprintf(
    "SELECT min(sg_uf) = max(sg_uf) AS single FROM (%s)",
    parquet_sql(con, parquet)
  )
  return(isTRUE(DBI::dbGetQuery(con, sql)$single))
}

#' Run a cache step unless another reader publishes the Parquet file first
#'
#' Another reader may convert the same archive and delete it while this one
#' downloads or converts it. When `expr` fails and `parquet` now exists, the
#' failure is moot.
#'
#' @return `TRUE` if `expr` ran, `FALSE` if it failed after another reader
#'   published `parquet`. Other failures propagate.
#' @noRd
unless_published <- function(expr, parquet) {
  ran <- tryCatch(
    {
      expr
      TRUE
    },
    error = function(cnd) {
      if (!file.exists(parquet)) {
        rlang::cnd_signal(cnd)
      }
      FALSE
    }
  )
  return(ran)
}

#' Delete a file by its literal path
#'
#' `unlink()` expands wildcards and `[ ]`, so a cache folder named
#' `cache[TSE]` would also match `cacheT`. `file.remove()` takes the path as
#' written.
#'
#' @return `TRUE` if the file is gone, invisibly.
#' @noRd
delete_file <- function(path) {
  if (file.exists(path)) {
    suppressWarnings(file.remove(path))
  }
  return(invisible(!file.exists(path)))
}

#' Delete a TSE archive whose Parquet copy is in place
#'
#' Warns instead of failing, since the Parquet file is still usable.
#' @noRd
remove_archive <- function(zip) {
  if (!delete_file(zip)) {
    cli::cli_warn(c(
      "Could not delete {.file {basename(zip)}} from the cache.",
      "i" = "Its Parquet copy is in place, so you can delete it yourself.",
      "i" = "Cache folder: {.path {dirname(zip)}}"
    ))
  }
  return(invisible(zip))
}

#' Download a file into the cache
#'
#' `download.file()` reports HTTP errors and truncated transfers as warnings,
#' sometimes without an error, so any warning counts as a failed download.
#' @noRd
download_tse <- function(url, dest) {
  dir.create(dirname(dest), showWarnings = FALSE, recursive = TRUE)
  part <- staging_path(dest)
  withr::defer(delete_file(part))

  cli::cli_inform(c("i" = "Downloading {.url {url}}"))
  withr::local_options(timeout = max(3600, getOption("timeout")))
  problems <- character()
  withCallingHandlers(
    tryCatch(
      download_file(url, part),
      error = function(cnd) problems <<- c(problems, conditionMessage(cnd))
    ),
    warning = function(cnd) {
      problems <<- c(problems, conditionMessage(cnd))
      invokeRestart("muffleWarning")
    }
  )
  if (length(problems) == 0 && !is_zip(part)) {
    problems <- "The downloaded file is not a zip archive."
  }
  if (length(problems) > 0) {
    abort_download(url, dest, problems)
  }

  publish_file(part, dest)
  return(invisible(dest))
}

#' Does a file open as a zip archive?
#' @noRd
is_zip <- function(path) {
  listing <- tryCatch(utils::unzip(path, list = TRUE), error = function(cnd) {
    NULL
  })
  return(!is.null(listing))
}

#' Unique staging file next to a cache file
#'
#' Same folder as `dest`, so the final rename stays on one file system.
#' @noRd
staging_path <- function(dest) {
  path <- tempfile(
    pattern = paste0(basename(dest), "-"),
    tmpdir = dirname(dest),
    fileext = ".part"
  )
  return(path)
}

#' Move a finished staging file to its cache name
#' @noRd
publish_file <- function(from, to) {
  moved <- suppressWarnings(file.rename(from, to))
  if (!moved) {
    cli::cli_abort(
      c(
        "Could not move {.file {basename(to)}} into the cache.",
        "i" = "Cache folder: {.path {dirname(to)}}"
      ),
      class = "eleicoesbr_error_cache",
      call = NULL
    )
  }
  return(invisible(to))
}

#' Error for a failed download, naming the HTTP status when there is one
#' @noRd
abort_download <- function(url, dest, problems) {
  status <- regmatches(problems, regexpr("HTTP status was '[^']+'", problems))
  reason <- if (length(status) > 0) status[[1]] else problems[[1]]
  cli::cli_abort(
    c(
      "Could not download {.file {basename(dest)}} from TSE.",
      "x" = "{reason}",
      "i" = "TSE may not publish this file, or the connection failed.",
      "i" = "URL: {.url {url}}"
    ),
    class = "eleicoesbr_error_download",
    call = NULL
  )
}

#' Thin wrapper so tests can replace the network call
#' @noRd
download_file <- function(url, destfile) {
  utils::download.file(
    url,
    destfile,
    method = "libcurl",
    mode = "wb",
    quiet = TRUE
  )
}

# Hint for archive errors, where `zip` is the archive. The archive stays in the
# cache, so later calls fail on the same file until it is deleted.
archive_hint <- paste(
  "To download the archive again, delete {.path {zip}},",
  "or empty the cache with {.fun eleicoesbr_cache_clear}."
)

#' Convert a CSV inside a TSE zip to Parquet
#'
#' TSE CSVs are Latin-1 and semicolon-separated. They have no logical columns,
#' so the types DuckDB may guess leave out BOOLEAN. It would turn a column that
#' holds only "F" (federal) or "N" (no) into `FALSE`. The CSV is extracted to a
#' temporary folder and deleted afterwards, since the larger ones take
#' several GB.
#'
#' @param csv Names the CSV may have, from `tse_csv_names()`. The first one
#'   in the archive is read.
#' @noRd
csv_to_parquet <- function(zip, parquet, csv) {
  files <- utils::unzip(zip, list = TRUE)$Name
  found <- intersect(csv, files)
  if (length(found) == 0) {
    cli::cli_abort(
      c(
        "{.file {basename(zip)}} holds none of {.file {csv}}.",
        "i" = "TSE may have changed how it packs this file.",
        "i" = "Archive contents: {.file {files}}",
        "i" = archive_hint
      ),
      class = "eleicoesbr_error_archive",
      call = NULL
    )
  }
  csv <- found[[1]]

  tmp <- withr::local_tempdir()
  utils::unzip(zip, files = csv, exdir = tmp)

  cli::cli_inform(c("i" = "Converting {.file {csv}} to Parquet."))
  con <- duckdb_con()
  sql <- sprintf(
    "COPY (SELECT * FROM read_csv(%s, delim = ';', encoding = 'latin-1',
       normalize_names = true, hive_partitioning = false,
       auto_type_candidates = ['BIGINT', 'DOUBLE', 'TIME', 'DATE',
         'TIMESTAMP', 'VARCHAR']))
     TO %s (FORMAT parquet)",
    literal_path(con, file.path(tmp, csv)),
    DBI::dbQuoteString(con, parquet)
  )
  DBI::dbExecute(con, sql)
  return(invisible(parquet))
}

#' Stop if a converted file lacks the columns its reader needs
#'
#' Catches TSE layout changes before the file is cached.
#' @noRd
check_columns <- function(parquet, columns, zip) {
  con <- duckdb_con()
  sql <- paste(parquet_sql(con, parquet), "LIMIT 0")
  missing <- setdiff(columns, names(DBI::dbGetQuery(con, sql)))
  if (length(missing) > 0) {
    cli::cli_abort(
      c(
        "The CSV in {.file {basename(zip)}} lacks column{?s} {.field {missing}}.",
        "i" = "TSE may have changed the layout of this file.",
        "i" = archive_hint
      ),
      class = "eleicoesbr_error_archive",
      call = NULL
    )
  }
  return(invisible(parquet))
}
