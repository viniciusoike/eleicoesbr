test_that("read_votes_zone() reads the national file with IBGE codes", {
  local_cache()
  write_fixture_archive(fixture_votes_zone, "votes_zone", 2022)
  votes <- read_votes_zone(2022)
  expect_equal(nrow(votes), 5)
  expect_false(999 %in% votes$qt_votos_nominais)
  expect_type(votes$cd_municipio, "integer")
  expect_equal(
    match("code_muni", names(votes)),
    match("cd_municipio", names(votes)) + 1
  )
  expect_true(is.na(votes$code_muni[votes$sg_uf == "ZZ"]))
  expect_true(all(votes$code_muni[votes$sg_uf == "SP"] == 3550308L))
  expect_equal(votes$code_muni[votes$sg_uf == "RJ"], 3304557L)
})

test_that("read_votes_zone() filters by state, round and municipality", {
  local_cache()
  write_fixture_archive(fixture_votes_zone, "votes_zone", 2022)
  sp <- read_votes_zone(2022, uf = "SP", round = 2)
  expect_equal(sum(sp$qt_votos_nominais), 2000)
  by_ibge <- read_votes_zone(2022, round = 2, code_muni = 3550308)
  by_tse <- read_votes_zone(2022, round = 2, code_muni_tse = 71072)
  expect_equal(by_ibge, by_tse)
  expect_equal(nrow(by_ibge), 2)
})

test_that("read_votes_zone(lazy = TRUE) returns a lazy table", {
  local_cache()
  write_fixture_archive(fixture_votes_zone, "votes_zone", 2022)
  votes <- read_votes_zone(2022, lazy = TRUE)
  expect_s3_class(votes, "tbl_lazy")
  expect_equal(nrow(dplyr::collect(votes)), 5)
})

test_that("read_votes_zone() validates its arguments", {
  expect_error(read_votes_zone(1993), "1994")
  expect_error(read_votes_zone(2022, uf = "BR"), "uf")
  expect_error(read_votes_zone(2022, round = 3), "round")
  expect_error(read_votes_zone(2022, code_muni = 71072), "code_muni_tse")
})

test_that("read_votes_zone(uf = 'BR') says where presidential votes are", {
  expect_error(read_votes_zone(2022, uf = "BR"), "each state")
  expect_error(read_votes_zone(2024, uf = "BR"), "each state")
})

test_that("read_votes_zone() accepts a named uf and round", {
  local_cache()
  write_fixture_archive(fixture_votes_zone, "votes_zone", 2022)
  votes <- read_votes_zone(2022, uf = c(state = "SP"), round = c(runoff = 2))
  expect_equal(votes, read_votes_zone(2022, uf = "SP", round = 2))
  expect_equal(nrow(votes), 2)
})
