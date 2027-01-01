# The help-page examples read these files, so each reader must work on them
# without a download.
local_sample_cache <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  sample <- system.file("extdata", package = "eleicoesbr")
  file.copy(list.files(sample, full.names = TRUE), dir)
  withr::local_options(eleicoesbr.cache_dir = dir, .local_envir = env)
  local_mocked_bindings(
    download_file = function(...) stop("The sample should not download."),
    .env = env
  )
  return(dir)
}

sample_munis <- c(3166600L, 3507209L)

test_that("vote and polling-place readers read the sample offline", {
  local_sample_cache()
  votes <- suppressMessages(read_votes(2022, uf = "BR"))
  zones <- suppressMessages(read_votes_zone(2022))
  places <- suppressMessages(read_polling_places(2022))

  expect_setequal(votes$code_muni, sample_munis)
  expect_setequal(zones$code_muni, sample_munis)
  expect_setequal(places$code_muni, sample_munis)
  expect_false(anyNA(places$lat))
})

test_that("the sample is read again from its Parquet copy", {
  local_sample_cache()
  first <- suppressMessages(read_polling_places(2022))
  expect_no_message(second <- read_polling_places(2022))
  expect_equal(second, first)
})

test_that("sample votes by section add up to sample votes by zone", {
  local_sample_cache()
  votes <- suppressMessages(read_votes(2022, uf = "BR", round = 2))
  zones <- suppressMessages(read_votes_zone(2022, round = 2))
  zones <- dplyr::filter(zones, ds_cargo == "Presidente")

  by_section <- dplyr::count(
    dplyr::filter(votes, nr_votavel %in% c(13, 22)),
    code_muni,
    number = nr_votavel,
    wt = qt_votos
  )
  by_zone <- dplyr::count(
    zones,
    code_muni,
    number = nr_candidato,
    wt = qt_votos_nominais
  )
  expect_equal(by_section, by_zone)
  # Serra da Saudade (13, 22), then Borá (13, 22)
  expect_equal(by_section$n, c(378, 441, 330, 460))
})

test_that("sample candidates match the sample votes by zone", {
  local_sample_cache()
  candidates <- suppressMessages(read_candidates(2022))
  zones <- suppressMessages(read_votes_zone(2022))

  expect_gt(nrow(zones), 0)
  # The key documented in ?read_candidates
  joined <- dplyr::inner_join(
    zones,
    candidates,
    by = c("cd_eleicao", "sg_ue", "sq_candidato", "nr_turno"),
    relationship = "many-to-one"
  )
  expect_equal(nrow(joined), nrow(zones))
  expect_equal(joined$nr_candidato.x, joined$nr_candidato.y)
})

test_that("the sample leaves out candidates' personal documents", {
  local_sample_cache()
  candidates <- suppressMessages(read_candidates(2022))
  expect_gt(nrow(candidates), 0)
  expect_true(all(candidates$nr_cpf_candidato == -4))
  expect_true(all(candidates$nr_titulo_eleitoral_candidato == -4))
  expect_true(all(candidates$ds_email == "NÃO DIVULGÁVEL"))
})
