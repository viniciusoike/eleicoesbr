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
