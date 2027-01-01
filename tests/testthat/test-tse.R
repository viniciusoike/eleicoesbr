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

test_that("tse_parquet() deletes the zip once the Parquet file exists", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  tse_parquet("votes", 2022, "BR")
  expect_equal(list.files(dir), "votacao_secao_2022_BR.parquet")
})

test_that("deleting the archive takes the cache path literally", {
  dir <- local_cache()
  quirky <- file.path(dir, "cache[TSE]")
  sibling <- file.path(dir, "cacheT")
  dir.create(quirky)
  dir.create(sibling)
  # A glob would read "cache[TSE]" as "cacheT", "cacheS" or "cacheE".
  bystander <- file.path(sibling, "votacao_secao_2022_BR.zip")
  file.create(bystander)
  withr::local_options(eleicoesbr.cache_dir = quirky)
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  read_votes(2022, uf = "BR")
  expect_true(file.exists(bystander))
  expect_equal(list.files(quirky), "votacao_secao_2022_BR.parquet")
})

test_that("readers take the cache path literally", {
  root <- withr::local_tempdir()
  # Each name is a wildcard pattern or a Hive partition for DuckDB. The
  # sibling is what the pattern would match.
  folders <- c("cache[TSE]" = "cacheT", "[!a]b" = "cb", "ano=2022" = "outro")
  if (.Platform$OS.type != "windows") {
    folders <- c(folders, "dados*" = "dados1", "tse?" = "tse1")
  }
  sibling_votes <- sub(";(120|100|130|105|90|7);", ";999;", fixture_votes)
  for (i in seq_along(folders)) {
    cache <- file.path(root, names(folders)[[i]])
    sibling <- file.path(root, folders[[i]])
    dir.create(cache)
    dir.create(sibling)

    withr::local_options(eleicoesbr.cache_dir = sibling)
    write_fixture_zip(sibling_votes, "votes", 2022, "BR")
    expect_true(all(read_votes(2022, uf = "BR")$qt_votos == 999))

    withr::local_options(eleicoesbr.cache_dir = cache)
    write_fixture_zip(fixture_votes, "votes", 2022, "BR")
    converted <- read_votes(2022, uf = "BR")
    expect_equal(sum(converted$qt_votos), 552, info = cache)
    expect_false("ano" %in% names(converted))
    # And again, now from the cached Parquet file
    expect_equal(read_votes(2022, uf = "BR"), converted, info = cache)
  }
})

test_that("conversion takes the temporary folder literally", {
  local_cache()
  root <- withr::local_tempdir()
  extracted <- file.path(root, "tmp[TSE]")
  sibling <- file.path(root, "tmpT")
  dir.create(extracted)
  dir.create(sibling)
  other <- c("NR_TURNO;CD_MUNICIPIO", "1;71072")
  writeLines(other, file.path(sibling, "votacao_secao_2022_BR.csv"))
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  local_mocked_bindings(
    local_tempdir = function(...) extracted,
    .package = "withr"
  )
  expect_equal(nrow(read_votes(2022, uf = "BR")), 6)
})

test_that("tse_parquet() deletes an archive left next to its Parquet file", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  tse_parquet("votes", 2022, "BR")
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  tse_parquet("votes", 2022, "BR")
  expect_equal(list.files(dir), "votacao_secao_2022_BR.parquet")
})

test_that("a reader whose archive another reader converted gets that Parquet", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  convert <- csv_to_parquet
  local_mocked_bindings(
    csv_to_parquet = function(zip, parquet, ...) {
      # Another reader converts the archive, publishes it and deletes the zip
      # before this one gets to open it.
      convert(zip, cache_path("votes", 2022, "BR", ext = "parquet"), ...)
      file.remove(zip)
      stop("cannot open zip file")
    }
  )
  votes <- read_votes(2022, uf = "BR")
  expect_equal(nrow(votes), 6)
  expect_equal(list.files(dir), "votacao_secao_2022_BR.parquet")
})

