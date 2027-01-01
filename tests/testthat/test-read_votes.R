test_that("read_votes() returns a tibble with lowercase columns", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_s3_class(votes, "tbl_df")
  expect_true(all(c("nr_turno", "cd_municipio", "qt_votos") %in% names(votes)))
  expect_equal(nrow(votes), 6)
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
  expect_equal(nrow(dplyr::collect(votes)), 6)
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
  expect_equal(nrow(votes), 6)
})

test_that("read_votes() adds the IBGE code after the TSE code", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_type(votes$cd_municipio, "integer")
  expect_type(votes$code_muni, "integer")
  expect_equal(
    match("code_muni", names(votes)),
    match("cd_municipio", names(votes)) + 1
  )
  sp <- votes[votes$cd_municipio == 71072, ]
  expect_true(all(sp$code_muni == 3550308L))
  rj <- votes[votes$cd_municipio == 60011, ]
  expect_equal(rj$code_muni, 3304557L)
})

test_that("read_votes() leaves the IBGE code missing for sections abroad", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  abroad <- votes[votes$sg_uf == "ZZ", ]
  expect_equal(nrow(abroad), 1)
  expect_true(is.na(abroad$code_muni))
})

test_that("read_votes() filters by IBGE code like by TSE code", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  by_ibge <- read_votes(2022, uf = "BR", code_muni = 3550308)
  by_tse <- read_votes(2022, uf = "BR", code_muni_tse = 71072)
  expect_equal(nrow(by_ibge), 4)
  expect_equal(sum(by_ibge$qt_votos), sum(by_tse$qt_votos))
})

test_that("read_votes(lazy = TRUE) keeps the IBGE code", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR", code_muni = 3304557, lazy = TRUE)
  expect_s3_class(votes, "tbl_lazy")
  votes <- dplyr::collect(votes)
  expect_equal(votes$code_muni, 3304557L)
})

test_that("read_votes() joins to geobr-style data on code_muni", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR", round = 2)
  # geobr stores code_muni as a double
  shapes <- data.frame(code_muni = c(3550308, 3304557), region = c("SE", "SE"))
  joined <- dplyr::inner_join(votes, shapes, by = "code_muni")
  expect_equal(nrow(joined), 3)
})

test_that("read_votes() rejects code_muni together with code_muni_tse", {
  expect_error(
    read_votes(2022, uf = "BR", code_muni = 3550308, code_muni_tse = 71072),
    "code_muni_tse"
  )
})

test_that("read_votes() points TSE codes passed as code_muni to code_muni_tse", {
  expect_error(read_votes(2022, uf = "BR", code_muni = 71072), "code_muni_tse")
  expect_error(read_votes(2022, uf = "BR", code_muni = "3550308"), "code_muni")
})

test_that("read_votes() warns about unknown IBGE codes", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  expect_warning(
    votes <- read_votes(2022, uf = "BR", code_muni = c(3550308, 3599999)),
    "3599999"
  )
  expect_equal(nrow(votes), 4)
})

test_that("code_muni messages count the codes they list", {
  expect_snapshot(
    read_votes(2022, uf = "BR", code_muni = c(71072, 60011)),
    error = TRUE
  )
  expect_snapshot(read_votes(2022, uf = "BR", code_muni = 71072), error = TRUE)
})

test_that("read_votes() rejects municipality codes that are not whole numbers", {
  expect_error(read_votes(2022, uf = "BR", code_muni_tse = 71072.5), "whole")
  expect_error(read_votes(2022, uf = "BR", code_muni_tse = NA_real_), "whole")
  expect_error(read_votes(2022, uf = "BR", code_muni = 3550308.5), "whole")
  expect_error(read_votes(2022, uf = "BR", code_muni = Inf), "whole")
})

test_that("readers reject municipality codes too large to be a code", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  write_fixture_zip(fixture_places, "polling_places", 2022)
  expect_error(read_votes(2022, uf = "BR", code_muni_tse = 1e10), "too large")
  expect_error(read_votes(2022, uf = "BR", code_muni = 1e10), "too large")
  expect_error(read_polling_places(2022, code_muni_tse = 1e10), "too large")
})

test_that("readers reject empty municipality codes", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  write_fixture_zip(fixture_places, "polling_places", 2022)
  expect_error(read_votes(2022, uf = "BR", code_muni = integer()), "empty")
  expect_error(read_votes(2022, uf = "BR", code_muni_tse = numeric()), "empty")
  expect_error(read_polling_places(2022, code_muni = numeric()), "empty")
})

