## Test environments

* Local: macOS (aarch64), R 4.5.1
* GitHub Actions: Ubuntu, R release and oldrel-1
* GitHub Actions: Windows, R release
* win-builder: Windows, R-devel (2026-12-27 r91164)

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.
* "Eleitoral" and "TSE" are spelled correctly. They are part of the court's name, Tribunal Superior Eleitoral, and its acronym.
* The check may report the ORCID URL as invalid (403 Forbidden). The URL is correct; ORCID appears to refuse automated requests.

## Internet and file use

* Examples and tests run offline, on small sample files. The calls in `\dontrun{}` download large files (24 MB to 580 MB) from the Brazilian electoral court.
* Downloads are cached in `tools::R_user_dir("eleicoesbr", "cache")`. Only the converted copy of each file is kept, and `eleicoesbr_cache_clear()` deletes them. Examples and tests use temporary folders instead.