test_that("a reader whose download fails gets a Parquet another reader published", {
  local_cache()
  zip <- write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  staged <- withr::local_tempfile(fileext = ".parquet")
  csv_to_parquet(zip, staged, "votacao_secao_2022_BR.csv")
  file.remove(zip)
  parquet <- cache_path("votes", 2022, "BR", ext = "parquet")
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      # Another reader publishes the Parquet file while this one is offline.
      file.copy(staged, parquet)
      stop("could not resolve host")
    }
  )
  votes <- read_votes(2022, uf = "BR")
  expect_equal(nrow(votes), 6)
})

test_that("an archive that cannot be deleted raises a warning", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  local_mocked_bindings(delete_file = function(path) invisible(FALSE))
  expect_warning(tse_parquet("votes", 2022, "BR"), "votacao_secao_2022_BR.zip")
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

test_that("a failed download raises a download error", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("HTTP status was '404'")
  )
  expect_error(
    read_votes(2028, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
})

test_that("an interrupted download leaves nothing in the cache", {
  dir <- local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      writeLines("half a zip", destfile)
      stop("connection reset")
    }
  )
  expect_error(read_votes(2022, uf = "SP"))
  expect_length(list.files(dir), 0)
})

test_that("a failed conversion leaves no Parquet file in the cache", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  local_mocked_bindings(
    csv_to_parquet = function(zip, parquet, csv) {
      writeLines("half a parquet", parquet)
      stop("disk full")
    }
  )
  expect_error(read_votes(2022, uf = "BR"))
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})

test_that("a truncated download that only warns is not cached", {
  dir <- local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      writeLines("half a zip", destfile)
      warning("downloaded length 10 != reported length 100")
      0L
    }
  )
  expect_error(
    read_votes(2022, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
  expect_length(list.files(dir), 0)
})

test_that("the download error reports the HTTP status", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      warning("cannot open URL: HTTP status was '404 Not Found'")
      stop("cannot open URL")
    }
  )
  expect_error(read_votes(2028, uf = "SP"), "404 Not Found")
})

test_that("a non-zip response is not cached, whatever the download method", {
  dir <- local_cache()
  page <- withr::local_tempfile(fileext = ".html")
  writeLines("<html>404 Not Found</html>", page)
  local_mocked_bindings(tse_url = function(...) paste0("file://", page))
  withr::local_options(download.file.method = "curl")
  expect_error(
    read_votes(2028, uf = "SP"),
    class = "eleicoesbr_error_download"
  )
  expect_length(list.files(dir), 0)
})

test_that("a test that forgets to mock the download fails offline", {
  dir <- local_cache()
  # Not the real address, in case the guard itself breaks
  local_mocked_bindings(tse_url = function(...) "https://tse.invalid/a.zip")
  expect_error(
    suppressMessages(read_votes(2028, uf = "SP")),
    "Tests must not download files"
  )
  expect_length(list.files(dir), 0)
})

test_that("a downloaded archive is converted and deleted", {
  # Build the archive in one cache folder and download it into another.
  local_cache()
  zip <- write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  zip <- normalizePath(zip, winslash = "/")
  root <- if (startsWith(zip, "/")) "file://" else "file:///"
  url <- paste0(root, utils::URLencode(zip))

  dir <- local_cache()
  local_mocked_bindings(tse_url = function(...) url)
  votes <- suppressMessages(read_votes(2022, uf = "BR"))
  expect_equal(nrow(votes), length(fixture_votes) - 1)
  expect_equal(list.files(dir), "votacao_secao_2022_BR.parquet")
})

