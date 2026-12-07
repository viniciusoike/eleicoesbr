test_that("read_votes() returns a tibble with lowercase columns", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_s3_class(votes, "tbl_df")
  expect_true(all(c("nr_turno", "cd_municipio", "qt_votos") %in% names(votes)))
  expect_equal(nrow(votes), 5)
})

test_that("read_votes() reads Latin-1 text correctly", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_true("SÃO PAULO" %in% votes$nm_municipio)
})

test_that("read_votes() filters by round and TSE municipality code", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR", round = 2, code_muni_tse = 71072)
  expect_equal(nrow(votes), 2)
  expect_equal(sum(votes$qt_votos), 235)
})

test_that("read_votes(lazy = TRUE) returns a lazy table", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR", lazy = TRUE)
  expect_s3_class(votes, "tbl_lazy")
  expect_equal(nrow(dplyr::collect(votes)), 5)
})

test_that("read_votes() validates its arguments", {
  expect_error(read_votes(2021, uf = "SP"), class = "rlang_error")
  expect_error(read_votes(2022, uf = "XX"), "uf")
  expect_error(read_votes(2022, uf = "SP", round = 3), "round")
})

test_that("read_votes() only accepts uf = 'BR' in general elections", {
  expect_error(read_votes(2024, uf = "BR"), "general elections")
})

test_that("read_votes() works with an apostrophe in the cache path", {
  dir <- local_cache()
  quirky <- file.path(dir, "d'oeste")
  dir.create(quirky)
  withr::local_options(eleicoesbr.cache_dir = quirky)
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_equal(nrow(votes), 5)
})
