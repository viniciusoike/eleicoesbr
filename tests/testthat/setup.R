# Tests must run offline, and TSE archives can take hundreds of MB. Any test
# that reaches the real download fails, unless it reads a local `file://` URL or
# mocks `download_file()` itself.
download_local <- download_file

local_mocked_bindings(
  download_file = function(url, destfile) {
    if (!startsWith(url, "file://")) {
      stop("Tests must not download files: ", url, call. = FALSE)
    }
    return(download_local(url, destfile))
  },
  .env = teardown_env()
)
