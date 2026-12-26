#!/usr/bin/env Rscript
# Unit and integration tests for scripts/trace_observed_types.R (#115).
# Exercises the tracer and diff engine on synthetic functions and on real
# installed base/stats functions via the CLI, verifying that intentionally
# wrong stub return claims are flagged as review candidates while accurate
# claims pass cleanly and stubs on disk are never modified.

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", script_arg[[1L]]))))

harness <- new.env(parent = globalenv())
sys.source(file.path(root, "scripts", "trace_observed_types.R"), envir = harness)

# ---------------------------------------------------------------------------
# 1. Synthetic environment tests covering every diff category
# ---------------------------------------------------------------------------
syn <- new.env(parent = globalenv())
syn$good_scalar <- function(x) 42L
syn$bad_scalar_num <- function(x) c(1L, 2L, 3L)
syn$bad_scalar_kw <- function(x) integer(0)
syn$good_classless <- function(x) c(1, 2)
syn$bad_classless_arr <- function(x) structure(1, class = "Date")
syn$bad_classless_null <- function(x) data.frame(a = 1L)
syn$good_date <- function(x) as.Date("2026-01-01")
syn$bad_date_plain <- function(x) 1.5
syn$good_matrix <- function(x) matrix(1:4, nrow = 2L)
syn$good_omitted_class <- function(x) as.Date("2026-01-01")
syn$good_non_na <- function(x) c(1, 2, 3)
syn$bad_non_na <- function(x) c(1, NA_real_, 3)
syn$good_na_allowed <- function(x) c(1, NA_real_)
syn$bad_mode <- function(x) 1.5
syn$bad_null_for_char <- function(x) NULL
syn$bad_non_null_for_null <- function(x) 1L
syn$good_union <- function(x) if (x) 1L else 1.5
syn$bad_union <- function(x) if (x) 1L else "oops"
syn$good_arg0 <- function(x) x + 1L
syn$bad_arg0 <- function(x) c(x, x)
syn$mutates_arg0 <- function(x) {
  n <- length(x)
  x <- x[!is.na(x)]
  seq_len(n)
}
syn$unforced_arg0 <- function(x) 1L
syn$bare_arg0_bad <- function(x) c(x, x)
syn$bare_arg0_overridden <- function(x) unique(x)
syn$bare_arg0_schema_add <- function(x) c(x, list(y = 2L))
syn$throws_once <- function(fail) {
  if (fail) stop("boom")
  1L
}

syn_stub <- list(
  schema_version = "2",
  package = "<synthetic>",
  version = "0.0.1",
  functions = list(
    good_scalar = list(params = list("x"), "return" = list(mode = "integer", length = "1", na = FALSE)),
    bad_scalar_num = list(params = list("x"), "return" = list(mode = "integer", length = "1", na = FALSE)),
    bad_scalar_kw = list(params = list("x"), "return" = list(mode = "integer", length = "scalar", na = FALSE)),
    good_classless = list(params = list("x"), "return" = list(mode = "double", length = "unknown", class = list())),
    bad_classless_arr = list(params = list("x"), "return" = list(mode = "double", length = "1", class = list())),
    bad_classless_null = list(params = list("x"), "return" = list(mode = "list", length = "unknown", class = NULL)),
    good_date = list(params = list("x"), "return" = list(mode = "double", length = "1", class = list("Date"))),
    bad_date_plain = list(params = list("x"), "return" = list(mode = "double", length = "1", class = list("Date"))),
    good_matrix = list(params = list("x"), "return" = list(mode = "integer", length = "unknown", class = list("matrix", "array"))),
    good_omitted_class = list(params = list("x"), "return" = list(mode = "double", length = "1")),
    good_non_na = list(params = list("x"), "return" = list(mode = "double", length = "unknown", na = FALSE)),
    bad_non_na = list(params = list("x"), "return" = list(mode = "double", length = "unknown", na = FALSE)),
    good_na_allowed = list(params = list("x"), "return" = list(mode = "double", length = "unknown", na = TRUE)),
    bad_mode = list(params = list("x"), "return" = list(mode = "integer", length = "1")),
    bad_null_for_char = list(params = list("x"), "return" = list(mode = "character", length = "unknown")),
    bad_non_null_for_null = list(params = list("x"), "return" = list(mode = "null", length = "0")),
    good_union = list(params = list("x"), "return" = list(mode = "union", length = "1", members = list("integer", "double"))),
    bad_union = list(params = list("x"), "return" = list(mode = "union", length = "1", members = list("integer", "double"))),
    good_arg0 = list(params = list("x"), "return" = list(mode = "integer", length = "arg0")),
    bad_arg0 = list(params = list("x"), "return" = list(mode = "integer", length = "arg0")),
    mutates_arg0 = list(params = list("x"), "return" = list(mode = "integer", length = "arg0")),
    unforced_arg0 = list(params = list("x"), "return" = list(mode = "integer", length = "arg0")),
    bare_arg0_bad = list(params = list("x"), "return" = "arg0"),
    bare_arg0_overridden = list(
      params = list("x"),
      "return" = "arg0",
      return_length = list(kind = "same_emptiness", param = "x")
    ),
    bare_arg0_schema_add = list(
      params = list("x"),
      "return" = "arg0",
      schema_effect = "add_named_args"
    ),
    throws_once = list(params = list("fail"), "return" = list(mode = "integer", length = "1", na = FALSE))
  )
)

