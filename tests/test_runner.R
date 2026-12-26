#!/usr/bin/env Rscript
# Regression tests for scripts/run_tests.R suite discovery and execution modes.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1L]]))))

env <- new.env(parent = globalenv())
sys.source(file.path(root, "scripts", "run_tests.R"), env)

# 1. Fixture repo: verify automatic discovery and classification.
fixture <- tempfile("runner-fixture-")
on.exit(unlink(fixture, recursive = TRUE), add = TRUE)
dir.create(file.path(fixture, "tests", "inference"), recursive = TRUE)
dir.create(file.path(fixture, "stubs", "fakepkg"), recursive = TRUE)
dir.create(file.path(fixture, "stubs", "grid"), recursive = TRUE)

drift_var <- paste0("RT_TYPESHED_", "DRIFT")

writeLines("cat('ok\\n')", file.path(fixture, "tests", "install_set6_deps.R"))
writeLines("cat('ok\\n')", file.path(fixture, "tests", "inference", "sample-clean.R"))
writeLines(
  sprintf("stopifnot(nzchar(Sys.getenv('%s')) || TRUE); cat('fakepkg ok\\n')", drift_var),
  file.path(fixture, "tests", "fakepkg.R")
)
writeLines("cat('semantic ok\\n')", file.path(fixture, "tests", "semantic_check.R"))
writeLines("cat('grid ok\\n')", file.path(fixture, "tests", "grid.R"))
writeLines(
  sprintf("if (Sys.getenv('%s') == '') stop('pinned only'); cat('multi ok\\n')", drift_var),
  file.path(fixture, "tests", "multi_drift.R")
)
writeLines("cat('html ok\\n')", file.path(fixture, "tests", "html_tags.R"))

req <- env$discover_required_tests(fixture)
stopifnot(identical(req, c(
  "tests/fakepkg.R",
  "tests/grid.R",
  "tests/html_tags.R",
  "tests/multi_drift.R",
  "tests/semantic_check.R"
)))

drift <- env$discover_drift_tests(fixture)
stopifnot(identical(drift, c(
  "tests/fakepkg.R",
  "tests/html_tags.R",
  "tests/multi_drift.R"
)))

# 2. Drift execution: sets RT_TYPESHED_DRIFT=1, writes report & log, exits 0
#    even when a probe fails.
writeLines("cat('probe boom\\n'); quit(save = 'no', status = 1L)",
           file.path(fixture, "tests", "fakepkg.R"))
report_file <- file.path(fixture, "drift-report.md")
log_file <- file.path(fixture, "drift-probes.log")
writeLines("# Drift report", report_file)

drift_opts <- env$parse_runner_args(c("--suite", "drift", "--report", report_file, "--log", log_file))
drift_status <- env$run_suite(drift_opts, root = fixture)
stopifnot(identical(drift_status, 0L))

report_lines <- readLines(report_file, warn = FALSE)
stopifnot(
  "- FAIL tests/fakepkg.R (drift signal, non-blocking)" %in% report_lines,
  "- PASS tests/html_tags.R" %in% report_lines,
  "- PASS tests/multi_drift.R" %in% report_lines
)
log_lines <- readLines(log_file, warn = FALSE)
stopifnot(any(grepl("probe boom", log_lines, fixed = TRUE)))

# 3. Required execution: fails non-zero when a test fails, passes when all pass.
# Stub out audits in fixture so run_suite(--suite required) exercises only tests.
dir.create(file.path(fixture, "scripts"), recursive = TRUE)
for (audit in env$discover_required_audits()) {
  writeLines("cat('audit ok\\n')", file.path(fixture, audit$script))
}

req_opts <- env$parse_runner_args(c("--suite", "required"))
# Required suite must clear an inherited RT_TYPESHED_DRIFT=1 so pinned-version
# checks cannot be silently skipped by the caller's environment.
prev_drift <- Sys.getenv(drift_var, unset = NA_character_)
do.call(Sys.setenv, setNames(list("1"), drift_var))
on.exit({
  if (is.na(prev_drift)) Sys.unsetenv(drift_var)
  else do.call(Sys.setenv, setNames(list(prev_drift), drift_var))
}, add = TRUE)
writeLines("cat('fakepkg ok\\n')", file.path(fixture, "tests", "fakepkg.R"))
stopifnot(identical(env$run_suite(req_opts, root = fixture), 1L))

writeLines("cat('multi ok\\n')", file.path(fixture, "tests", "multi_drift.R"))
stopifnot(identical(env$run_suite(req_opts, root = fixture), 0L))

# 3b. Parallel (--jobs 2) and serial (--jobs 1) execution produce identical
#     deterministic report order and exit status.
serial_report <- file.path(fixture, "drift-serial.md")
parallel_report <- file.path(fixture, "drift-parallel.md")
writeLines("# Drift report", serial_report)
writeLines("# Drift report", parallel_report)
writeLines("cat('probe boom\\n'); quit(save = 'no', status = 1L)",
           file.path(fixture, "tests", "fakepkg.R"))
stopifnot(identical(
  env$run_suite(env$parse_runner_args(c("--suite", "drift", "--jobs", "1", "--report", serial_report)), root = fixture),
  0L
))
stopifnot(identical(
  env$run_suite(env$parse_runner_args(c("--suite", "drift", "--jobs", "2", "--report", parallel_report)), root = fixture),
  0L
))
stopifnot(identical(readLines(serial_report, warn = FALSE), readLines(parallel_report, warn = FALSE)))
stopifnot(identical(env$parse_runner_args(c("--jobs=3"))$jobs, 3L))
stopifnot(identical(env$parse_runner_args(c("-j", "4"))$jobs, 4L))

# 4. Real repository classification sanity checks.
real_req <- vapply(env$build_suite_entries("required", root), `[[`, character(1), "label")
real_drift <- vapply(env$build_suite_entries("drift", root), `[[`, character(1), "label")
stopifnot(
  "tests/test_runner.R" %in% real_req,
  "tests/arg_recycling.R" %in% real_req,
  "tests/return_examples.R" %in% real_req,
  "scripts/audit_arg_recycling.R" %in% real_req,
  "scripts/audit_return_examples.R" %in% real_req,
  !("tests/install_set6_deps.R" %in% real_req),
  !("tests/test_runner.R" %in% real_drift),
  !("tests/arg_recycling.R" %in% real_drift),
  !("tests/return_examples.R" %in% real_drift),
  !("tests/grid.R" %in% real_drift),
  "tests/html_tags.R" %in% real_drift,
  "tests/S7.R" %in% real_drift,
  "tests/vctrs.R" %in% real_drift
)

cat("Unified test runner discovery and suite semantics verified.\n")
