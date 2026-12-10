test_that("municipios maps each TSE code to one IBGE code", {
  expect_false(anyDuplicated(municipios$code_muni) > 0)
  expect_false(anyDuplicated(municipios$code_muni_tse) > 0)
  expect_false(anyNA(municipios$code_muni))
  expect_false(anyNA(municipios$code_muni_tse))
})

test_that("municipios uses geobr column names and types", {
  expect_named(
    municipios,
    c(
      "code_muni",
      "name_muni",
      "code_state",
      "abbrev_state",
      "code_muni_tse",
      "name_muni_tse"
    )
  )
  expect_type(municipios$code_muni, "integer")
  expect_type(municipios$code_muni_tse, "integer")
  expect_true(all(nchar(municipios$code_muni) == 7))
  expect_length(unique(municipios$abbrev_state), 27)
})

test_that("municipios matches known codes", {
  sp <- municipios[municipios$code_muni_tse == 71072, ]
  expect_equal(sp$code_muni, 3550308L)
  expect_equal(sp$abbrev_state, "SP")
  expect_equal(sp$code_state, 35L)
})