report <- harness$trace_environment(
  envir = syn,
  stub_doc = syn_stub,
  workload_fn = function(e) {
    e$good_scalar(1)
    e$bad_scalar_num(1)
    e$bad_scalar_kw(1)
    e$good_classless(1)
    e$bad_classless_arr(1)
    e$bad_classless_null(1)
    e$good_date(1)
    e$bad_date_plain(1)
    e$good_matrix(1)
    e$good_omitted_class(1)
    e$good_non_na(1)
    e$bad_non_na(1)
    e$good_na_allowed(1)
    e$bad_mode(1)
    e$bad_null_for_char(1)
    e$bad_non_null_for_null(1)
    e$good_union(TRUE)
    e$good_union(FALSE)
    e$bad_union(TRUE)
    e$bad_union(FALSE)
    e$good_arg0(1:4)
    e$bad_arg0(1:3)
    e$mutates_arg0(c(1, NA_real_))
    e$unforced_arg0(stop("promise must not be forced"))
    e$bare_arg0_bad(1:2)
    e$bare_arg0_overridden(c(1L, 1L, 2L))
    e$bare_arg0_schema_add(list(x = 1L))
    # Promise semantics: return() inside an argument expression must return from
    # its enclosing caller rather than being intercepted by the tracer.
    early_caller <- function() {
      e$good_arg0(return("early"))
      "late"
    }
    stopifnot(identical(early_caller(), "early"))
    tryCatch(e$throws_once(TRUE), error = function(err) NULL)
    e$throws_once(FALSE)
  }
)

# Verify traces were cleanly removed after the run.
for (nm in ls(syn)) {
  stopifnot(!inherits(syn[[nm]], "functionWithTrace"))
}

finding_kinds <- function(rep, fn) {
  cand <- rep$candidates[[fn]]
  if (is.null(cand)) return(character())
  vapply(cand$findings, function(f) f$kind, character(1))
}

# Clean functions must have zero findings.
clean_fns <- c(
  "good_scalar", "good_classless", "good_date", "good_matrix",
  "good_omitted_class", "good_non_na", "good_na_allowed",
  "good_union", "good_arg0", "mutates_arg0", "unforced_arg0",
  "bare_arg0_overridden", "bare_arg0_schema_add", "throws_once"
)
for (fn in clean_fns) {
  stopifnot(
    !is.null(report$observations[[fn]]),
    report$observations[[fn]]$calls >= 1L,
    is.null(report$candidates[[fn]])
  )
}
# Error exit was counted separately and did not trigger a false mode/null finding.
stopifnot(
  identical(report$observations$throws_once$calls, 1L),
  identical(report$observations$throws_once$error_calls, 1L)
)