test_that("an overlapping failed download does not spoil a finished one", {
  dir <- local_cache()
  zip <- write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  good <- withr::local_tempfile(fileext = ".zip")
  file.copy(zip, good)
  unlink(zip)
  calls <- 0
  local_mocked_bindings(
    download_file = function(url, destfile, ...) {
      calls <<- calls + 1
      if (calls == 1) {
        file.copy(good, destfile)
        # A second reader starts the same download and fails halfway.
        try(download_tse(url, zip), silent = TRUE)
      } else {
        writeLines("half a zip", destfile)
        stop("connection reset")
      }
      0L
    }
  )
  votes <- read_votes(2022, uf = "BR")
  expect_equal(nrow(votes), 6)
  expect_false(any(grepl("\\.part$", list.files(dir))))
})

test_that("a failed move into the cache raises a cache error", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  parquet <- cache_path("votes", 2022, "BR", ext = "parquet")
  convert <- csv_to_parquet
  local_mocked_bindings(
    csv_to_parquet = function(zip, parquet_part, csv) {
      convert(zip, parquet_part, csv)
      # Something else takes the final name in the meantime.
      dir.create(parquet)
      writeLines("x", file.path(parquet, "file"))
    }
  )
  expect_error(read_votes(2022, uf = "BR"), class = "eleicoesbr_error_cache")
  expect_false(any(grepl("\\.part$", list.files(dir))))
})

test_that("an archive whose CSV lacks the columns the reader needs is not cached", {
  dir <- local_cache()
  csvs <- list(
    consulta_cand_2022_BRASIL.csv = c('"FOO";"BAR"', '1;2')
  )
  write_fixture_archive(csvs, "candidates", 2022)
  expect_error(read_candidates(2022), class = "eleicoesbr_error_archive")
  expect_false(any(grepl("parquet", list.files(dir))))
})

test_that("readers validate year, round and lazy before touching the cache", {
  local_cache()
  local_mocked_bindings(
    download_file = function(url, destfile, ...) stop("no network in tests")
  )
  expect_error(read_votes(Inf, uf = "SP"), "year")
  expect_error(read_votes_zone(2022, round = list(2)), "round")
  expect_error(read_candidates(2022, lazy = 2), "lazy")
  expect_error(read_polling_places(2022, lazy = NA), "lazy")
})

test_that("archive errors say how to replace the cached archive", {
  local_cache()
  # No CSV with a known name
  write_fixture_archive(fixture_candidates[1], "candidates", 2022)
  expect_error(read_candidates(2022), "eleicoesbr_cache_clear")
  # Missing columns
  csvs <- list(votacao_candidato_munzona_2022_BRASIL.csv = c("A;B", "1;2"))
  write_fixture_archive(csvs, "votes_zone", 2022)
  expect_error(read_votes_zone(2022), "eleicoesbr_cache_clear")
})

test_that("the _BRASIL.csv union wins over <archive>.csv in any order", {
  union <- fixture_candidates["consulta_cand_2022_BRASIL.csv"]
  plain <- rlang::set_names(fixture_candidates[1], "consulta_cand_2022.csv")
  for (csvs in list(c(plain, union), c(union, plain))) {
    local_cache()
    write_fixture_archive(csvs, "candidates", 2022)
    expect_equal(nrow(read_candidates(2022)), 4)
  }
})

test_that("a by-state archive in the national layout reads its union", {
  local_cache()
  csvs <- list(
    votacao_secao_2022_BR_AC.csv = fixture_votes[1:2],
    votacao_secao_2022_BR_BRASIL.csv = fixture_votes
  )
  write_fixture_archive(csvs, "votes", 2022, "BR")
  expect_equal(nrow(read_votes(2022, uf = "BR")), 6)
})

test_that("a by-state archive without a CSV named after it raises an error", {
  dir <- local_cache()
  # Named after the year only, so this may not be the requested state.
  csvs <- list(
    votacao_secao_2022_AC.csv = fixture_votes[1:2],
    votacao_secao_2022_BRASIL.csv = fixture_votes
  )
  write_fixture_archive(csvs, "votes", 2022, "SP")
  expect_error(
    read_votes(2022, uf = "SP"),
    class = "eleicoesbr_error_archive"
  )
  expect_false(any(grepl("parquet", list.files(dir))))
})

