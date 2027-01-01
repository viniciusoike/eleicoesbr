test_that("read_candidates() reads the national file, not a state file", {
  local_cache()
  write_fixture_archive(fixture_candidates, "candidates", 2022)
  cands <- read_candidates(2022)
  expect_s3_class(cands, "tbl_df")
  expect_equal(nrow(cands), 4)
  expect_false("STATE FILE ONLY" %in% cands$nm_urna_candidato)
  expect_true("TARCÍSIO" %in% cands$nm_urna_candidato)
})

test_that("read_candidates() filters by state, with BR for president", {
  local_cache()
  write_fixture_archive(fixture_candidates, "candidates", 2022)
  expect_equal(read_candidates(2022, uf = "AC")$nm_urna_candidato, "ALAN")
  expect_equal(nrow(read_candidates(2022, uf = "BR")), 2)
})

test_that("read_candidates(lazy = TRUE) returns a lazy table", {
  local_cache()
  write_fixture_archive(fixture_candidates, "candidates", 2022)
  cands <- read_candidates(2022, lazy = TRUE)
  expect_s3_class(cands, "tbl_lazy")
})

test_that("read_candidates() validates its arguments", {
  expect_error(read_candidates(1992), "1994")
  expect_error(read_candidates(2022, uf = "XX"), "uf")
  expect_error(read_candidates(2024, uf = "BR"), "general elections")
})

test_that("a national archive without the expected CSV raises an archive error", {
  local_cache()
  write_fixture_archive(fixture_candidates[1], "candidates", 2022)
  expect_error(read_candidates(2022), class = "eleicoesbr_error_archive")
})

test_that("candidates join to zone votes on sq_candidato and nr_turno", {
  local_cache()
  write_fixture_archive(fixture_candidates, "candidates", 2022)
  write_fixture_archive(fixture_votes_zone, "votes_zone", 2022)
  cands <- dplyr::select(
    read_candidates(2022, uf = "BR"),
    "sq_candidato",
    "nr_turno",
    "ds_sit_tot_turno"
  )
  votes <- read_votes_zone(2022, round = 2)
  joined <- dplyr::left_join(
    votes,
    cands,
    by = c("sq_candidato", "nr_turno"),
    relationship = "many-to-one"
  )
  expect_equal(sum(joined$qt_votos_nominais), sum(votes$qt_votos_nominais))
  expect_true(all(joined$ds_sit_tot_turno == "ELEITO"))
})

test_that("read_candidates() returns document numbers as text in every year", {
  local_cache()
  # TSE hides the CPF with -4 in some years and keeps its zeros in others.
  header <- paste0(
    '"NR_TURNO";"SG_UF";"SQ_CANDIDATO";"NR_CPF_CANDIDATO";',
    '"NR_TITULO_ELEITORAL_CANDIDATO"'
  )
  write_fixture_zip(
    c(header, '1;"SP";1;"00000000191";"000000000191"'),
    "candidates",
    2022
  )
  write_fixture_zip(c(header, '1;"SP";2;"-4";"-4"'), "candidates", 2024)
  cands <- dplyr::bind_rows(read_candidates(2022), read_candidates(2024))
  expect_equal(cands$nr_cpf_candidato, c("00000000191", "-4"))
  expect_equal(cands$nr_titulo_eleitoral_candidato, c("000000000191", "-4"))
})

test_that("read_candidates() returns birth dates as dates in every year", {
  local_cache()
  header <- '"NR_TURNO";"SG_UF";"SQ_CANDIDATO";"DT_NASCIMENTO"'
  # Early files hold dates that do not exist, and -1 for missing ones.
  # Some dates have stray spaces.
  early <- c(
    '1;"SP";1;"27/10/1945"',
    '1;"SP";2;"29/02/1961"',
    '1;"SP";3;"-1"',
    '1;"SP";5;"27/4 /1940"'
  )
  write_fixture_zip(c(header, early), "candidates", 2002)
  write_fixture_zip(c(header, '1;"SP";4;"19/06/1975"'), "candidates", 2022)
  cands <- dplyr::bind_rows(read_candidates(2002), read_candidates(2022))
  cands <- dplyr::arrange(cands, .data$sq_candidato)
  expect_equal(
    cands$dt_nascimento,
    as.Date(c("1945-10-27", NA, NA, "1975-06-19", "1940-04-27"))
  )
})

test_that("read_candidates() reads Latin-1 files with some UTF-8 text", {
  local_cache()
  # Two birthplaces of the 2008 and 2016 files, which are Latin-1 otherwise.
  # The third has a stray control character, as one name in 2016.
  csv <- c(
    charToRaw('"NR_TURNO";"SG_UF";"SQ_CANDIDATO";"NM_MUNICIPIO_NASCIMENTO"\n'),
    c(
      charToRaw('1;"PB";1;"S'),
      as.raw(c(0xc3, 0x83)),
      charToRaw('O MAMEDE"\n')
    ),
    c(charToRaw('1;"SP";2;"S'), as.raw(0xc3), charToRaw('O PAULO"\n')),
    c(charToRaw('1;"RJ";3;"F'), as.raw(c(0xc1, 0x81)), charToRaw('TIMA"\n')),
    c(charToRaw('1;"SP";4;"Avar'), as.raw(c(0xc3, 0xa9)), charToRaw('"\n')),
    c(charToRaw('1;"SP";5;"D'), as.raw(0x92), charToRaw('OESTE"\n'))
  )
  tmp <- withr::local_tempdir()
  name <- "consulta_cand_2008_BRASIL.csv"
  writeBin(csv, file.path(tmp, name))
  zip_path <- cache_path("candidates", 2008, ext = "zip")
  zip::zip(zip_path, name, root = tmp)
  cands <- dplyr::arrange(read_candidates(2008), .data$sq_candidato)
  expect_equal(
    cands$nm_municipio_nascimento,
    c("SÃO MAMEDE", "SÃO PAULO", "FÁTIMA", "Avaré", "D\u2019OESTE")
  )
})

test_that("read_candidates() accepts a named uf", {
  local_cache()
  write_fixture_archive(fixture_candidates, "candidates", 2022)
  expect_equal(
    read_candidates(2022, uf = c(state = "SP")),
    read_candidates(2022, uf = "SP")
  )
})
