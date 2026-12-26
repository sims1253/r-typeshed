#!/usr/bin/env Rscript
# Unified test and audit runner for r-typeshed.
#
# Usage (from the repository root):
#   Rscript --vanilla scripts/run_tests.R [--suite required|drift|all] [--list]
#     [--jobs <N>] [--report <path>] [--log <path>]
#
# Suites:
#   required (default)  All top-level tests/*.R (excluding setup helpers) plus
#                       repo-level audit scripts. Fails on any non-zero exit.
#   drift               Package-inventory oracle probes run with
#                       RT_TYPESHED_DRIFT=1. Advisory / non-blocking (exits 0).
#   all                 Full strict suite (same coverage as required).
#
# Adding a new tests/<pkg>.R is picked up automatically by both `required` and
# (when <pkg> matches a non-base stub directory or checks RT_TYPESHED_DRIFT)
# `drift` without editing .github/workflows/ci.yml or CONTRIBUTING.md.

NON_TEST_HELPERS <- c("install_set6_deps.R")
EXTRA_DRIFT_TESTS <- c("html_tags.R")
BASE_PRIORITY_PACKAGES <- c(
  "base", "compiler", "datasets", "graphics", "grDevices", "grid",
  "methods", "parallel", "splines", "stats", "stats4", "tcltk",
  "tools", "utils"
)

source(local({
  sourced <- NULL
  for (i in rev(seq_len(sys.nframe()))) {
    fn <- sys.function(i)
    if (identical(fn, base::source)) {
      sourced <- sys.frame(i)$ofile
      if (!is.null(sourced)) break
    }
    if (identical(fn, base::sys.source)) {
      sourced <- sys.frame(i)$file
      if (!is.null(sourced)) break
    }
  }
  if (is.null(sourced)) {
    file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
    if (length(file_arg)) sourced <- sub("^--file=", "", file_arg[[1L]])
  }
  if (!is.null(sourced) && nzchar(sourced) && file.exists(sourced)) {
    file.path(dirname(normalizePath(sourced, mustWork = TRUE)), "common.R")
  } else if (file.exists("common.R")) {
    normalizePath("common.R", mustWork = TRUE)
  } else {
    file.path(normalizePath(".", mustWork = TRUE), "scripts", "common.R")
  }
}), local = TRUE)

discover_required_tests <- function(root) {
  tests_dir <- file.path(root, "tests")
  files <- sort(list.files(tests_dir, pattern = "[.]R$", full.names = FALSE))
  files <- setdiff(files, NON_TEST_HELPERS)
  file.path("tests", files)
}

discover_drift_tests <- function(root) {
  tests_dir <- file.path(root, "tests")
  stubs_dir <- file.path(root, "stubs")
  files <- sort(list.files(tests_dir, pattern = "[.]R$", full.names = FALSE))
  files <- setdiff(files, NON_TEST_HELPERS)
  stub_dirs <- if (dir.exists(stubs_dir)) {
    tolower(list.dirs(stubs_dir, full.names = FALSE, recursive = FALSE))
  } else {
    character()
  }
  is_drift <- vapply(files, function(file) {
    stem <- sub("[.]R$", "", file)
    if (file %in% EXTRA_DRIFT_TESTS) return(TRUE)
    if (tolower(stem) %in% stub_dirs && !(stem %in% BASE_PRIORITY_PACKAGES)) {
      return(TRUE)
    }
    lines <- readLines(file.path(tests_dir, file), warn = FALSE)
    any(grepl("Sys\\.getenv\\([\"']RT_TYPESHED_DRIFT[\"']\\)", lines))
  }, logical(1))
  file.path("tests", files[is_drift])
}

discover_required_audits <- function() {
  list(
    list(label = "scripts/gen_standard_globals.R --check",
         script = file.path("scripts", "gen_standard_globals.R"),
         args = "--check"),
    list(label = "scripts/audit_zero_arg_primitives.R",
         script = file.path("scripts", "audit_zero_arg_primitives.R"),
         args = character()),
    list(label = "scripts/audit_typeshed.R",
         script = file.path("scripts", "audit_typeshed.R"),
         args = character()),
    list(label = "scripts/audit_function_semantics.R",
         script = file.path("scripts", "audit_function_semantics.R"),
         args = character()),
    list(label = "scripts/audit_arg_recycling.R",
         script = file.path("scripts", "audit_arg_recycling.R"),
         args = character()),
    list(label = "scripts/audit_return_examples.R",
         script = file.path("scripts", "audit_return_examples.R"),
         args = character())
  )
}

build_suite_entries <- function(suite, root) {
  if (suite %in% c("required", "all")) {
    tests <- lapply(discover_required_tests(root), function(path) {
      list(label = path, script = path, args = character())
    })
    return(c(tests, discover_required_audits()))
  }
  if (identical(suite, "drift")) {
    return(lapply(discover_drift_tests(root), function(path) {
      list(label = path, script = path, args = character())
    }))
  }
  stop(sprintf("Unknown suite '%s'. Expected one of: required, drift, all", suite),
       call. = FALSE)
}

default_jobs <- function() {
  env_jobs <- Sys.getenv("RT_TYPESHED_JOBS", unset = "")
  if (nzchar(env_jobs)) {
    parsed <- suppressWarnings(as.integer(env_jobs))
    if (is.na(parsed) || parsed < 1L) {
      stop(sprintf("Invalid RT_TYPESHED_JOBS value '%s'; expected a positive integer", env_jobs),
           call. = FALSE)
    }
    return(parsed)
  }
  if (!identical(.Platform$OS.type, "unix")) {
    return(1L)
  }
  cores <- suppressWarnings(parallel::detectCores(logical = TRUE))
  if (is.na(cores) || cores < 1L) 1L else as.integer(cores)
}

