# Changelog

## eleicoesbr 0.2.0

### Breaking changes

- `cd_municipio` is now an integer in both readers. It was a number in
  [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  and zero-padded text in
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md).
  Code that treats it as text breaks, such as a join between
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md)
  and polling places saved with 0.1.0. Convert the saved column first,
  with `as.integer(cd_municipio)`.
- eleicoesbr now requires R 4.2.0 or later, the oldest version duckdb
  supports.

### Other changes

- Added
  [`read_candidates()`](https://viniciusoike.github.io/eleicoesbr/reference/read_candidates.md)
  to read TSE candidate data, from 1994 on.
- Added
  [`read_votes_zone()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes_zone.md)
  to read results by municipality and electoral zone, from 1994 on.
- Added `municipios`, TSE’s official table matching TSE and IBGE
  municipality codes, with geobr column names.
- [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  and
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md)
  now return `code_muni`, the IBGE municipality code, after
  `cd_municipio`, and filter by IBGE code with the new `code_muni`
  argument.
- `code_muni_tse` now rejects empty vectors and numbers too large to be
  a code.
- The cache keeps only the Parquet copy of each file and deletes the TSE
  archive once the conversion succeeds. This includes archives you put
  in the cache folder yourself, so keep your own copies elsewhere.
- `read_polling_places(2026)` now returns every state. TSE changed the
  layout of this archive, and 0.1.0 read only its first state. A 2026
  file cached by 0.1.0 is detected and built again on the next read.
- [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  now returns `tp_abrangencia` in the presidential file as text. It
  returned `FALSE` for every row, because TSE fills the column with
  `"F"` (federal). Files cached with this error are detected and built
  again on the next read.
- `read_polling_places(2026)` now returns coordinates. TSE writes them
  with a decimal comma in 2026, and 0.1.0 returned `NA` for all of them.
  `nr_latitude` and `nr_longitude` are now numbers in every year.
- `sg_ue` in
  [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  is now always text, so results from different states and years can be
  stacked. It was a number in files where no code starts with zero.
  Files cached with the wrong type are built again on the next read.
- A file that is damaged, or only partly extracted because the disk is
  full, now raises an error. 0.1.0 could cache the wrong or partial data
  and return it from then on.
- A column with numbers in its first rows and text further down is now
  read as text. Before, the file could not be read.
- `round` now accepts a named value, such as `c(runoff = 2)`.
- Lazy tables from a cache folder set as a relative path now work after
  the working directory changes.
- Errors about damaged files in the cache now name the file and say how
  to replace it.
- A cache folder whose name has wildcards, such as `cache[TSE]`, no
  longer reads files from another folder that matches them.
- Examples now run offline, on a small sample of the 2022 TSE files.
- [`eleicoesbr_cache_clear()`](https://viniciusoike.github.io/eleicoesbr/reference/eleicoesbr_cache_clear.md)
  now counts only the files it deleted, and warns about the ones it
  could not delete.

## eleicoesbr 0.1.0

- Added
  [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  to download and query TSE election results by electoral section, from
  2008 on.
- Added
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md)
  to read polling places with their coordinates, from 2010 on.
- Added
  [`eleicoesbr_cache_clear()`](https://viniciusoike.github.io/eleicoesbr/reference/eleicoesbr_cache_clear.md)
  to delete the local cache of TSE archives and Parquet files.
