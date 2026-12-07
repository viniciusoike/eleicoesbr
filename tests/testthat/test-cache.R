test_that("cache_dir() follows the eleicoesbr.cache_dir option", {
  dir <- local_cache()
  expect_equal(cache_dir(), dir)
})

test_that("cache_dir() defaults to the user cache folder", {
  withr::local_options(eleicoesbr.cache_dir = NULL)
  expect_equal(cache_dir(), tools::R_user_dir("eleicoesbr", "cache"))
})

test_that("cache_path() names files after the TSE archive", {
  dir <- local_cache()
  expect_equal(
    cache_path("votes", 2022, "BR", ext = "zip"),
    file.path(dir, "votacao_secao_2022_BR.zip")
  )
  expect_equal(
    cache_path("polling_places", 2022, ext = "parquet"),
    file.path(dir, "eleitorado_local_votacao_2022.parquet")
  )
})

test_that("eleicoesbr_cache_clear() empties the cache", {
  dir <- local_cache()
  file.create(file.path(dir, "votacao_secao_2022_BR.parquet"))
  eleicoesbr_cache_clear()
  expect_length(list.files(dir), 0)
})

test_that("eleicoesbr_cache_clear() keeps files it did not create", {
  dir <- local_cache()
  file.create(file.path(
    dir,
    c(
      "votacao_secao_2022_BR.parquet",
      "eleitorado_local_votacao_2022.zip",
      "votacao_secao_2022_SP.zip-1a2b3c.part",
      "personal.xlsx"
    )
  ))
  eleicoesbr_cache_clear()
  expect_equal(list.files(dir), "personal.xlsx")
})
