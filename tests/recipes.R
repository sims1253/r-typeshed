#!/usr/bin/env Rscript
# Compare the bundled recipes inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "recipes"
version <- "1.4.0"

source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(
  root, pkg, version,
  include_lazydata = TRUE,
  check_partial = TRUE,
  check_formals = FALSE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE
)

cat("recipes complete export inventory verified.\n")