test_that("read_votes() adds IBGE codes after the connection is replaced", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  read_votes(2022, uf = "BR")
  DBI::dbDisconnect(the$con)
  votes <- read_votes(2022, uf = "BR", code_muni_tse = 60011)
  expect_equal(votes$code_muni, 3304557L)
})

# The national file has only "F" (federal) in TP_ABRANGENCIA, which DuckDB
# takes for false. It also takes "T" for true.
fixture_flags <- c(
  '"NR_TURNO";"SG_UF";"CD_MUNICIPIO";"TP_ABRANGENCIA";"ST_TESTE";"QT_VOTOS"',
  '1;"SP";71072;"F";"T";120',
  '2;"SP";71072;"F";"T";130'
)

# A file as eleicoesbr 0.1.0 cached it, with "F" saved as FALSE.
write_logical_votes <- function() {
  parquet <- cache_path("votes", 2022, "BR", ext = "parquet")
  sql <- sprintf(
    "COPY (SELECT 1 AS nr_turno, 71072 AS cd_municipio,
       false AS tp_abrangencia) TO '%s' (FORMAT parquet)",
    parquet
  )
  DBI::dbExecute(duckdb_con(), sql)
  return(parquet)
}

test_that("read_votes() keeps columns that hold only F or T as text", {
  local_cache()
  write_fixture_zip(fixture_flags, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_equal(votes$tp_abrangencia, c("F", "F"))
  expect_equal(votes$st_teste, c("T", "T"))
  expect_setequal(votes$qt_votos, c(120, 130))
})

test_that("a cached file with text saved as TRUE or FALSE is rebuilt", {
  local_cache()
  write_logical_votes()
  archive <- withr::local_tempfile(fileext = ".zip")
  file.rename(write_fixture_zip(fixture_flags, "votes", 2022, "BR"), archive)
  local_mocked_bindings(
    download_file = function(url, destfile, ...) file.copy(archive, destfile)
  )
  expect_message(votes <- read_votes(2022, uf = "BR"), "TRUE or FALSE")
  expect_equal(votes$tp_abrangencia, c("F", "F"))
  expect_no_message(again <- read_votes(2022, uf = "BR"))
  expect_equal(again, votes)
})

test_that("a file with text saved as TRUE or FALSE is not returned offline", {
  local_cache()
  write_logical_votes()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("could not resolve host")
  )
  for (attempt in 1:2) {
    expect_error(
      read_votes(2022, uf = "BR"),
      class = "eleicoesbr_error_download"
    )
  }
})

# In municipal years TSE puts the municipality code in SG_UE, padded with
# zeros in states with codes below 10000.
votes_with_ue <- function(codes) {
  header <- '"NR_TURNO";"SG_UF";"SG_UE";"CD_MUNICIPIO";"QT_VOTOS"'
  return(c(header, sprintf('1;"XX";"%s";%d;10', codes, as.integer(codes))))
}

# A file as eleicoesbr 0.1.0 cached it, with SG_UE saved as a number.
write_numeric_ue <- function() {
  parquet <- cache_path("votes", 2024, "SP", ext = "parquet")
  sql <- sprintf(
    "COPY (SELECT 1 AS nr_turno, 62430 AS sg_ue, 62430 AS cd_municipio)
     TO '%s' (FORMAT parquet)",
    parquet
  )
  DBI::dbExecute(duckdb_con(), sql)
  return(parquet)
}

test_that("read_votes() results from different states can be stacked", {
  local_cache()
  write_fixture_zip(votes_with_ue("01392"), "votes", 2024, "AC")
  write_fixture_zip(votes_with_ue("62430"), "votes", 2024, "SP")
  votes <- dplyr::bind_rows(read_votes(2024, "AC"), read_votes(2024, "SP"))
  expect_equal(votes$sg_ue, c("01392", "62430"))
})

test_that("read_votes() keeps leading zeros that first appear late in a file", {
  local_cache()
  # DuckDB guesses types from the first 20,480 rows.
  codes <- c(rep("98515", 50000), "02003")
  write_fixture_zip(votes_with_ue(codes), "votes", 2024, "AM")
  votes <- read_votes(2024, "AM")
  expect_setequal(votes$sg_ue, c("98515", "02003"))
})

test_that("a cached file with codes saved as numbers is rebuilt", {
  local_cache()
  write_numeric_ue()
  write_fixture_zip(votes_with_ue("62430"), "votes", 2024, "SP")
  expect_message(votes <- read_votes(2024, "SP"), "wrong type")
  expect_equal(votes$sg_ue, "62430")
  expect_no_message(again <- read_votes(2024, "SP"))
  expect_equal(again, votes)
})