test_that("repair_encoding() gives the same result for any chunk size", {
  # Latin-1 letters, UTF-8 letters and dashes, Windows-1252 quotes, and a byte
  # (81) that none of them uses, which is dropped. A lead byte ends the file.
  bytes <- c(
    c(charToRaw("S"), as.raw(0xc3), charToRaw("O;")),
    c(charToRaw("S"), as.raw(c(0xc3, 0x83)), charToRaw("O;")),
    c(charToRaw("1"), as.raw(c(0xc2, 0xba)), charToRaw(";1"), as.raw(0xba)),
    c(charToRaw(";A"), as.raw(0x96), charToRaw("B;D"), as.raw(0x92)),
    c(charToRaw("A;"), as.raw(c(0xe2, 0x80, 0x93)), charToRaw(";F")),
    c(as.raw(c(0xc1, 0x81)), charToRaw("T;"), as.raw(0xe2), charToRaw("M;")),
    as.raw(0xc3)
  )
  fixed <- "S\u00c3O;S\u00c3O;1\u00ba;1\u00ba;A\u2013B;D\u2019A;\u2013;F\u00c1T;\u00e2M;\u00c3"
  path <- withr::local_tempfile()
  for (chunk_size in c(1, 2, 3, 5, 100)) {
    writeBin(bytes, path)
    expect_true(repair_encoding(path, "any.zip", chunk_size))
    expect_equal(readBin(path, "raw", n = 100), charToRaw(fixed))
  }
})

test_that("repair_encoding() leaves a valid Latin-1 file alone", {
  bytes <- c(charToRaw("S"), as.raw(0xc3), charToRaw("O"))
  path <- withr::local_tempfile()
  writeBin(bytes, path)
  expect_false(repair_encoding(path, "any.zip"))
  expect_equal(readBin(path, "raw", n = 100), bytes)
})

test_that("a number column with text late in the file is read as text", {
  local_cache()
  # DuckDB guesses the type from the first 20,480 rows.
  csv <- c('"NR_TURNO";"NR_VOTAVEL";"NM_MUNICIPIO";"CD_MUNICIPIO"')
  csv <- c(csv, rep('1;"13";"S\u00c3O PAULO";71072', 30000))
  csv <- c(csv, '1;"95A";"S\u00c3O PAULO";71072')
  write_fixture_zip(csv, "votes", 2022, "BR")
  votes <- read_votes(2022, uf = "BR")
  expect_equal(unique(votes$nr_votavel), c("13", "95A"))
  expect_equal(nrow(votes), 30001)
  expect_equal(unique(votes$nm_municipio), "S\u00c3O PAULO")
})

# An archive of the 2008 candidates from the bytes of its CSV.
write_candidates_zip <- function(bytes) {
  tmp <- withr::local_tempdir()
  name <- "consulta_cand_2008_BRASIL.csv"
  writeBin(bytes, file.path(tmp, name))
  zip_path <- cache_path("candidates", 2008, ext = "zip")
  zip::zip(zip_path, name, root = tmp)
  return(zip_path)
}

test_that("a file with both an encoding and a column type problem is read", {
  local_cache()
  header <- '"NR_TURNO";"SG_UF";"SQ_CANDIDATO";"NR_CANDIDATO";"NM_UE"\n'
  quote_row <- c(
    charToRaw('1;"SP";2;13;"D'),
    as.raw(0x92),
    charToRaw('OESTE"\n')
  )
  csv <- c(charToRaw(header), rep(charToRaw('1;"SP";1;13;"A"\n'), 30000))
  csv <- c(csv, quote_row, charToRaw('1;"SP";3;"95A";"B"\n'))
  write_candidates_zip(csv)
  cands <- read_candidates(2008)
  expect_equal(nrow(cands), 30002)
  expect_equal(cands$nm_ue[cands$sq_candidato == 2], "D\u2019OESTE")
  expect_equal(cands$nr_candidato[cands$sq_candidato == 3], "95A")
})

