# Changelog

## eleicoesbr (development version)

### Breaking changes

- `cd_municipio` is now an integer in both readers. It was a number in
  [`read_votes()`](https://viniciusoike.github.io/eleicoesbr/reference/read_votes.md)
  and zero-padded text in
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md).
  Code that treats it as text breaks, such as a join between
  [`read_polling_places()`](https://viniciusoike.github.io/eleicoesbr/reference/read_polling_places.md)
  and polling places saved with 0.1.0. Convert the saved column first,
  with `as.integer(cd_municipio)`.

### Other changes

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
