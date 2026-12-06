#!/usr/bin/env Rscript
# Compare the bundled inventory and curated contracts with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
source(file.path(root, "scripts", "param_optionality.R"))
pkg <- "lifecycle"
version <- "1.0.5"
opaque <- list(mode = "opaque", length = "unknown", na = TRUE)
null_ret <- list(mode = "null", length = "0", na = FALSE)

# The upstream-drift CI job sets RT_TYPESHED_DRIFT so its probes reach the
# behavioral export/formal checks even when CRAN has moved past this
# recorded reference version; the required generators job never sets it.
if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}
doc <- jsonlite::read_json(file.path(root, "stubs", pkg, paste0(pkg, ".json")))
exports <- getNamespaceExports(pkg)
functions <- exports[vapply(exports, function(name) {
  is.function(getExportedValue(pkg, name))
}, logical(1))]
values <- setdiff(exports, functions)
stopifnot(setequal(names(doc$functions), functions))
stopifnot(setequal(names(doc$datasets), values))

param_names <- function(params) {
  vapply(params, function(p) if (is.character(p)) p else p$name, character(1))
}

curated_returns <- list(
  badge = list(mode = "character", length = "1", na = FALSE),
  is_present = list(mode = "logical", length = "1", na = FALSE),
  last_lifecycle_warnings = list(
    mode = "list",
    length = "unknown",
    na = TRUE,
    class = list("lifecycle_warnings", "list")
  ),
  pkg_lifecycle_statuses = list(
    mode = "list",
    length = "3",
    na = TRUE,
    class = list("data.frame"),
    columns = list(
      package = list(mode = "character", length = "unknown", na = TRUE),
      fun = list(mode = "character", length = "unknown", na = TRUE),
      lifecycle = list(mode = "character", length = "unknown", na = TRUE)
    )
  ),
  signal_experimental = null_ret,
  signal_stage = null_ret,
  signal_superseded = null_ret
)

# Signallers leave these no-default formals unforced (signal_stage() is a
# no-op returning invisible(), and signal_experimental()/signal_superseded()
# only call deprecate_soft() and signal_stage()), so omitting them succeeds in R.
unforced_optional <- list(
  signal_experimental = c("when", "what"),
  signal_stage = c("stage", "what"),
  signal_superseded = c("when", "what")
)

for (name in functions) {
  sig <- doc$functions[[name]]
  fn <- getExportedValue(pkg, name)
  fm <- formals(fn)
  actual_names <- names(fm)
  if (is.null(actual_names)) actual_names <- character()
  stopifnot(identical(param_names(sig$params), actual_names))

  optional_params <- union(
    missing_optional_params(fn, setdiff(actual_names, "...")),
    if (name %in% names(unforced_optional)) unforced_optional[[name]] else character()
  )
  for (i in seq_along(sig$params)) {
    p <- sig$params[[i]]
    p_name <- actual_names[[i]]
    if (identical(p_name, "...")) {
      stopifnot(identical(p, "..."))
      next
    }
    stopifnot(is.list(p), identical(p$name, p_name))
    has_default <- !identical(fm[[p_name]], quote(expr = ))
    is_optional <- has_default || p_name %in% optional_params
    stopifnot(identical(isTRUE(p$default), has_default))
    stopifnot(identical(isTRUE(p$required), !is_optional))
    if (!is_optional) {
      stopifnot(isTRUE(p$required))
    } else if (has_default) {
      stopifnot(isTRUE(p$default))
    } else {
      # missing()-optional formal with no syntactic default: explicit
      # `default: false` metadata opts the signature into RY090 checking.
      stopifnot(identical(p$default, FALSE))
    }
  }

  expected_return <- if (name %in% names(curated_returns)) curated_returns[[name]] else opaque
  stopifnot(identical(sig$return, expected_return))
}

for (name in values) {
  stopifnot(!is.function(getExportedValue(pkg, name)))
  stopifnot(identical(doc$datasets[[name]], opaque))
}

# Verify registered S3 methods match the installed namespace.
s3_mat <- getNamespaceInfo(asNamespace(pkg), "S3methods")
stopifnot(nrow(s3_mat) == length(doc$s3_methods))
for (i in seq_len(nrow(s3_mat))) {
  m <- doc$s3_methods[[i]]
  stopifnot(identical(m$generic, s3_mat[i, 1L]), identical(m$class, s3_mat[i, 2L]))
  fn <- get(s3_mat[i, 3L], envir = asNamespace(pkg), inherits = FALSE)
  stopifnot(identical(param_names(m$params), names(formals(fn))))
}

# Verify no_return and injection metadata.
stopifnot(isTRUE(doc$functions$deprecate_stop$no_return))
for (name in setdiff(functions, "deprecate_stop")) {
  stopifnot(!isTRUE(doc$functions[[name]]$no_return))
}
stopifnot(identical(doc$functions$expect_defunct$injection, list(expr = "full")))
stopifnot(identical(doc$functions$expect_deprecated$injection, list(expr = "full")))

# Runtime witnesses for curated return/effect contracts.
b <- lifecycle::badge("experimental")
stopifnot(is.character(b), length(b) == 1L, !is.na(b))

stopifnot(identical(lifecycle::deprecated(), quote(expr = )))
present <- function(x = lifecycle::deprecated()) lifecycle::is_present(x)
stopifnot(identical(present(), FALSE), identical(present(1), TRUE), identical(lifecycle::is_present(), FALSE))

warnings_log <- lifecycle::last_lifecycle_warnings()
stopifnot(is.list(warnings_log), length(warnings_log) == 0L,
          inherits(warnings_log, "lifecycle_warnings"))

# deprecate_stop() unconditionally errors even under lifecycle_verbosity = "quiet".
old_opt <- options(lifecycle_verbosity = "quiet")
on.exit(options(old_opt), add = TRUE)
err_stop <- tryCatch(lifecycle::deprecate_stop("1.0.0", "foo()"), error = identity)
stopifnot(inherits(err_stop, "lifecycle_error_deprecated"))
stopifnot(is.null(lifecycle::signal_stage("experimental", "foo()")))
stopifnot(is.null(lifecycle::signal_experimental("1.0.0", "foo()")))
stopifnot(is.null(lifecycle::signal_superseded("1.0.0", "foo()")))
stopifnot(is.null(lifecycle::signal_stage()))
stopifnot(is.null(lifecycle::signal_experimental()))
stopifnot(is.null(lifecycle::signal_superseded()))
options(old_opt)

if (requireNamespace("vctrs", quietly = TRUE)) {
  statuses <- lifecycle::pkg_lifecycle_statuses("lifecycle")
  stopifnot(is.data.frame(statuses), identical(names(statuses), c("package", "fun", "lifecycle")))
}

if (requireNamespace("testthat", quietly = TRUE)) {
  e_stop <- quote(lifecycle::deprecate_stop("1.0.0", "foo()"))
  e_warn <- quote(lifecycle::deprecate_warn("1.0.0", "foo()", always = TRUE))
  lifecycle::expect_defunct(!!e_stop)
  lifecycle::expect_deprecated(!!e_warn)
}

cat("lifecycle exports, formals, and curated contracts verified.\n")
