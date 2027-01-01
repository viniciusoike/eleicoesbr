test_that("read_polling_places() returns numeric coordinates", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022)
  expect_s3_class(places, "tbl_df")
  expect_type(places$lat, "double")
  expect_type(places$lon, "double")
})

test_that("read_polling_places() turns TSE's -1 coordinates into NA", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022, round = 2, code_muni_tse = 71072)
  missing <- places[places$nm_local_votacao == "PRESÍDIO B", ]
  expect_true(is.na(missing$lat))
  expect_true(is.na(missing$lon))
})

test_that("read_polling_places() reads coordinates with a decimal comma", {
  local_cache()
  # TSE writes 2026 coordinates as "-23,56", and earlier years as "-23.56".
  comma <- gsub('"(-?[0-9]+)\\.([0-9]+)"', '"\\1,\\2"', fixture_places)
  write_fixture_zip(comma, "polling_places", 2026)
  write_fixture_zip(fixture_places, "polling_places", 2022)
  coordinates <- c("nr_latitude", "nr_longitude", "lat", "lon")
  with_comma <- read_polling_places(2026)[coordinates]
  with_point <- read_polling_places(2022)[coordinates]
  expect_equal(with_comma, with_point)
  expect_setequal(with_comma$lat, c(-23.56, NA, -9.82, 27.72))
  expect_setequal(with_comma$lon, c(-46.65, NA, -66.88, 85.33))
  # And from the cached Parquet file, as a lazy table
  places <- read_polling_places(2026, code_muni_tse = 1120, lazy = TRUE)
  places <- dplyr::collect(places)
  expect_equal(places$lat, -9.82)
  expect_equal(places$lon, -66.88)
})

test_that("read_polling_places() filters by round and municipality", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022, round = 2, code_muni_tse = 71072)
  expect_equal(nrow(places), 2)
})

test_that("read_polling_places() matches codes with leading zeros", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022, code_muni_tse = 1120)
  expect_equal(places$nm_municipio, "ACRELÂNDIA")
})

test_that("read_polling_places() rejects years TSE does not publish", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("no network in tests")
  )
  expect_error(read_polling_places(2008), "2010")
})

test_that("read_polling_places() adds the IBGE code and an integer TSE code", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022)
  expect_type(places$cd_municipio, "integer")
  expect_equal(
    match("code_muni", names(places)),
    match("cd_municipio", names(places)) + 1
  )
  acre <- places[places$cd_municipio == 1120, ]
  expect_equal(acre$code_muni, 1200013L)
})

test_that("read_polling_places() filters by IBGE code", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022, code_muni = 1200013)
  expect_equal(places$nm_municipio, "ACRELÂNDIA")
})

test_that("read_polling_places() leaves the IBGE code missing abroad", {
  local_cache()
  write_fixture_zip(fixture_places, "polling_places", 2022)
  places <- read_polling_places(2022)
  abroad <- places[places$sg_uf == "ZZ", ]
  expect_equal(abroad$cd_municipio, 29173L)
  expect_equal(abroad$code_muni, NA_integer_)
  expect_false(anyNA(places$code_muni[places$sg_uf != "ZZ"]))
})

test_that("read_polling_places() reads 2026-style national archives", {
  local_cache()
  # Since 2026 TSE ships one CSV per state plus their union.
  csvs <- list(
    eleitorado_local_votacao_2026_AC.csv = fixture_places[c(1, 5)],
    eleitorado_local_votacao_2026_BRASIL.csv = fixture_places
  )
  write_fixture_archive(csvs, "polling_places", 2026)
  places <- read_polling_places(2026)
  expect_equal(nrow(places), 5)
})

# eleicoesbr 0.1.0 converted the first CSV in an archive, which in the 2026
# layout holds a single state.
write_stale_places <- function() {
  csvs <- list(
    eleitorado_local_votacao_2026_AC.csv = fixture_places[c(1, 5)],
    eleitorado_local_votacao_2026_BRASIL.csv = fixture_places
  )
  zip <- write_fixture_archive(csvs, "polling_places", 2026)
  parquet <- cache_path("polling_places", 2026, ext = "parquet")
  csv_to_parquet(zip, parquet, "eleitorado_local_votacao_2026_AC.csv")
  return(zip)
}

test_that("a single-state file cached by 0.1.0 is rebuilt from its archive", {
  dir <- local_cache()
  write_stale_places()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("no network in tests")
  )
  expect_message(places <- read_polling_places(2026), "one state")
  expect_equal(nrow(places), 5)
  expect_equal(list.files(dir), "eleitorado_local_votacao_2026.parquet")
  expect_no_message(again <- read_polling_places(2026))
  expect_equal(again, places)
})

test_that("a single-state file without its archive is downloaded again", {
  local_cache()
  zip <- write_stale_places()
  archive <- withr::local_tempfile(fileext = ".zip")
  file.rename(zip, archive)
  local_mocked_bindings(
    download_file = function(url, destfile, ...) file.copy(archive, destfile)
  )
  expect_equal(nrow(read_polling_places(2026)), 5)
})

test_that("a single-state file is never returned when the download fails", {
  local_cache()
  file.remove(write_stale_places())
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("could not resolve host")
  )
  for (attempt in 1:2) {
    expect_error(
      read_polling_places(2026),
      class = "eleicoesbr_error_download"
    )
  }
})

test_that("a single-state file that cannot be deleted raises a cache error", {
  local_cache()
  write_stale_places()
  local_mocked_bindings(delete_file = function(path) invisible(FALSE))
  expect_error(read_polling_places(2026), class = "eleicoesbr_error_cache")
})
