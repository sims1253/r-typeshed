#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "jsonlite"
version <- "2.1.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# Serialization round-trips are pure string checks; toJSON/minify return
# class-"json" strings, so compare the underlying character data.
stopifnot(identical(as.character(jsonlite::minify('{ "a" : 1 }')), '{"a":1}'))
stopifnot(identical(as.character(jsonlite::toJSON(1:2)), "[1,2]"))
stopifnot(identical(class(jsonlite::toJSON(list(a = 1), auto_unbox = TRUE)), "json"))

cat("jsonlite exports, formals, and serialization behavior verified.\n")