# Suspect functions must be flagged with the exact expected finding kinds.
stopifnot("length_mismatch" %in% finding_kinds(report, "bad_scalar_num"))
stopifnot("length_mismatch" %in% finding_kinds(report, "bad_scalar_kw"))
stopifnot("class_mismatch" %in% finding_kinds(report, "bad_classless_arr"))
stopifnot("class_mismatch" %in% finding_kinds(report, "bad_classless_null"))
stopifnot("class_mismatch" %in% finding_kinds(report, "bad_date_plain"))
stopifnot("na_mismatch" %in% finding_kinds(report, "bad_non_na"))
stopifnot("mode_mismatch" %in% finding_kinds(report, "bad_mode"))
stopifnot("mode_mismatch" %in% finding_kinds(report, "bad_null_for_char"))
stopifnot(any(grepl("NULL", vapply(report$candidates$bad_null_for_char$findings, `[[`, character(1), "message"), fixed = TRUE)))
stopifnot("mode_mismatch" %in% finding_kinds(report, "bad_non_null_for_null"))
stopifnot("mode_mismatch" %in% finding_kinds(report, "bad_union"))
stopifnot("relative_length_mismatch" %in% finding_kinds(report, "bad_arg0"))
stopifnot("relative_length_mismatch" %in% finding_kinds(report, "bare_arg0_bad"))
# mutates_arg0 skips arg0 measurement because its body reassigns x;
# unforced_arg0 skips comparison without forcing the promise.
stopifnot(
  is.null(report$observations$mutates_arg0$arg_length),
  identical(report$observations$unforced_arg0$arg_length$checked_calls, 0L)
)

stopifnot(
  identical(report$summary$clean_functions, length(clean_fns)),
  identical(report$summary$suspect_functions, 12L)
)

# Pin-version mismatch surfacing.
pin_rep <- harness$diff_observations_against_stub(
  collected = list(traced_functions = character(), untraced_functions = list(), observations = list()),
  stub_doc = syn_stub,
  package = "stats",
  package_version = "4.6.2",
  pinned_version = "4.6.1"
)
stopifnot(
  identical(pin_rep$version_matches_pin, FALSE),
  grepl("differs from pinned version 4.6.1", harness$format_report_text(pin_rep), fixed = TRUE)
)

# Nested example() evaluation semantics (anova.mlm calls example(SSD)).
ex_res <- harness$run_package_examples("stats", topics = "anova.mlm.Rd")
stopifnot(identical(ex_res$topics_run, 1L), identical(ex_res$topics_ok, 1L), identical(ex_res$topics_failed, 0L))

# Installed-style tests/ directory preserves sibling subdirectories.
test_fixture <- tempfile("r-typeshed-testdir-")
dir.create(file.path(test_fixture, "sub"), recursive = TRUE)
writeLines("helper_val <- 99L", file.path(test_fixture, "sub", "helper.R"))
writeLines('source("sub/helper.R"); stopifnot(identical(helper_val, 99L))', file.path(test_fixture, "driver.R"))
td_res <- harness$run_package_tests("<synthetic>", test_dir = test_fixture)
unlink(test_fixture, recursive = TRUE)
stopifnot(identical(td_res$files_total, 1L), identical(td_res$files_ok, 1L), identical(td_res$files_failed, 0L))

cat("Synthetic tracer and diff engine checks passed.\n")

# ---------------------------------------------------------------------------
# 2. Real base/stats integration test via CLI (text + JSON + --fail-on-suspect)
# ---------------------------------------------------------------------------
tmp_dir <- tempfile("r-typeshed-obs-cli-")
dir.create(tmp_dir, recursive = TRUE)

# Deliberately broken stub for 4 stats functions + 1 accurate control (dnorm).
mutated_stub_path <- file.path(tmp_dir, "stats_mutated.json")
mutated_stub <- list(
  schema_version = "2",
  package = "stats",
  version = "0.0.1-test",
  functions = list(
    sd = list(params = list("x", "na.rm"), "return" = list(mode = "double", length = "1", na = FALSE)),
    rnorm = list(params = list("n", "mean", "sd"), "return" = list(mode = "double", length = "1", na = FALSE)),
    lm = list(params = list("formula", "data"), "return" = list(mode = "list", length = "unknown", class = list())),
    median = list(params = list("x", "na.rm", "..."), "return" = list(mode = "character", length = "1", na = TRUE)),
    dnorm = list(params = list("x", "mean", "sd", "log"), "return" = list(mode = "double", length = "unknown", na = TRUE))
  )
)
jsonlite::write_json(mutated_stub, mutated_stub_path, auto_unbox = TRUE, pretty = TRUE)
stub_before <- readLines(mutated_stub_path, warn = FALSE)

workload_path <- file.path(tmp_dir, "workload.R")
writeLines(c(
  "sd(c(1, NA_real_, 3))",
  "rnorm(5L)",
  "lm(mpg ~ wt, data = mtcars)",
  "median(1:5)",
  "dnorm(c(0, 1, 2))"
), workload_path)

