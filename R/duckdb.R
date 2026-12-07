# DuckDB connection ----------------------------------------------------------

the <- new.env(parent = emptyenv())

#' Shared in-memory DuckDB connection
#'
#' Lazy tables returned by the read functions keep using this connection, so
#' it stays open for the whole session. `shared_home = FALSE` keeps DuckDB
#' out of `~/.duckdb`.
#' @noRd
duckdb_con <- function() {
  if (is.null(the$con) || !DBI::dbIsValid(the$con)) {
    the$con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
  }
  return(the$con)
}

#' Lazy table over a Parquet file
#' @noRd
parquet_tbl <- function(path) {
  sql <- sprintf("SELECT * FROM read_parquet('%s')", path)
  return(dplyr::tbl(duckdb_con(), dbplyr::sql(sql)))
}

#' Collect a lazy table unless the caller asked for it lazy
#' @noRd
maybe_collect <- function(tbl, lazy) {
  if (lazy) {
    return(tbl)
  }
  return(dplyr::collect(tbl))
}
