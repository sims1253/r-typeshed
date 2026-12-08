#!/usr/bin/env Rscript
# Compare the bundled carrier inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "carrier"
version <- "0.4.0"

if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}

doc <- jsonlite::read_json(file.path(root, "stubs", pkg, paste0(pkg, ".json")))
stopifnot(!isTRUE(doc$partial))

exports <- getNamespaceExports(pkg)
functions <- exports[vapply(exports, function(name) {
  is.function(getExportedValue(pkg, name))
}, logical(1))]
stopifnot(setequal(names(doc$functions), functions))
stopifnot(identical(setdiff(exports, functions), character(0)))
stopifnot(is.null(doc$datasets))

param_name <- function(p) if (is.character(p)) p else p$name
for (name in functions) {
  sig <- doc$functions[[name]]
  param_names <- vapply(sig$params, param_name, character(1))
  expected_params <- names(formals(getExportedValue(pkg, name)))
  stopifnot(identical(param_names, expected_params))
  # Exactly the formals without a default are declared required.
  required <- vapply(sig$params, function(p) is.list(p) && isTRUE(p$required), logical(1))
  no_default <- vapply(formals(getExportedValue(pkg, name)), function(f) {
    identical(f, quote(expr = ))
  }, logical(1))
  no_default[names(no_default) == "..."] <- FALSE
  stopifnot(identical(unname(required), unname(no_default)))
}

# Verify curated returns.
crate_ret <- doc$functions$crate$return
stopifnot(identical(crate_ret$mode, "function"), identical(crate_ret$length, "1"),
          identical(crate_ret$na, FALSE), identical(crate_ret$class, list("crate")))
is_crate_ret <- doc$functions$is_crate$return
stopifnot(identical(is_crate_ret$mode, "logical"), identical(is_crate_ret$length, "1"),
          identical(is_crate_ret$na, FALSE))

# Verify S3 methods match the installed NAMESPACE registrations.
s3_ns <- getNamespaceInfo(pkg, "S3methods")
expected_s3 <- paste0(s3_ns[, 1], ".", s3_ns[, 2])
declared_s3 <- vapply(doc$s3_methods, function(m) {
  paste0(m$generic, ".", m$class)
}, character(1))
stopifnot(setequal(declared_s3, expected_s3))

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
