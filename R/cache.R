# Cache ----------------------------------------------------------------------

#' Cache folder
#'
#' Downloaded TSE archives and their Parquet conversions live here. Set the
#' `eleicoesbr.cache_dir` option to use another folder.
#'
#' @return The path to the cache folder.
#' @noRd
cache_dir <- function() {
  dir <- getOption(
    "eleicoesbr.cache_dir",
    tools::R_user_dir("eleicoesbr", "cache")
  )
  return(dir)
}

#' Path of a cached file
#'
#' Files keep the TSE archive name (`votacao_secao_2022_SP.zip`), with the
#' extension swapped for the Parquet conversion.
#'
#' @param dataset One of `names(tse_datasets)`.
#' @param year Election year.
#' @param uf State abbreviation, or `NULL` for national-only datasets.
#' @param ext File extension, `"zip"` or `"parquet"`.
#' @noRd
cache_path <- function(dataset, year, uf = NULL, ext) {
  name <- tse_file_name(dataset, year, uf)
  path <- file.path(cache_dir(), paste0(name, ".", ext))
  return(path)
}

#' Files eleicoesbr saved in a cache folder
#'
#' Only names the package generates: `<prefix>_<year>[_<uf>].zip`, its
#' `.parquet` conversion, and staging files `<name>-<hex>.part` left by an
#' interrupted run.
#' @noRd
cache_files <- function(dir) {
  names <- vapply(
    tse_datasets,
    function(spec) {
      uf <- if (spec$by_uf) {
        paste0("_(", paste(c(ufs, "BR"), collapse = "|"), ")")
      }
      paste0(spec$prefix, "_[0-9]{4}", uf)
    },
    character(1)
  )
  pattern <- paste0(
    "^(",
    paste(names, collapse = "|"),
    ")\\.(zip|parquet)(-[0-9a-f]+\\.part)?$"
  )
  files <- list.files(dir, pattern = pattern, full.names = TRUE)
  return(files[!dir.exists(files)])
}

#' Clear the eleicoesbr cache
#'
#' Deletes the TSE archives, Parquet files and leftover partial downloads
#' that eleicoesbr saved in the cache folder. It keeps other files in the
#' folder. The next read downloads the data again.
#'
#' Files are cached in `tools::R_user_dir("eleicoesbr", "cache")`. Set
#' `options(eleicoesbr.cache_dir = "<folder>")` to use another folder, such
#' as an external drive.
#'
#' The cache keeps only Parquet copies. Read functions delete each TSE archive
#' (`.zip`) from the folder once its Parquet copy exists, including archives
#' you put there yourself, so keep your own copies elsewhere.
#'
#' @return The cache folder, invisibly.
#' @export
#' @examples
#' # Use a temporary cache, so this keeps your own files
#' old <- options(eleicoesbr.cache_dir = file.path(tempdir(), "cache"))
#' eleicoesbr_cache_clear()
#' options(old)
eleicoesbr_cache_clear <- function() {
  dir <- cache_dir()
  files <- cache_files(dir)
  # file.remove() takes paths literally; unlink() would expand [ ] and *.
  suppressWarnings(file.remove(files))
  kept <- basename(cache_files(dir))
  cli::cli_inform(c(
    "v" = "Removed {length(files) - length(kept)} file{?s} from {.path {dir}}."
  ))
  if (length(kept) > 0) {
    cli::cli_warn(c(
      "Could not delete {length(kept)} file{?s}: {.file {kept}}.",
      "i" = "{cli::qty(kept)}{?It/They} may be open in another program, or you may not have permission."
    ))
  }
  return(invisible(dir))
}
