#!/usr/bin/env Rscript
# Compare the bundled R6 inventory with the installed CRAN namespace (#148).
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "R6"
version <- "2.6.1"

source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  check_partial = TRUE,
  expect_no_datasets = TRUE,
  allow_structured_params = TRUE,
  check_opaque_functions = FALSE,
  check_s3_methods = TRUE
)

# Preserve curated injects on R6Class.
stopifnot(length(doc$functions$R6Class$injects) == 1L)
stopifnot(identical(
  unlist(doc$functions$R6Class$injects[[1]]$names),
  c("self", "private", "super")
))

# Pin predicate return contracts.
logical_scalar <- list(mode = "logical", length = "1", na = FALSE)
stopifnot(identical(doc$functions$is.R6$return, logical_scalar))
stopifnot(identical(doc$functions$is.R6Class$return, logical_scalar))

# Live-R witnesses for is.R6 and is.R6Class.
Thing <- R6::R6Class("Thing", public = list(run = function() 1))
inst <- Thing$new()
for (x in list(NULL, NA, 1L, "a", list(), Thing, inst)) {
  r1 <- R6::is.R6(x)
  r2 <- R6::is.R6Class(x)
  stopifnot(is.logical(r1), length(r1) == 1L, !is.na(r1))
  stopifnot(is.logical(r2), length(r2) == 1L, !is.na(r2))
}
stopifnot(R6::is.R6Class(Thing), !R6::is.R6(Thing))
stopifnot(R6::is.R6(inst), !R6::is.R6Class(inst))

cat("R6 2.6.1 exports, formals, S3 methods, injects, and predicates verified.\n")