test_that("lazy tables survive a change of working directory", {
  local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  withr::local_dir(dirname(cache_dir()))
  withr::local_options(eleicoesbr.cache_dir = basename(cache_dir()))
  new <- read_votes(2022, uf = "BR", lazy = TRUE)
  cached <- read_votes(2022, uf = "BR", lazy = TRUE)
  withr::local_dir(withr::local_tempdir())
  expect_equal(nrow(dplyr::collect(new)), 6)
  expect_equal(nrow(dplyr::collect(cached)), 6)
})

# Change the bytes of a file in place. `at` counts from 1.
overwrite_bytes <- function(path, at, bytes) {
  content <- readBin(path, "raw", n = file.size(path))
  content[at + seq_along(bytes) - 1] <- bytes
  writeBin(content, path)
  return(invisible(path))
}

test_that("an archive with one damaged byte is not read", {
  dir <- local_cache()
  # Stored without compression, a changed byte still gives a valid CSV of the
  # same size. Only the checksum in the archive tells them apart.
  tmp <- withr::local_tempdir()
  name <- "votacao_secao_2022_BR.csv"
  writeLines(
    iconv(fixture_votes, "UTF-8", "latin1"),
    file.path(tmp, name),
    useBytes = TRUE
  )
  zip <- cache_path("votes", 2022, "BR", ext = "zip")
  zip::zip(zip, name, root = tmp, compression_level = 0)
  content <- readBin(zip, "raw", n = file.size(zip))
  votes_at <- grepRaw("120;1015", content, fixed = TRUE)
  overwrite_bytes(zip, votes_at, charToRaw("9"))
  expect_error(
    read_votes(2022, uf = "BR"),
    "not fully extracted",
    class = "eleicoesbr_error_archive"
  )
  expect_equal(list.files(dir), basename(zip))
})

test_that("a CSV that was not fully extracted is not cached", {
  dir <- local_cache()
  zip <- write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  # The archive says the CSV is longer than what is in it. It has the size in
  # two places: 22 bytes into the entry (PK 03 04) and 24 bytes into the listing
  # (PK 01 02).
  content <- readBin(zip, "raw", n = file.size(zip))
  listing <- grepRaw(as.raw(c(0x50, 0x4b, 0x01, 0x02)), content, fixed = TRUE)
  overwrite_bytes(zip, 1 + 22, as.raw(c(0xff, 0xff)))
  overwrite_bytes(zip, listing + 24, as.raw(c(0xff, 0xff)))
  for (attempt in 1:2) {
    expect_no_warning(
      expect_error(
        read_votes(2022, uf = "BR"),
        "not fully extracted",
        class = "eleicoesbr_error_archive"
      )
    )
  }
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})

test_that("a CSV cut short without an error is not cached", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  # zip::unzip() says nothing when only the last few KB do not fit on the disk.
  extract <- zip::unzip
  local_mocked_bindings(
    unzip = function(zipfile, files, exdir) {
      extract(zipfile, files = files, exdir = exdir)
      path <- file.path(exdir, files)
      lines <- readLines(path, encoding = "latin1")
      writeLines(utils::head(lines, -1), path, useBytes = TRUE)
    },
    .package = "zip"
  )
  expect_error(
    read_votes(2022, uf = "BR"),
    "bytes were written",
    class = "eleicoesbr_error_archive"
  )
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})

