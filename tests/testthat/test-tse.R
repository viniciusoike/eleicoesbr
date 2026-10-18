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
