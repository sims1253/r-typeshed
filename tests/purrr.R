#!/usr/bin/env Rscript
# Compare the bundled purrr inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "purrr"
version <- "1.3.0"

source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  include_lazydata = TRUE,
  check_partial = TRUE,
  check_formals = FALSE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE
)

# purrr::is_null re-exports rlang::is_null (primitive base::is.null), so its
# formal list is hand-curated rather than empty from formals().
stopifnot(identical(doc$functions[["is_null"]]$params, list(list(name = "x", required = TRUE))))

cat("purrr complete export inventory verified.\n")
