# DuckDB connection ----------------------------------------------------------

the <- new.env(parent = emptyenv())

#' Shared in-memory DuckDB connection
#'
#' Lazy tables returned by the read functions keep using this connection, so
#' it stays open for the whole session. `shared_home = FALSE` keeps DuckDB
#' out of `~/.duckdb`. The connection holds the TSE and IBGE codes from
#' `municipios` as `eleicoesbr_municipios`, for `add_code_muni()` to join.
#' @noRd
duckdb_con <- function() {
  if (is.null(the$con) || !DBI::dbIsValid(the$con)) {
    the$con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
    codes <- eleicoesbr::municipios[c("code_muni_tse", "code_muni")]
    duckdb::duckdb_register(the$con, "eleicoesbr_municipios", codes)
  }
  return(the$con)
}

#' Quote a path so DuckDB reads that file and no other
#'
#' DuckDB expands `*`, `?` and `[ ]` in the paths it reads, so a cache folder
#' named `cache[TSE]` would read from `cacheT`. Inside brackets each of these
#' characters stands for itself. Paths DuckDB writes to need no escaping.
#' @noRd
literal_path <- function(con, path) {
  escaped <- gsub("([[*?])", "[\\1]", path)
  return(DBI::dbQuoteString(con, escaped))
}

#' Query that reads a whole Parquet file
#'
#' `hive_partitioning = false` stops DuckDB from adding a column when a
#' folder in the path is named like `ano=2022`.
#' @noRd
parquet_sql <- function(con, path) {
  sql <- sprintf(
    "SELECT * FROM read_parquet(%s, hive_partitioning = false)",
    literal_path(con, path)
  )
  return(sql)
}

#' Lazy table over a Parquet file
#'
#' Takes the full path, so the table still works after a change of working
#' directory when the cache folder is a relative path.
#' @noRd
parquet_tbl <- function(path) {
  con <- duckdb_con()
  path <- normalizePath(path, winslash = "/")
  return(dplyr::tbl(con, dbplyr::sql(parquet_sql(con, path))))
}

#' Keep the rows where a column has one value, or all rows if it is `NULL`
#'
#' Drops names, as in `c(state = "SP")`, which dbplyr would turn into `AS`.
#' @noRd
filter_value <- function(tbl, column, value) {
  if (is.null(value)) {
    return(tbl)
  }
  return(dplyr::filter(tbl, .data[[column]] == !!unname(value)))
}

#' Collect a lazy table unless the caller asked for it lazy
#' @noRd
maybe_collect <- function(tbl, lazy) {
  if (lazy) {
    return(tbl)
  }
  return(dplyr::collect(tbl))
}
