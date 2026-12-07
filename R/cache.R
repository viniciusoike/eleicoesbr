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
#' TSE archives, their Parquet conversions and leftover staging files, matched
#' by the dataset prefixes in `tse_datasets`.
#' @noRd
cache_files <- function(dir) {
  prefixes <- vapply(tse_datasets, function(spec) spec$prefix, character(1))
  pattern <- paste0(
    "^(",
    paste(prefixes, collapse = "|"),
    ")_.+\\.(zip|parquet|part)$"
  )
  files <- list.files(dir, pattern = pattern, full.names = TRUE)
  return(files)
}

#' Clear the eleicoesbr cache
#'
#' Deletes the TSE archives and Parquet files that eleicoesbr saved in the
#' cache folder. Other files in the folder are kept. The next read downloads
#' the data again.
#'
#' Files are cached in `tools::R_user_dir("eleicoesbr", "cache")`. Set
#' `options(eleicoesbr.cache_dir = "<folder>")` to use another folder, such
#' as an external drive.
#'
#' @return The cache folder, invisibly.
#' @export
eleicoesbr_cache_clear <- function() {
  dir <- cache_dir()
  files <- cache_files(dir)
  unlink(files)
  cli::cli_inform(c(
    "v" = "Removed {length(files)} file{?s} from {.path {dir}}."
  ))
  return(invisible(dir))
}
