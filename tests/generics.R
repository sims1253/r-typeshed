#!/usr/bin/env Rscript
# Compare the bundled generics inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "generics"
version <- "0.1.4"

source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  include_lazydata = TRUE,
  check_partial = TRUE,
  check_formals = FALSE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE
)

for (fn in c("intersect", "union", "setdiff", "setequal")) {
  stopifnot(identical(extract_param_names(doc$functions[[fn]]$params), c("x", "y", "...")))
}

cat("generics complete export inventory and set-op generics verified.\n")
