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

# Columns whose type DuckDB would guess differently from one file to the next.
# TSE pads some codes and document numbers with zeros, writes -3 or -4 in some
# years instead, and has dates that do not exist in others.
tse_text_columns <- c(
  "sg_ue",
  "cd_cor_raca",
  "nr_cpf_candidato",
  "nr_cnpj_candidato",
  "nr_titulo_eleitoral_candidato",
  "nr_processo",
  "nr_protocolo_candidatura",
  "nr_cep",
  "nr_telefone_local"
)
tse_date_columns <- "dt_nascimento"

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
  problem <- tryCatch(
    outdated_problem(parquet, dataset),
    error = function(cnd) {
      # Another session may have deleted it, and then it is built again.
      if (file.exists(parquet)) {
        abort_unreadable(parquet, cnd)
      }
    }
  )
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

#' Error for a cached Parquet file that DuckDB cannot open
#'
#' Keeps the file, since the cause may be temporary, such as a drive that
#' disconnects, and some files take long to download again.
#' @noRd
abort_unreadable <- function(parquet, cnd) {
  reason <- strsplit(conditionMessage(cnd), "\n", fixed = TRUE)[[1]][[1]]
  cli::cli_abort(
    c(
      "Could not read {.file {basename(parquet)}} from the cache.",
      "x" = "{reason}",
      "i" = "If the file is damaged, download it again: delete {.path {parquet}}, or empty the cache with {.fun eleicoesbr_cache_clear}."
    ),
    class = "eleicoesbr_error_cache",
    call = NULL
  )
}

#' What is wrong with a cached Parquet file
#'
#' eleicoesbr 0.1.0 made two mistakes. It converted the first CSV in an
#' archive, and since 2026 the polling-place archive holds one CSV per state
#' plus their union, so it cached one state under the national name. It also
#' let DuckDB guess the type of every column, which turned text with only "F"
#' into logical and some codes into numbers.
#'
#' @return A phrase to follow the file name, or `NULL` if nothing is wrong.
#' @noRd
outdated_problem <- function(parquet, dataset) {
  if (dataset == "polling_places" && is_single_state(parquet)) {
    return("holds only one state")
  }
  types <- column_types(duckdb_con(), parquet_sql(duckdb_con(), parquet))
  if ("BOOLEAN" %in% types) {
    return("has text saved as TRUE or FALSE")
  }
  text <- types[names(types) %in% tse_text_columns]
  dates <- types[names(types) %in% tse_date_columns]
  if (any(text != "VARCHAR") || any(dates != "DATE")) {
    return("has columns of the wrong type")
  }
  return(NULL)
}