test_that("damaged archives raise an archive error that says how to recover", {
  dir <- local_cache()
  zip <- write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  intact <- readBin(zip, "raw", n = file.size(zip))
  # Cut in half, so it does not open
  writeBin(intact[seq_len(length(intact) / 2)], zip)
  expect_error(read_votes(2022, uf = "BR"), class = "eleicoesbr_error_archive")
  expect_error(read_votes(2022, uf = "BR"), "eleicoesbr_cache_clear")
  # It opens, but the compressed data is damaged
  writeBin(intact, zip)
  overwrite_bytes(zip, 120, raw(60))
  expect_no_warning(
    expect_error(
      read_votes(2022, uf = "BR"),
      "not fully extracted",
      class = "eleicoesbr_error_archive"
    )
  )
  expect_error(read_votes(2022, uf = "BR"), "eleicoesbr_cache_clear")
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})

test_that("a damaged Parquet file raises a cache error and is kept", {
  dir <- local_cache()
  parquet <- cache_path("votes", 2022, "BR", ext = "parquet")
  writeLines("not a Parquet file {1}", parquet)
  expect_error(read_votes(2022, uf = "BR"), class = "eleicoesbr_error_cache")
  expect_error(read_votes(2022, uf = "BR"), "votacao_secao_2022_BR.parquet")
  expect_error(read_votes(2022, uf = "BR"), "eleicoesbr_cache_clear")
  expect_equal(list.files(dir), "votacao_secao_2022_BR.parquet")
})

# An archive of candidates with one UTF-8 letter per row, in a Latin-1 file.
mixed_header <- charToRaw('"NR_TURNO";"SG_UF";"SQ_CANDIDATO";"NM_UE"\n')
mixed_row <- charToRaw('1;"PB";1;"S')
mixed_row <- c(mixed_row, as.raw(c(0xc3, 0x83)), charToRaw('O"\n'))

write_mixed_zip <- function(rows) {
  return(write_candidates_zip(c(mixed_header, rep(mixed_row, rows))))
}

test_that("a repaired CSV that was not fully written is not cached", {
  dir <- local_cache()
  write_mixed_zip(rows = 10)
  rewrite <- write_utf8
  local_mocked_bindings(
    write_utf8 = function(from, to, chunk_size) {
      result <- rewrite(from, to, chunk_size)
      # The disk fills up at the end of the fifth row.
      written <- length(mixed_header) + 5 * length(mixed_row)
      writeBin(readBin(to, "raw", n = written), to)
      return(result)
    }
  )
  expect_error(read_candidates(2008), class = "eleicoesbr_error_archive")
  expect_equal(list.files(dir), "consulta_cand_2008.zip")
})

test_that("an encoding error is reported when the file cannot be repaired", {
  dir <- local_cache()
  write_mixed_zip(rows = 1)
  # Another program holds the CSV, so it cannot be replaced.
  local_mocked_bindings(replace_file = function(from, to) FALSE)
  expect_error(read_candidates(2008), "latin-1")
  expect_equal(list.files(dir), "consulta_cand_2008.zip")
})

test_that("a Parquet file that vanishes during the read is built again", {
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  read_votes(2022, uf = "BR")
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  local_mocked_bindings(
    outdated_problem = function(parquet, dataset) {
      # Another session clears the file before this one opens it.
      file.remove(parquet)
      stop("No files found that match the pattern")
    }
  )
  expect_equal(nrow(read_votes(2022, uf = "BR")), 6)
})

test_that("a temporary folder that cannot be written raises an archive error", {
  skip_on_os("windows") # Folder permissions do not stop writing there
  dir <- local_cache()
  write_fixture_zip(fixture_votes, "votes", 2022, "BR")
  tmp <- withr::local_tempdir()
  Sys.chmod(tmp, "555")
  withr::defer(Sys.chmod(tmp, "755"))
  skip_if(file.access(tmp, mode = 2) == 0, "running as root")
  local_mocked_bindings(local_tempdir = function(...) tmp, .package = "withr")
  expect_error(
    read_votes(2022, uf = "BR"),
    "not fully extracted",
    class = "eleicoesbr_error_archive"
  )
  expect_equal(list.files(dir), "votacao_secao_2022_BR.zip")
})
