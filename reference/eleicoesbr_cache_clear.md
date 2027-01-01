# Clear the eleicoesbr cache

Deletes the TSE archives, Parquet files and leftover partial downloads
that eleicoesbr saved in the cache folder. It keeps other files in the
folder. The next read downloads the data again.

## Usage

``` r
eleicoesbr_cache_clear()
```

## Value

The cache folder, invisibly.

## Details

Files are cached in `tools::R_user_dir("eleicoesbr", "cache")`. Set
`options(eleicoesbr.cache_dir = "<folder>")` to use another folder, such
as an external drive.

The cache keeps only Parquet copies. Read functions delete each TSE
archive (`.zip`) from the folder once its Parquet copy exists, including
archives you put there yourself, so keep your own copies elsewhere.

## Examples

``` r
# Use a temporary cache, so this keeps your own files
old <- options(eleicoesbr.cache_dir = file.path(tempdir(), "cache"))
eleicoesbr_cache_clear()
#> ✔ Removed 0 files from /tmp/Rtmp0OkzSX/cache.
options(old)
```