parse_jobs <- function(value) {
  parsed <- suppressWarnings(as.integer(value))
  if (is.na(parsed) || !identical(as.character(parsed), trimws(value)) || parsed < 1L) {
    stop(sprintf("--jobs requires a positive integer, got '%s'", value), call. = FALSE)
  }
  parsed
}

parse_runner_args <- function(args) {
  opts <- list(suite = "required", list_only = FALSE, jobs = default_jobs(), report = NULL, log = NULL)
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (identical(arg, "--suite")) {
      if (i == length(args)) stop("--suite requires a value", call. = FALSE)
      opts$suite <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--suite=")) {
      opts$suite <- sub("^--suite=", "", arg)
      i <- i + 1L
    } else if (identical(arg, "--list")) {
      opts$list_only <- TRUE
      i <- i + 1L
    } else if (identical(arg, "--jobs") || identical(arg, "-j")) {
      if (i == length(args)) stop("--jobs requires a value", call. = FALSE)
      opts$jobs <- parse_jobs(args[[i + 1L]])
      i <- i + 2L
    } else if (startsWith(arg, "--jobs=")) {
      opts$jobs <- parse_jobs(sub("^--jobs=", "", arg))
      i <- i + 1L
    } else if (identical(arg, "--report")) {
      if (i == length(args)) stop("--report requires a path", call. = FALSE)
      opts$report <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--report=")) {
      opts$report <- sub("^--report=", "", arg)
      i <- i + 1L
    } else if (identical(arg, "--log")) {
      if (i == length(args)) stop("--log requires a path", call. = FALSE)
      opts$log <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--log=")) {
      opts$log <- sub("^--log=", "", arg)
      i <- i + 1L
    } else if (arg %in% c("-h", "--help")) {
      cat("Usage: Rscript --vanilla scripts/run_tests.R [--suite required|drift|all] [--list] [--jobs <N>] [--report <path>] [--log <path>]\n")
      quit(save = "no", status = 0L)
    } else {
      stop(sprintf("Unknown argument: %s", arg), call. = FALSE)
    }
  }
  if (!(opts$suite %in% c("required", "drift", "all"))) {
    stop(sprintf("Unknown suite '%s'. Expected one of: required, drift, all", opts$suite),
         call. = FALSE)
  }
  opts
}

run_entry <- function(entry, root, env = character()) {
  rscript <- file.path(R.home("bin"), "Rscript")
  script_path <- file.path(root, entry$script)
  cmd_args <- c("--vanilla", shQuote(script_path), entry$args)
  output <- suppressWarnings(system2(
    rscript,
    args = cmd_args,
    stdout = TRUE,
    stderr = TRUE,
    env = env
  ))
  status <- attr(output, "status")
  if (is.null(status)) status <- 0L
  list(label = entry$label, status = as.integer(status), output = output)
}

run_suite <- function(opts, root = find_repo_root()) {
  entries <- build_suite_entries(opts$suite, root)
  if (isTRUE(opts$list_only)) {
    for (entry in entries) cat(entry$label, "\n", sep = "")
    return(invisible(0L))
  }

  is_drift <- identical(opts$suite, "drift")
  env <- if (is_drift) "RT_TYPESHED_DRIFT=1" else "RT_TYPESHED_DRIFT="

  if (!is.null(opts$log)) {
    writeLines(character(), opts$log)
  }

  jobs <- if (is.null(opts$jobs)) 1L else as.integer(opts$jobs)
  use_parallel <- identical(.Platform$OS.type, "unix") && jobs > 1L && length(entries) > 1L
  results <- if (use_parallel) {
    raw_results <- parallel::mclapply(
      entries,
      function(entry) run_entry(entry, root, env = env),
      mc.cores = min(jobs, length(entries)),
      mc.preschedule = FALSE
    )
    Map(function(entry, res) {
      if (is.list(res) && !is.null(res$status)) {
        return(res)
      }
      msg <- if (inherits(res, "try-error")) {
        as.character(res)
      } else {
        "worker process failed to return a result"
      }
      list(label = entry$label, status = 1L, output = msg)
    }, entries, raw_results)
  } else {
    lapply(entries, function(entry) run_entry(entry, root, env = env))
  }

  passed <- 0L
  failed <- character()

  for (res in results) {
    ok <- identical(res$status, 0L)

    if (!is.null(opts$log) && length(res$output)) {
      cat(res$output, sep = "\n", file = opts$log, append = TRUE)
    }

    if (is_drift) {
      report_line <- if (ok) {
        sprintf("- PASS %s", res$label)
      } else {
        sprintf("- FAIL %s (drift signal, non-blocking)", res$label)
      }
      if (!is.null(opts$report)) {
        cat(report_line, "\n", sep = "", file = opts$report, append = TRUE)
      }
      cat(report_line, "\n", sep = "")
    } else {
      status_tag <- if (ok) "PASS" else "FAIL"
      cat(sprintf("[%s] %s\n", status_tag, res$label))
      if (!ok && length(res$output)) {
        cat(paste0("  ", res$output), sep = "\n")
      }
    }

    if (ok) {
      passed <- passed + 1L
    } else {
      failed <- c(failed, res$label)
    }
  }

  cat(sprintf(
    "\nSuite '%s': %d passed, %d failed (total %d)\n",
    opts$suite, passed, length(failed), length(entries)
  ))

  if (length(failed) && !is_drift) {
    cat("Failed checks:\n")
    cat(paste0("  - ", failed), sep = "\n")
    return(invisible(1L))
  }
  invisible(0L)
}

if (sys.nframe() == 0L) {
  opts <- parse_runner_args(commandArgs(trailingOnly = TRUE))
  status <- run_suite(opts)
  quit(save = "no", status = status)
}
