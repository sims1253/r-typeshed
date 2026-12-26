#!/usr/bin/env Rscript
# Compare the bundled dplyr inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "dplyr"
version <- "1.2.1"

source(file.path(root, "tests", "helpers", "inventory.R"))
# #180: dplyr must remain partial=false (absent or FALSE) so library(dplyr)
# does not suppress RY010 across callers.
doc <- verify_package_inventory(
  root, pkg, version,
  include_lazydata = TRUE,
  check_partial = TRUE,
  check_formals = FALSE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE
)

# #180: set-operation re-exports and if_else must carry `...` so ry does not
# fall back to base set-ops without `...`.
for (fn in c("intersect", "union", "setdiff", "setequal", "symdiff")) {
  stopifnot(identical(extract_param_names(doc$functions[[fn]]$params), c("x", "y", "...")))
}
stopifnot("..." %in% extract_param_names(doc$functions[["if_else"]]$params))

cat("dplyr complete export/lazydata inventory and set-op re-exports verified.\n")