json_out_path <- file.path(tmp_dir, "report.json")
rscript <- file.path(R.home("bin"), "Rscript")
cli_script <- file.path(root, "scripts", "trace_observed_types.R")

# Default run: exits 0, writes JSON to --json-out, prints human-readable report.
text_out <- suppressWarnings(system2(
  rscript,
  c(
    "--vanilla", shQuote(cli_script), "stats",
    "--no-examples",
    "--script", shQuote(workload_path),
    "--stub", shQuote(mutated_stub_path),
    "--functions", "sd,rnorm,lm,median,dnorm",
    "--json-out", shQuote(json_out_path)
  ),
  stdout = TRUE, stderr = TRUE
))
status <- attr(text_out, "status")
if (is.null(status)) status <- 0L
stopifnot(
  status == 0L,
  file.exists(json_out_path),
  any(grepl("review candidates only -- never auto-applied", text_out, fixed = TRUE)),
  any(grepl("sd ", text_out, fixed = TRUE)),
  any(grepl("rnorm ", text_out, fixed = TRUE)),
  any(grepl("lm ", text_out, fixed = TRUE)),
  any(grepl("median ", text_out, fixed = TRUE))
)

# Stub file on disk must never be modified by the harness.
stub_after <- readLines(mutated_stub_path, warn = FALSE)
stopifnot(identical(stub_before, stub_after))

parsed <- jsonlite::read_json(json_out_path)
stopifnot(
  identical(parsed$schema_version, 1L),
  identical(parsed$package, "stats"),
  identical(parsed$summary$checked_functions, 5L),
  identical(parsed$summary$clean_functions, 1L),
  identical(parsed$summary$suspect_functions, 4L),
  is.null(parsed$candidates$dnorm),
  !is.null(parsed$observations$dnorm),
  parsed$observations$dnorm$calls >= 1L
)

json_kinds <- function(cand) vapply(cand$findings, function(f) f$kind, character(1))
stopifnot("na_mismatch" %in% json_kinds(parsed$candidates$sd))
stopifnot("length_mismatch" %in% json_kinds(parsed$candidates$rnorm))
stopifnot("class_mismatch" %in% json_kinds(parsed$candidates$lm))
stopifnot("mode_mismatch" %in% json_kinds(parsed$candidates$median))

# --fail-on-suspect exits 1 when suspect candidates exist.
fail_out <- suppressWarnings(system2(
  rscript,
  c(
    "--vanilla", shQuote(cli_script), "stats",
    "--no-examples",
    "--script", shQuote(workload_path),
    "--stub", shQuote(mutated_stub_path),
    "--functions", "sd,dnorm",
    "--json",
    "--fail-on-suspect"
  ),
  stdout = TRUE, stderr = TRUE
))
fail_status <- attr(fail_out, "status")
stopifnot(identical(fail_status, 1L))
# --json stdout is still valid JSON.
parsed_stdout <- jsonlite::fromJSON(paste(fail_out, collapse = "\n"), simplifyVector = FALSE)
stopifnot(identical(parsed_stdout$summary$suspect_functions, 1L))

# Real base::nchar with accurate arg0 stub passes cleanly.
nchar_stub_path <- file.path(tmp_dir, "base_nchar.json")
jsonlite::write_json(
  list(
    schema_version = "2",
    package = "base",
    version = "0.0.1-test",
    functions = list(
      nchar = list(params = list("x", "type", "allowNA", "keepNA"), "return" = list(mode = "integer", length = "arg0", na = TRUE))
    )
  ),
  nchar_stub_path, auto_unbox = TRUE, pretty = TRUE
)
nchar_work <- file.path(tmp_dir, "nchar_work.R")
writeLines(c('nchar(c("a", "bc", "def"))', 'nchar(character(0))'), nchar_work)
nchar_out <- suppressWarnings(system2(
  rscript,
  c(
    "--vanilla", shQuote(cli_script), "base",
    "--no-examples",
    "--script", shQuote(nchar_work),
    "--stub", shQuote(nchar_stub_path),
    "--functions", "nchar",
    "--json",
    "--fail-on-suspect"
  ),
  stdout = TRUE, stderr = TRUE
))
nchar_status <- attr(nchar_out, "status")
if (is.null(nchar_status)) nchar_status <- 0L
stopifnot(nchar_status == 0L)
nchar_json <- jsonlite::fromJSON(paste(nchar_out, collapse = "\n"), simplifyVector = FALSE)
stopifnot(
  identical(nchar_json$observations$nchar$calls, 2L),
  identical(nchar_json$summary$clean_functions, 1L),
  identical(nchar_json$summary$suspect_functions, 0L)
)