#' DuckDB types of the columns of a query, named by column
#' @noRd
column_types <- function(con, sql) {
  columns <- DBI::dbGetQuery(con, paste("DESCRIBE", sql))
  return(rlang::set_names(columns$column_type, columns$column_name))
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
#' The CSV is extracted to a temporary folder and deleted afterwards, since the
#' larger ones take several GB.
#'
#' @param csv Names the CSV may have, from `tse_csv_names()`. The first one
#'   in the archive is read.
#' @noRd
csv_to_parquet <- function(zip, parquet, csv) {
  files <- archive_files(zip)
  found <- intersect(csv, files$Name)
  if (length(found) == 0) {
    cli::cli_abort(
      c(
        "{.file {basename(zip)}} holds none of {.file {csv}}.",
        "i" = "TSE may have changed how it packs this file.",
        "i" = "Archive contents: {.file {files$Name}}",
        "i" = archive_hint
      ),
      class = "eleicoesbr_error_archive",
      call = NULL
    )
  }
  csv <- found[[1]]

  tmp <- withr::local_tempdir()
  extract_csv(zip, csv, tmp, size = files$Length[match(csv, files$Name)])

  cli::cli_inform(c("i" = "Converting {.file {csv}} to Parquet."))
  convert_csv(file.path(tmp, csv), parquet, zip)
  return(invisible(parquet))
}

#' Convert a TSE CSV to Parquet, and try again if a known problem stops it
#'
#' DuckDB rejects a file with bytes that are not Latin-1, and one where a later
#' value does not fit the column type it guessed from the first rows. Both are
#' rare and slow to check for, so this looks for them only after a failure.
#'
#' @param zip Archive the file came from, to name in errors.
#' @noRd
convert_csv <- function(path, parquet, zip) {
  encoding <- "latin-1"
  failure <- try_parquet(path, parquet, encoding)
  if (!is.null(failure) && repair_encoding(path, zip)) {
    encoding <- "utf-8"
    failure <- try_parquet(path, parquet, encoding)
  }
  if (!is.null(failure) && is_conversion_error(failure)) {
    cli::cli_inform(c(
      "i" = "Reading the whole file to find its column types, which can take a few minutes."
    ))
    failure <- try_parquet(path, parquet, encoding, all_rows = TRUE)
  }
  if (!is.null(failure)) {
    rlang::cnd_signal(failure)
  }
  return(invisible(parquet))
}

#' Try to write a CSV as Parquet
#' @return `NULL` if it worked, or the error.
#' @noRd
try_parquet <- function(...) {
  failure <- tryCatch(
    {
      write_parquet(...)
      NULL
    },
    error = identity
  )
  return(failure)
}

#' Did DuckDB fail because a value does not fit the type of its column?
#' @noRd
is_conversion_error <- function(cnd) {
  return(grepl("Conversion Error", conditionMessage(cnd), fixed = TRUE))
}

#' Write a TSE CSV as Parquet
#'
#' TSE CSVs are semicolon-separated. DuckDB guesses column types from the first
#' rows of each file, except for `tse_text_columns` and `tse_date_columns`,
#' which get the same type in every file. TSE has no logical columns, so the
#' types to guess from leave out BOOLEAN. It would turn a column that holds only
#' "F" (federal) into `FALSE`.
#'
#' @param encoding,all_rows See `csv_sql()`.
#' @noRd
write_parquet <- function(path, parquet, encoding, all_rows = FALSE) {
  con <- duckdb_con()
  columns <- names(column_types(con, csv_sql(con, path, encoding)))
  dates <- intersect(tse_date_columns, columns)
  as_text <- intersect(c(tse_text_columns, dates), columns)

  # Dates that do not exist, such as 29/02/1961, become missing. Some valid
  # ones have spaces, such as "27/4 /1940".
  replace <- if (length(dates) > 0) {
    parsed <- sprintf(
      "CAST(try_strptime(replace(%1$s, ' ', ''), '%%d/%%m/%%Y') AS DATE) AS %1$s",
      dates
    )
    paste0("REPLACE (", paste(parsed, collapse = ", "), ")")
  }
  sql <- sprintf(
    "COPY (SELECT * %s FROM (%s)) TO %s (FORMAT parquet)",
    paste(replace, collapse = ""),
    csv_sql(con, path, encoding, as_text, all_rows),
    DBI::dbQuoteString(con, parquet)
  )
  DBI::dbExecute(con, sql)
  return(invisible(parquet))
}

#' Query that reads a TSE CSV
#' @param encoding `"latin-1"`, or `"utf-8"` for a repaired file.
#' @param as_text Columns to read as text. DuckDB fails if one is not in the
#'   file.
#' @param all_rows Guess column types from every row? By default, DuckDB uses
#'   the first 20,480, which is much faster.
#' @noRd
csv_sql <- function(
  con,
  path,
  encoding,
  as_text = character(),
  all_rows = FALSE
) {
  types <- if (length(as_text) > 0) {
    pairs <- paste0("'", as_text, "': 'VARCHAR'", collapse = ", ")
    paste0(", types = {", pairs, "}")
  }
  sql <- sprintf(
    "SELECT * FROM read_csv(%s, delim = ';', encoding = '%s',
       normalize_names = true, hive_partitioning = false,
       auto_type_candidates = ['BIGINT', 'DOUBLE', 'TIME', 'DATE',
         'TIMESTAMP', 'VARCHAR']%s%s)",
    literal_path(con, path),
    encoding,
    paste(types, collapse = ""),
    if (all_rows) ", sample_size = -1" else ""
  )
  return(sql)
}

