# Sample TSE archives for the examples ---------------------------------------
#
# Builds inst/extdata from the 2022 TSE archives. Each sample keeps the name,
# layout and original lines of its archive, cut to two small municipalities,
# Borá (SP) and Serra da Saudade (MG), and to president and governor.
# `read_polling_places()` rebuilds a file that covers one state, so the sample
# needs at least two.
#
# CPF and voter ID numbers of candidates are replaced by -4, TSE's code for
# undisclosed values.
#
# The archives take about 900 MB. To reuse copies already on disk, set the
# `eleicoesbr.sample_src` option to their folder.
#
# Run from the package root: source("data-raw/sample.R")

base_url <- "https://cdn.tse.jus.br/estatistica/sead/odsele"
src <- getOption("eleicoesbr.sample_src", tempfile("sample-src-"))
out <- here::here("inst", "extdata")
dir.create(src, showWarnings = FALSE, recursive = TRUE)
dir.create(out, showWarnings = FALSE, recursive = TRUE)

munis <- c("BORÁ", "SERRA DA SAUDADE")
offices <- c("Presidente", "Governador")
# SG_UE and NM_UE, next to each other in the candidate file
constituencies <- c('"SP";"SÃO PAULO"', '"MG";"MINAS GERAIS"')

con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))

# Helpers ---------------------------------------------------------------------

#' Get an archive, downloading it when `src` lacks it
fetch_archive <- function(folder, name) {
  zip <- file.path(src, paste0(name, ".zip"))
  if (!file.exists(zip)) {
    url <- paste0(base_url, "/", folder, "/", name, ".zip")
    withr::local_options(timeout = 3600)
    utils::download.file(url, zip, mode = "wb", quiet = TRUE)
  }
  return(zip)
}

#' SQL condition for lines holding any of the texts
line_has <- function(texts) {
  quoted <- DBI::dbQuoteString(con, texts)
  condition <- paste0("contains(line, ", quoted, ")", collapse = " OR ")
  return(paste0("(", condition, ")"))
}

#' Read the header and the lines of a CSV that meet a SQL condition, unparsed
read_lines_where <- function(zip, csv, condition) {
  dir <- withr::local_tempdir()
  utils::unzip(zip, files = csv, exdir = dir)
  path <- DBI::dbQuoteString(con, file.path(dir, csv))
  source <- paste0(
    "read_csv(",
    path,
    ", columns = {'line': 'VARCHAR'}, delim = '\x1f', quote = '',",
    " escape = '', header = false, auto_detect = false,",
    " encoding = 'latin-1')"
  )
  sql <- paste(
    "SELECT line FROM",
    source,
    "WHERE line LIKE '\"DT_GERACAO\"%' OR",
    condition
  )
  return(DBI::dbGetQuery(con, sql)$line)
}

parse_lines <- function(lines) {
  dat <- utils::read.csv2(
    text = lines,
    colClasses = "character",
    na.strings = character()
  )
  return(dat)
}

#' Replace the values of some columns with TSE's code for undisclosed values
mask_columns <- function(lines, columns) {
  values <- unique(unlist(parse_lines(lines)[columns]))
  for (value in setdiff(values, "-4")) {
    lines <- gsub(paste0('"', value, '"'), '"-4"', lines, fixed = TRUE)
  }
  return(lines)
}

#' Write lines as the only CSV of an archive in inst/extdata
write_archive <- function(lines, name, csv) {
  dir <- withr::local_tempdir()
  file <- file(file.path(dir, csv), open = "w", encoding = "latin1")
  writeLines(lines, file)
  close(file)
  zip <- file.path(out, paste0(name, ".zip"))
  unlink(zip)
  withr::with_dir(dir, utils::zip(zip, csv, flags = "-9Xq"))
  return(zip)
}

# Votes by section ------------------------------------------------------------

in_munis <- line_has(paste0('"', munis, '"'))

votes <- read_lines_where(
  fetch_archive("votacao_secao", "votacao_secao_2022_BR"),
  "votacao_secao_2022_BR.csv",
  in_munis
)
write_archive(votes, "votacao_secao_2022_BR", "votacao_secao_2022_BR.csv")

# Votes by zone ---------------------------------------------------------------

votes_zone <- read_lines_where(
  fetch_archive(
    "votacao_candidato_munzona",
    "votacao_candidato_munzona_2022"
  ),
  "votacao_candidato_munzona_2022_BRASIL.csv",
  paste(in_munis, "AND", line_has(paste0('"', offices, '"')))
)
write_archive(
  votes_zone,
  "votacao_candidato_munzona_2022",
  "votacao_candidato_munzona_2022_BRASIL.csv"
)

# Polling places --------------------------------------------------------------

places <- read_lines_where(
  fetch_archive("eleitorado_locais_votacao", "eleitorado_local_votacao_2022"),
  "eleitorado_local_votacao_2022.csv",
  in_munis
)
write_archive(
  places,
  "eleitorado_local_votacao_2022",
  "eleitorado_local_votacao_2022.csv"
)

# Candidates ------------------------------------------------------------------

documents <- c("NR_CPF_CANDIDATO", "NR_TITULO_ELEITORAL_CANDIDATO")

candidates <- read_lines_where(
  fetch_archive("consulta_cand", "consulta_cand_2022"),
  "consulta_cand_2022_BRASIL.csv",
  paste0(
    line_has('"PRESIDENTE"'),
    " OR (",
    line_has('"GOVERNADOR"'),
    " AND ",
    line_has(constituencies),
    ")"
  )
)
candidates <- mask_columns(candidates, documents)
write_archive(
  candidates,
  "consulta_cand_2022",
  "consulta_cand_2022_BRASIL.csv"
)

# Check -----------------------------------------------------------------------

checked <- parse_lines(candidates)
checks <- c(
  "Every sample has rows" = all(
    lengths(list(votes, votes_zone, places, candidates)) > 1
  ),
  "Candidate documents are masked" = all(checked[documents] == "-4"),
  "Candidate emails are undisclosed" = all(
    checked$DS_EMAIL == "NÃO DIVULGÁVEL"
  ),
  "Both municipalities are in the votes" = setequal(
    parse_lines(votes)$NM_MUNICIPIO,
    munis
  )
)
DBI::dbDisconnect(con)

if (!all(checks)) {
  cli::cli_abort(c(
    "The sample failed some checks.",
    rlang::set_names(names(checks)[!checks], "x")
  ))
}

size <- sum(file.size(list.files(out, full.names = TRUE)))
cli::cli_inform(c("v" = "Sample archives take {round(size / 1024)} KB."))