# Runner setup/cleanup must not leak into observations: a script containing
# only NULL produces zero observations even when tracing base.
noop_work <- file.path(tmp_dir, "noop.R")
writeLines("NULL", noop_work)
noop_out <- suppressWarnings(system2(
  rscript,
  c("--vanilla", shQuote(cli_script), "base", "--no-examples", "--script", shQuote(noop_work), "--json"),
  stdout = TRUE, stderr = TRUE
))
noop_status <- attr(noop_out, "status")
if (is.null(noop_status)) noop_status <- 0L
stopifnot(noop_status == 0L)
noop_json <- jsonlite::fromJSON(paste(noop_out, collapse = "\n"), simplifyVector = FALSE)
stopifnot(
  identical(noop_json$summary$observed_functions, 0L),
  identical(noop_json$summary$total_calls, 0L),
  identical(noop_json$summary$suspect_functions, 0L)
)

# --json-out pointing at the input stub path must fail without modifying the stub.
overwrite_out <- suppressWarnings(system2(
  rscript,
  c(
    "--vanilla", shQuote(cli_script), "stats",
    "--no-examples",
    "--script", shQuote(noop_work),
    "--stub", shQuote(mutated_stub_path),
    "--json-out", shQuote(mutated_stub_path)
  ),
  stdout = TRUE, stderr = TRUE
))
overwrite_status <- attr(overwrite_out, "status")
stopifnot(
  !is.null(overwrite_status), overwrite_status != 0L,
  identical(readLines(mutated_stub_path, warn = FALSE), stub_before)
)
unlink(tmp_dir, recursive = TRUE)

# Sourcing scripts/trace_observed_types.R from an unrelated working directory
# (via both sys.source() and source()) and from an external driver script must
# resolve scripts/common.R relative to the sourced script itself.
ext_dir <- tempfile("rtypeshed_ext_source_")
dir.create(ext_dir)
old_wd <- getwd()
setwd(ext_dir)
tryCatch({
  expr <- sprintf(
    "e <- new.env(parent = globalenv()); sys.source(%s, envir = e); stopifnot(is.function(e$find_repo_root)); e2 <- new.env(parent = globalenv()); source(%s, local = e2); stopifnot(is.function(e2$find_repo_root))",
    deparse(cli_script), deparse(cli_script)
  )
  ext_out <- suppressWarnings(system2(rscript, c("--vanilla", "-e", shQuote(expr)), stdout = TRUE, stderr = TRUE))
  ext_status <- attr(ext_out, "status")
  stopifnot(is.null(ext_status) || ext_status == 0L)

  driver <- file.path(ext_dir, "driver.R")
  writeLines(c(
    "e <- new.env(parent = globalenv())",
    sprintf("sys.source(%s, envir = e)", deparse(cli_script)),
    "stopifnot(is.function(e$find_repo_root))"
  ), driver)
  drv_out <- suppressWarnings(system2(rscript, c("--vanilla", shQuote(driver)), stdout = TRUE, stderr = TRUE))
  drv_status <- attr(drv_out, "status")
  stopifnot(is.null(drv_status) || drv_status == 0L)

  setwd(root)
  chdir_expr <- "e <- new.env(parent = globalenv()); source('scripts/trace_observed_types.R', local = e, chdir = TRUE); stopifnot(is.function(e$find_repo_root)); e2 <- new.env(parent = globalenv()); sys.source('scripts/trace_observed_types.R', envir = e2, chdir = TRUE); stopifnot(is.function(e2$find_repo_root))"
  chdir_out <- suppressWarnings(system2(rscript, c("--vanilla", "-e", shQuote(chdir_expr)), stdout = TRUE, stderr = TRUE))
  chdir_status <- attr(chdir_out, "status")
  stopifnot(is.null(chdir_status) || chdir_status == 0L)
}, finally = {
  setwd(old_wd)
  unlink(ext_dir, recursive = TRUE)
})

cat("Real base/stats CLI integration checks passed.\n")
