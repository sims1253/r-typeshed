#!/usr/bin/env Rscript
# Compare the bundled covr inventory with the installed CRAN namespace (#139).
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "covr"
version <- "4.1.0"

source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  check_partial = TRUE,
  allow_structured_params = TRUE,
  check_opaque_functions = FALSE,
  check_opaque_datasets = FALSE,
  check_s3_methods = TRUE
)

# Verify formals after `...` are preserved on package_coverage().
pc_params <- extract_param_names(doc$functions$package_coverage$params)
stopifnot(identical(tail(pc_params, 3L), c("...", "allow_failures", "show_code_output")))
# package_coverage(combine_types = FALSE) returns class "coverages", so do not
# claim unconditional class "coverage".
stopifnot(is.null(doc$functions$package_coverage$return$class))

# Verify curated returns and exported value.
stopifnot(identical(
  doc$functions$in_covr$return,
  list(mode = "logical", length = "1", na = FALSE)
))
stopifnot(identical(
  doc$functions$percent_coverage$return,
  list(mode = "double", length = "1", na = TRUE)
))
for (df_fn in c("tally_coverage", "zero_coverage")) {
  ret <- doc$functions[[df_fn]]$return
  stopifnot(identical(ret$mode, "list"), identical(ret$class, list("data.frame")))
  stopifnot(is.null(ret$columns))
}

# Curated returns of the instrumentation API added in covr 4.1.0. Each
# formal without a default is forced by the body, so it is required.
ret_head <- function(name) doc$functions[[name]]$return[c("mode", "length", "na")]
stopifnot(identical(ret_head("base_r_exclusions"), list(mode = "list", length = "3", na = FALSE)))
stopifnot(identical(ret_head("instrument_base_r"), list(mode = "list", length = "4", na = FALSE)))
for (fn in c("instrument_packages", "local_instrumented_packages")) {
  stopifnot(identical(ret_head(fn), list(mode = "logical", length = "arg0", na = FALSE)))
}
stopifnot(identical(ret_head("uninstrument_base_r"), list(mode = "null", length = "0", na = FALSE)))
stopifnot(identical(doc$functions$uninstrument_packages$return, "arg0"))
verify_required_no_default(
  pkg, doc,
  c("base_r_code_coverage", "base_r_compiled_coverage", "instrument_base_r",
    "instrument_packages", "local_instrumented_packages", "trace_coverage",
    "uninstrument_base_r", "uninstrument_packages")
)

stopifnot(identical(
  doc$datasets$colorblind_palette,
  list(mode = "character", length = "3", na = FALSE)
))

# Runtime witnesses against live covr 4.1.0.
stopifnot(identical(typeof(covr::in_covr()), "logical"),
          identical(length(covr::in_covr()), 1L),
          !anyNA(covr::in_covr()))
stopifnot(identical(typeof(covr::colorblind_palette), "character"),
          identical(length(covr::colorblind_palette), 3L),
          !anyNA(covr::colorblind_palette))
empty_cov <- structure(list(), class = "coverage")
stopifnot(identical(typeof(covr::percent_coverage(empty_cov)), "double"),
          is.na(covr::percent_coverage(empty_cov)))

cov <- covr::code_coverage("f <- function(x) if (x > 0) 1 else 2", "f(1)")
stopifnot(inherits(cov, "coverage"))
pct <- covr::percent_coverage(cov)
stopifnot(identical(typeof(pct), "double"), identical(length(pct), 1L))
tally <- covr::tally_coverage(cov)
stopifnot(is.data.frame(tally))
zeros <- covr::zero_coverage(cov)
stopifnot(is.data.frame(zeros))
excl <- covr::base_r_exclusions()
stopifnot(is.list(excl), identical(names(excl), c("base", "methods", "stats")),
          all(vapply(excl, is.character, logical(1))))

cat("covr exports, datasets, formals, S3 methods, and runtime witnesses verified.\n")