#' Rewrite a file as UTF-8 if its text is not all Latin-1
#'
#' Some TSE files have a few cells in UTF-8, such as birthplaces in the 2008
#' candidates, or could have quotes and dashes from Windows-1252. Both use the
#' bytes 80 to 9F, which Latin-1 reserves for control characters and DuckDB
#' rejects. A file without these bytes stays as it is. Reads the file in
#' chunks, since the larger ones take several GB.
#'
#' @param zip Archive the file came from, to name in errors.
#' @return `TRUE` if the file had such bytes and was rewritten.
#' @noRd
repair_encoding <- function(path, zip, chunk_size = 16 * 1024^2) {
  repaired <- paste0(path, ".repaired")
  withr::defer(delete_file(repaired))
  result <- write_utf8(path, repaired, chunk_size)
  if (!result$invalid) {
    return(FALSE)
  }
  check_size(repaired, size = result$size, zip)
  return(replace_file(repaired, path))
}

#' Thin wrapper so tests can make it fail
#' @return `TRUE` if it replaced the file.
#' @noRd
replace_file <- function(from, to) {
  return(suppressWarnings(file.rename(from, to)))
}

#' Copy a file as UTF-8
#' @return A list with `size`, the bytes it should have written, and `invalid`,
#'   whether the file had bytes that Latin-1 text does not use.
#' @noRd
write_utf8 <- function(from, to, chunk_size) {
  input <- file(from, open = "rb")
  withr::defer(close(input))
  output <- file(to, open = "wb")
  withr::defer(close(output))

  size <- 0
  invalid <- FALSE
  held <- raw()
  repeat {
    chunk <- readBin(input, "raw", n = chunk_size)
    last <- length(chunk) == 0
    bytes <- c(held, chunk)
    # A character may fall across two chunks, so hold back its first bytes.
    hold <- if (last) 0 else cut_bytes(bytes)
    held <- utils::tail(bytes, hold)
    bytes <- utils::head(bytes, length(bytes) - hold)

    invalid <- invalid || any(bytes >= as.raw(0x80) & bytes <= as.raw(0x9f))
    text <- to_utf8(bytes)
    writeBin(text, output)
    size <- size + length(text)
    if (last) {
      break
    }
  }
  return(list(size = size, invalid = invalid))
}

# First bytes of the UTF-8 characters to look for in TSE files. C2 and C3 start
# the two bytes of each Latin-1 symbol and letter, and E2 the three of dashes
# and curly quotes.
utf8_pair <- as.raw(c(0xc2, 0xc3))
utf8_triple <- as.raw(0xe2)

#' Is each byte one that continues a UTF-8 character?
#' @noRd
is_continuation <- function(bytes) {
  return(bytes >= as.raw(0x80) & bytes <= as.raw(0xbf))
}

#' How many bytes at the end may start a UTF-8 character that is cut?
#' @noRd
cut_bytes <- function(bytes) {
  end <- utils::tail(bytes, 2)
  if (utils::tail(end, 1) %in% c(utf8_pair, utf8_triple)) {
    return(1)
  }
  if (
    length(end) == 2 && end[[1]] == utf8_triple && is_continuation(end[[2]])
  ) {
    return(2)
  }
  return(0)
}

