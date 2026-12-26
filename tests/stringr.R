#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "stringr"
version <- "1.6.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

cat("stringr exports and formals verified.\n")
