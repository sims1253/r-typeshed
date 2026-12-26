#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "httr"
version <- "1.4.9"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# R6 generators are exported objects; their $new members construct tokens.
stopifnot(is.environment(httr::Token), is.function(httr::Token$new))
stopifnot(is.environment(httr::Token2.0), is.function(httr::Token2.0$new))

# URL parsing, modification, and status mapping are pure computations.
url <- httr::parse_url("http://example.com/path?a=1")
stopifnot(identical(class(url), "url"))
stopifnot(identical(url$scheme, "http"), identical(url$hostname, "example.com"))
stopifnot(identical(url$path, "path"), identical(url$port, NULL))
stopifnot(identical(url$query, list(a = "1")))
stopifnot(identical(httr::modify_url("http://example.com/path", path = "x"),
                    "http://example.com/x"))
stopifnot(identical(httr::http_status(200L)$category, "Success"))
stopifnot(identical(httr::http_status(404L)$category, "Client error"))

cat("httr exports, formals, and URL helpers verified.\n")
