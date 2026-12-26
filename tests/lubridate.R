#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "lubridate"
version <- "1.9.5"
source(file.path(root, "tests", "helpers", "inventory.R"))
# lubridate ships `lakers` as lazy data, public through :: without appearing
# in getNamespaceExports.
verify_package_inventory(root, pkg, version, include_lazydata = TRUE)

cat("lubridate exports, formals, and lazy dataset verified.\n")
