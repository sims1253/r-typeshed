#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "curl"
version <- "8.3.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(root, pkg, version, curated = "curl_ready")
# R_curl_ready returns Rf_ScalarLogical(is_ready(req)).
stopifnot(
  identical(formals(curl::curl_ready), as.pairlist(alist(con = ))),
  identical(doc$functions$curl_ready$params, list(list(name = "con", required = TRUE))),
  identical(doc$functions$curl_ready$return, list(mode = "logical", length = "1", na = FALSE))
)

# URL parsing, escaping, handle construction, and the option catalog are
# purely local: none of these spot-checks opens a connection, so the
# oracle stays offline. (The deprecated `parse_url` spelling is no longer
# exported; `curl_parse_url` is the 8.0.0 name.)
url <- curl::curl_parse_url("https://user@example.com:8443/a?b=1#frag")
stopifnot(is.list(url), identical(names(url), c(
  "url", "scheme", "host", "port", "path", "fragment", "user", "params")))
stopifnot(
  identical(url$scheme, "https"),
  identical(url$host, "example.com"),
  identical(url$port, "8443"),
  identical(url$path, "/a"),
  identical(url$user, "user"),
  identical(url$fragment, "frag"))
stopifnot(identical(curl::curl_escape("a b"), "a%20b"))
stopifnot(identical(curl::curl_unescape("a%20b"), "a b"))
handle <- curl::new_handle()
stopifnot(inherits(handle, "curl_handle"))
options <- curl::curl_options()
stopifnot(is.integer(options), length(options) > 0L, !is.null(names(options)))
libcurl <- curl::curl_version()
stopifnot(is.list(libcurl), is.character(libcurl$version), nzchar(libcurl$version))
stopifnot(identical(curl::CURLAUTH_BASIC, 1L))
stopifnot(identical(curl::CURL_HTTP_VERSION_NONE, 0L))

cat("curl exports, formals, and offline URL behavior verified.\n")
