test_that("tse_url() points to the TSE open-data CDN", {
  base <- "https://cdn.tse.jus.br/estatistica/sead/odsele"
  expect_equal(
    tse_url("votes", 2022, "SP"),
    paste0(base, "/votacao_secao/votacao_secao_2022_SP.zip")
  )
  expect_equal(
    tse_url("polling_places", 2024),
    paste0(
      base,
      "/eleitorado_locais_votacao/eleitorado_local_votacao_2024.zip"
    )
  )
})

test_that("tse_parquet() converts a cached zip without downloading", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  path <- tse_parquet("votes", 2022, "BR")
  expect_true(file.exists(path))
  expect_match(path, "votacao_secao_2022_BR\\.parquet$")
})

test_that("tse_parquet() reuses an existing parquet file", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  path <- tse_parquet("votes", 2022, "BR")
  before <- file.mtime(path)
  Sys.sleep(1)
  tse_parquet("votes", 2022, "BR")
  expect_equal(file.mtime(path), before)
})

test_that("a failed download raises a download error", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("HTTP status was '404'")
  )
  expect_error(
    read_votes(2028, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
})

test_that("an interrupted download leaves nothing in the cache", {
  dir <- local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      writeLines("half a zip", destfile)
      stop("connection reset")
    }
  )
  expect_error(read_votes(2022, uf = "SP"))
  expect_length(list.files(dir), 0)
})

test_that("a failed conversion leaves no Parquet file in the cache", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  local_mocked_bindings(
    csv_to_parquet = function(zip, parquet) {
      writeLines("half a parquet", parquet)
      stop("disk full")
    }
  )
  expect_error(read_votes(2022, uf = "BR"))
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})

test_that("a truncated download that only warns is not cached", {
  dir <- local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      writeLines("half a zip", destfile)
      warning("downloaded length 10 != reported length 100")
      0L
    }
  )
  expect_error(
    read_votes(2022, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
  expect_length(list.files(dir), 0)
})

test_that("the download error reports the HTTP status", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      warning("cannot open URL: HTTP status was '404 Not Found'")
      stop("cannot open URL")
    }
  )
  expect_error(read_votes(2028, uf = "SP"), "404 Not Found")
})

test_that("a download that is not a zip archive is not cached", {
  dir <- local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      writeLines("<html>404 Not Found</html>", destfile)
      0L
    }
  )
  expect_error(
    read_votes(2028, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
  expect_length(list.files(dir), 0)
})

test_that("each writer stages to its own file next to the destination", {
  dir <- local_cache()
  dest <- file.path(dir, "votacao_secao_2022_BR.zip")
  a <- staging_path(dest)
  b <- staging_path(dest)
  expect_false(a == b)
  expect_equal(dirname(a), dir)
})

test_that("publish_file() raises a cache error when the rename fails", {
  dir <- local_cache()
  from <- file.path(dir, "staged.part")
  writeLines("data", from)
  to <- file.path(dir, "occupied")
  dir.create(to)
  writeLines("x", file.path(to, "file"))
  expect_error(publish_file(from, to), class = "eleicoesbr_error_cache")
})
