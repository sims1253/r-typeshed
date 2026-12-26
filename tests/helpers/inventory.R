# Shared CRAN package-inventory oracle helpers for tests/<pkg>.R.
#
# Lives under tests/helpers/ so scripts/run_tests.R (which discovers top-level
# tests/*.R) and tests/pinned_versions.R do not treat it as a standalone test.

OPAQUE_RETURN <- list(mode = "opaque", length = "unknown", na = TRUE)

.inv_file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
.inv_root <- if (length(.inv_file_arg)) {
  dirname(dirname(normalizePath(sub("^--file=", "", .inv_file_arg[[1L]]), mustWork = TRUE)))
} else {
  normalizePath(".", mustWork = TRUE)
}
source(file.path(.inv_root, "scripts", "common.R"), local = TRUE)
rm(.inv_file_arg, .inv_root)

verify_s3_methods <- function(pkg, doc) {
  s3_tbl <- getNamespaceInfo(pkg, "S3methods")
  expected_s3 <- paste(s3_tbl[, 1L], s3_tbl[, 2L], sep = ".")
  declared_s3 <- vapply(doc$s3_methods, function(m) {
    paste(m$generic, m$class, sep = ".")
  }, character(1))
  stopifnot(identical(sort(declared_s3), sort(expected_s3)))
  invisible(TRUE)
}

verify_required_no_default <- function(pkg, doc, fn_names = names(doc$functions)) {
  for (name in fn_names) {
    fmls <- formals(getExportedValue(pkg, name))
    no_default <- vapply(fmls, function(f) identical(f, quote(expr = )), logical(1))
    no_default[names(no_default) == "..."] <- FALSE
    required <- vapply(doc$functions[[name]]$params, function(p) {
      is.list(p) && isTRUE(p$required)
    }, logical(1))
    stopifnot(identical(unname(required), unname(no_default)))
  }
  invisible(TRUE)
}

# Verify a CRAN package's stub inventory against its installed namespace.
#
# The upstream-drift CI job sets RT_TYPESHED_DRIFT so probes reach the
# behavioral export/formal checks even when CRAN moves past the pinned
# reference version; the required suite clears it.
verify_package_inventory <- function(
  root,
  pkg,
  version,
  include_lazydata = FALSE,
  check_partial = FALSE,
  check_datasets = TRUE,
  expect_no_datasets = FALSE,
  check_formals = TRUE,
  allow_structured_params = FALSE,
  check_opaque_functions = TRUE,
  check_opaque_datasets = TRUE,
  curated = character(),
  check_s3_methods = FALSE,
  check_required_no_default = FALSE
) {
  if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
    stopifnot(identical(as.character(packageVersion(pkg)), version))
  }
  stub_path <- find_stub_file(pkg, file.path(root, "stubs"))
  stopifnot(!is.null(stub_path))
  doc <- jsonlite::read_json(stub_path)
  if (check_partial) {
    stopifnot(!isTRUE(doc$partial))
  }

  exports <- getNamespaceExports(pkg)
  functions <- exports[vapply(exports, function(name) {
    is.function(getExportedValue(pkg, name))
  }, logical(1))]
  values <- setdiff(exports, functions)
  if (include_lazydata) {
    lazydata <- asNamespace(pkg)$.__NAMESPACE__.$lazydata
    if (is.environment(lazydata)) {
      values <- union(values, setdiff(ls(lazydata, all.names = TRUE), functions))
    }
  }

  stopifnot(setequal(names(doc$functions), functions))
  if (expect_no_datasets) {
    stopifnot(length(values) == 0L, length(doc$datasets) == 0L)
  } else if (check_datasets) {
    stopifnot(setequal(names(doc$datasets), values))
  }

  if (check_formals || check_opaque_functions) {
    for (name in functions) {
      sig <- doc$functions[[name]]
      is_curated <- name %in% curated
      if (check_formals) {
        expected_params <- names(formals(getExportedValue(pkg, name)))
        if (allow_structured_params || is_curated) {
          if (is.null(expected_params)) expected_params <- character(0)
          if (!identical(extract_param_names(sig$params), expected_params)) {
            stop(sprintf("Formal mismatch for %s::%s", pkg, name), call. = FALSE)
          }
          if (!is_curated && length(curated) > 0L) {
            stopifnot(all(vapply(sig$params, is.character, logical(1))))
          }
        } else if (!identical(sig$params, as.list(expected_params))) {
          stop(sprintf("Formal mismatch for %s::%s", pkg, name), call. = FALSE)
        }
      }
      if (check_opaque_functions && !is_curated) {
        stopifnot(identical(sig$return, OPAQUE_RETURN))
      }
    }
  }

  if (check_datasets && check_opaque_datasets && length(values) > 0L) {
    for (name in values) {
      stopifnot(!is.function(getExportedValue(pkg, name)))
      stopifnot(identical(doc$datasets[[name]], OPAQUE_RETURN))
    }
  }

  if (check_required_no_default) {
    verify_required_no_default(pkg, doc, functions)
  }
  if (check_s3_methods) {
    verify_s3_methods(pkg, doc)
  }

  invisible(doc)
}