#' Convert bytes to UTF-8, keeping the characters that already are
#'
#' The other bytes are read as Windows-1252, which is Latin-1 plus quotes,
#' dashes and a few letters in the bytes 80 to 9F.
#' @noRd
to_utf8 <- function(bytes) {
  high <- which(bytes >= as.raw(0x80))
  if (length(high) == 0) {
    return(bytes)
  }
  padded <- c(bytes, raw(2))
  second <- is_continuation(padded[high + 1])
  third <- is_continuation(padded[high + 2])
  pairs <- high[bytes[high] %in% utf8_pair & second]
  triples <- high[bytes[high] %in% utf8_triple & second & third]
  valid <- c(pairs, pairs + 1, triples, triples + 1, triples + 2)

  other <- high[!high %in% valid]
  if (length(other) == 0) {
    return(bytes)
  }
  # Widen each of these bytes to the length of its character, then fill it in.
  characters <- cp1252_utf8[as.integer(bytes[other]) - 0x7f]
  widths <- lengths(characters)
  times <- rep(1L, length(bytes))
  times[other] <- widths
  text <- rep(bytes, times)
  before <- cumsum(widths - 1) - (widths - 1)
  at <- rep(other + before, widths) + sequence(widths) - 1
  text[at] <- unlist(characters)
  return(text)
}

# UTF-8 bytes of the Windows-1252 characters 80 to FF. It leaves five of them
# undefined (`NA`), which are dropped.
cp1252_utf8 <- lapply(
  c(
    c(0x20ac, NA, 0x201a, 0x0192, 0x201e, 0x2026, 0x2020, 0x2021),
    c(0x02c6, 0x2030, 0x0160, 0x2039, 0x0152, NA, 0x017d, NA),
    c(NA, 0x2018, 0x2019, 0x201c, 0x201d, 0x2022, 0x2013, 0x2014),
    c(0x02dc, 0x2122, 0x0161, 0x203a, 0x0153, NA, 0x017e, 0x0178),
    0xa0:0xff
  ),
  function(code) if (is.na(code)) raw() else charToRaw(intToUtf8(code))
)

#' Files in a zip archive, with their sizes
#' @noRd
archive_files <- function(zip) {
  files <- tryCatch(
    utils::unzip(zip, list = TRUE),
    error = function(cnd) {
      cli::cli_abort(
        c(
          "Could not open {.file {basename(zip)}}.",
          "i" = "The archive may be damaged.",
          "i" = archive_hint
        ),
        class = "eleicoesbr_error_archive",
        call = NULL
      )
    }
  )
  return(files)
}

#' Extract a CSV from an archive, and stop if any of it is missing or damaged
#'
#' `zip::unzip()` checks the CSV against the checksum in the archive, which
#' `utils::unzip()` ignores. It fails on a full disk, except when only the last
#' few KB do not fit, so this also checks the size. Cut at the end of a line,
#' the CSV would still convert.
#'
#' @param size Size of the CSV in bytes, as listed in the archive.
#' @noRd
extract_csv <- function(zip, csv, exdir, size) {
  tryCatch(
    zip::unzip(zip, files = csv, exdir = exdir),
    error = function(cnd) abort_incomplete(conditionMessage(cnd), zip)
  )
  return(check_size(file.path(exdir, csv), size, zip))
}

#' Stop if a file does not have the expected size in bytes
#' @noRd
check_size <- function(path, size, zip) {
  written <- file.size(path)
  if (!isTRUE(written == size)) {
    sizes <- format(c(written, size), big.mark = ",", trim = TRUE)
    reason <- paste(sizes[[1]], "of", sizes[[2]], "bytes were written.")
    abort_incomplete(reason, zip)
  }
  return(invisible(path))
}

#' Error for a CSV that was only partly written to the temporary folder
#' @noRd
abort_incomplete <- function(reason, zip) {
  cli::cli_abort(
    c(
      "The CSV in {.file {basename(zip)}} was not fully extracted.",
      "x" = "{reason}",
      "i" = "The disk may be full. The larger files need several GB in {.path {tempdir()}}.",
      "i" = "The archive may also be damaged.",
      "i" = archive_hint
    ),
    class = "eleicoesbr_error_archive",
    call = NULL
  )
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
