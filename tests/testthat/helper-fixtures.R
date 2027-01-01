# Fail on any download, unless it reads a local `file://` URL. setup.R calls
# this for the whole run. local_cache() calls it again because setup.R does not
# run when a single test is sent to the console.
download_local <- download_file

local_offline <- function(env = parent.frame()) {
  local_mocked_bindings(
    download_file = function(url, destfile) {
      if (!startsWith(url, "file://")) {
        stop("Tests must not download files: ", url, call. = FALSE)
      }
      return(download_local(url, destfile))
    },
    .env = env
  )
}

# Point the cache at a temporary folder for the duration of a test.
local_cache <- function(env = parent.frame()) {
  dir <- withr::local_tempdir(.local_envir = env)
  withr::local_options(eleicoesbr.cache_dir = dir, .local_envir = env)
  local_offline(env)
  return(dir)
}

# Write each element of `csvs` (named by file) as a Latin-1,
# semicolon-separated CSV inside one zip, the way TSE ships its files, and
# place the zip where the cache expects the download. Files go into the zip
# in the order given.
write_fixture_archive <- function(csvs, dataset, year, uf = NULL) {
  zip_path <- cache_path(dataset, year, uf, ext = "zip")
  tmp <- withr::local_tempdir()
  for (name in names(csvs)) {
    con <- file(file.path(tmp, name), open = "w", encoding = "latin1")
    writeLines(csvs[[name]], con)
    close(con)
  }
  withr::with_dir(tmp, utils::zip(zip_path, names(csvs), flags = "-q"))
  return(zip_path)
}

# A zip holding one CSV named after the archive.
write_fixture_zip <- function(lines, dataset, year, uf = NULL) {
  zip_path <- cache_path(dataset, year, uf, ext = "zip")
  csv_name <- sub("\\.zip$", ".csv", basename(zip_path))
  csvs <- rlang::set_names(list(lines), csv_name)
  return(write_fixture_archive(csvs, dataset, year, uf))
}

fixture_votes <- c(
  paste0(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"CD_MUNICIPIO";"NM_MUNICIPIO";',
    '"NR_ZONA";"NR_SECAO";"CD_CARGO";"DS_CARGO";"NR_VOTAVEL";',
    '"NM_VOTAVEL";"QT_VOTOS";"NR_LOCAL_VOTACAO"'
  ),
  '2022;1;"SP";71072;"SÃO PAULO";1;10;1;"Presidente";13;"LULA";120;1015',
  '2022;1;"SP";71072;"SÃO PAULO";1;10;1;"Presidente";22;"BOLSONARO";100;1015',
  '2022;2;"SP";71072;"SÃO PAULO";1;10;1;"Presidente";13;"LULA";130;1015',
  '2022;2;"SP";71072;"SÃO PAULO";1;10;1;"Presidente";22;"BOLSONARO";105;1015',
  '2022;2;"RJ";60011;"RIO DE JANEIRO";4;20;1;"Presidente";13;"LULA";90;1031',
  '2022;2;"ZZ";29173;"KATMANDU";1;3001;1;"Presidente";13;"LULA";7;1601'
)

fixture_places <- c(
  paste0(
    '"AA_ELEICAO";"NR_TURNO";"SG_UF";"CD_MUNICIPIO";"NM_MUNICIPIO";',
    '"NR_ZONA";"NR_SECAO";"NR_LOCAL_VOTACAO";"NM_LOCAL_VOTACAO";',
    '"NR_LATITUDE";"NR_LONGITUDE";"QT_ELEITOR_SECAO"'
  ),
  '2022;1;"SP";"71072";"SÃO PAULO";1;10;1015;"COLÉGIO A";"-23.56";"-46.65";300',
  '2022;2;"SP";"71072";"SÃO PAULO";1;10;1015;"COLÉGIO A";"-23.56";"-46.65";300',
  '2022;2;"SP";"71072";"SÃO PAULO";1;11;1016;"PRESÍDIO B";"-1";"-1";40',
  '2022;2;"AC";"01120";"ACRELÂNDIA";8;8;1015;"ESCOLA C";"-9.82";"-66.88";201',
  '2022;2;"ZZ";"29173";"KATMANDU";1;3001;1601;"EMBAIXADA D";"27.72";"85.33";50'
)

# National archives ship one CSV per state, one for president (_BR) and
# their union (_BRASIL). The state file comes first so a reader that takes
# the first CSV gets the wrong one.
fixture_candidates <- list(
  consulta_cand_2022_AC.csv = c(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"SG_UE";"DS_CARGO";"SQ_CANDIDATO";"NM_URNA_CANDIDATO";"SG_PARTIDO";"DS_SIT_TOT_TURNO"',
    '2022;1;"AC";"AC";"Senador";10001;"STATE FILE ONLY";"PT";"NÃO ELEITO"'
  ),
  consulta_cand_2022_BRASIL.csv = c(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"SG_UE";"DS_CARGO";"SQ_CANDIDATO";"NM_URNA_CANDIDATO";"SG_PARTIDO";"DS_SIT_TOT_TURNO"',
    '2022;1;"BR";"BR";"Presidente";1;"LULA";"PT";"2º TURNO"',
    '2022;2;"BR";"BR";"Presidente";1;"LULA";"PT";"ELEITO"',
    '2022;1;"SP";"SP";"Governador";2;"TARCÍSIO";"REPUBLICANOS";"2º TURNO"',
    '2022;1;"AC";"AC";"Senador";10001;"ALAN";"PP";"ELEITO"'
  ),
  consulta_cand_2022_BR.csv = c(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"SG_UE";"DS_CARGO";"SQ_CANDIDATO";"NM_URNA_CANDIDATO";"SG_PARTIDO";"DS_SIT_TOT_TURNO"',
    '2022;1;"BR";"BR";"Presidente";1;"LULA";"PT";"2º TURNO"'
  )
)

fixture_votes_zone <- list(
  votacao_candidato_munzona_2022_SP.csv = c(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"CD_MUNICIPIO";"NM_MUNICIPIO";"NR_ZONA";"DS_CARGO";"SQ_CANDIDATO";"NM_URNA_CANDIDATO";"QT_VOTOS_NOMINAIS"',
    '2022;2;"SP";71072;"SÃO PAULO";1;"Presidente";1;"STATE FILE ONLY";999'
  ),
  votacao_candidato_munzona_2022_BRASIL.csv = c(
    '"ANO_ELEICAO";"NR_TURNO";"SG_UF";"CD_MUNICIPIO";"NM_MUNICIPIO";"NR_ZONA";"DS_CARGO";"SQ_CANDIDATO";"NM_URNA_CANDIDATO";"QT_VOTOS_NOMINAIS"',
    '2022;1;"SP";71072;"SÃO PAULO";1;"Presidente";1;"LULA";1000',
    '2022;2;"SP";71072;"SÃO PAULO";1;"Presidente";1;"LULA";1100',
    '2022;2;"SP";71072;"SÃO PAULO";2;"Presidente";1;"LULA";900',
    '2022;2;"RJ";60011;"RIO DE JANEIRO";4;"Presidente";1;"LULA";800',
    '2022;2;"ZZ";29173;"KATMANDU";1;"Presidente";1;"LULA";7'
  )
)
