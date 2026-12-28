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
