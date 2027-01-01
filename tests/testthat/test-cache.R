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

test_that("eleicoesbr_cache_clear() keeps look-alike files", {
  dir <- local_cache()
  file.create(file.path(
    dir,
    c(
      "votacao_secao_2022_SP.parquet",
      "votacao_secao_2022_SP_backup.parquet",
      "eleitorado_local_votacao_2022_old.zip"
    )
  ))
  eleicoesbr_cache_clear()
  expect_setequal(
    list.files(dir),
    c(
      "votacao_secao_2022_SP_backup.parquet",
      "eleitorado_local_votacao_2022_old.zip"
    )
  )
})

test_that("eleicoesbr_cache_clear() reads the folder name literally", {
  root <- withr::local_tempdir()
  cache <- file.path(root, "cache[TSE]")
  sibling <- file.path(root, "cacheT")
  dir.create(cache)
  dir.create(sibling)
  name <- "votacao_secao_2022_SP.parquet"
  file.create(file.path(c(cache, sibling), name))
  withr::local_options(eleicoesbr.cache_dir = cache)
  eleicoesbr_cache_clear()
  expect_length(list.files(cache), 0)
  expect_equal(list.files(sibling), name)
})

test_that("eleicoesbr_cache_clear() warns about files it could not delete", {
  skip_on_os("windows") # Folder permissions do not stop deletion there
  dir <- local_cache()
  name <- "votacao_secao_2022_BR.parquet"
  file.create(file.path(dir, name))
  Sys.chmod(dir, "555")
  withr::defer(Sys.chmod(dir, "755"))
  skip_if(file.access(dir, mode = 2) == 0, "running as root")
  expect_warning(
    expect_message(eleicoesbr_cache_clear(), "Removed 0 files "),
    name
  )
  expect_equal(list.files(dir), name)
})

test_that("eleicoesbr_cache_clear() deletes links whose target is missing", {
  skip_on_os("windows") # Links need extra permissions there
  dir <- local_cache()
  file.symlink(
    file.path(dir, "unmounted"),
    file.path(dir, "votacao_secao_2022_BR.parquet")
  )
  expect_message(eleicoesbr_cache_clear(), "Removed 1 file ")
  expect_length(list.files(dir), 0)
})

test_that("eleicoesbr_cache_clear() keeps folders", {
  dir <- local_cache()
  dir.create(file.path(dir, "consulta_cand_2022.zip"))
  expect_message(eleicoesbr_cache_clear(), "Removed 0 files ")
  expect_equal(list.files(dir), "consulta_cand_2022.zip")
})

test_that("eleicoesbr_cache_clear() does not warn when it deletes every file", {
  dir <- local_cache()
  file.create(file.path(dir, "votacao_secao_2022_SP.parquet"))
  expect_no_warning(
    expect_message(eleicoesbr_cache_clear(), "Removed 1 file ")
  )
  expect_no_warning(
    expect_message(eleicoesbr_cache_clear(), "Removed 0 files ")
  )
})
