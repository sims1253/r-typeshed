#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "glue"
version <- "1.8.1"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# Interpolation evaluates inline expressions, collapses with a separator,
# and evaluates against a data environment.
stopifnot(glue::glue("a{1+1}") == "a2")
stopifnot(glue::glue_collapse(c("a", "b"), "-") == "a-b")
stopifnot(glue::glue_data(list(x = 1), "{x}") == "1")

cat("glue exports, formals, and interpolation behavior verified.\n")
