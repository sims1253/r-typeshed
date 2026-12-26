#!/usr/bin/env Rscript
# Compare the bundled tidyr inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "tidyr"
version <- "1.3.2"

source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(
  root, pkg, version,
  include_lazydata = TRUE,
  check_partial = TRUE,
  check_formals = FALSE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE
)

cat("tidyr complete export and lazydata inventory verified.\n")
