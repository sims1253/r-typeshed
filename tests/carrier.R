#!/usr/bin/env Rscript
# Compare the bundled carrier inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "carrier"
version <- "0.4.0"

source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  check_partial = TRUE,
  expect_no_datasets = TRUE,
  allow_structured_params = TRUE,
  check_opaque_functions = FALSE,
  check_required_no_default = TRUE,
  check_s3_methods = TRUE
)

# Verify curated returns.
crate_ret <- doc$functions$crate$return
stopifnot(identical(crate_ret$mode, "function"), identical(crate_ret$length, "1"),
          identical(crate_ret$na, FALSE), identical(crate_ret$class, list("crate")))
is_crate_ret <- doc$functions$is_crate$return
stopifnot(identical(is_crate_ret$mode, "logical"), identical(is_crate_ret$length, "1"),
          identical(is_crate_ret$na, FALSE))

# Runtime witnesses: every crate() input path returns a length-1 closure of
# class "crate", and print.crate() returns its argument invisibly.
na_rm <- TRUE
crates <- list(
  closure = carrier::crate(function(x) stats::var(x, na.rm = na_rm), na_rm = na_rm),
  formula = carrier::crate(~ stats::var(.x)),
  namespaced = carrier::crate(stats::var),
  primitive = carrier::crate(sum)
)
crates$existing <- carrier::crate(crates$closure)
for (fn in crates) {
  stopifnot(is.function(fn), identical(class(fn), "crate"), identical(length(fn), 1L))
  flag <- carrier::is_crate(fn)
  stopifnot(identical(flag, TRUE))
}
stopifnot(identical(carrier::is_crate(sum), FALSE))
stopifnot(identical(crates$closure(c(1, 2, NA)), 0.5))
stopifnot(identical(crates$primitive(1:3), 6L))
invisible(capture.output(printed <- withVisible(print(crates$formula))))
stopifnot(identical(printed$value, crates$formula), !printed$visible)
stopifnot(inherits(tryCatch(carrier::crate(), error = identity), "error"))

cat("carrier exports, formals, S3 methods, and runtime witnesses verified.\n")
