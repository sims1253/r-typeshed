#!/usr/bin/env Rscript

# Verify scripts/gen_nse_observed.R: runtime promise witnesses, AST inspection,
# label-only substitute exclusion, conditional forcing, missing arguments,
# `...` forwarding, S3 dispatch, base agreement (>= 90%), worker crash
# isolation, re-exports, and the safety guard preventing writes into stubs/.

script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- if (length(script_arg)) {
  dirname(dirname(normalizePath(sub("^--file=", "", script_arg[[1L]]), mustWork = TRUE)))
} else {
  getwd()
}

stopifnot(requireNamespace("jsonlite", quietly = TRUE))
source(file.path(root, "scripts", "gen_nse_observed.R"))

expect <- function(ok, message) {
  if (!isTRUE(ok)) stop(message, call. = FALSE)
}

# 1. Normal evaluation
normal_fn <- function(x) x + 1
res_normal <- probe_function(normal_fn, "normal_fn", "base", inspect_s3 = FALSE)
expect(identical(res_normal$formals$x$classification, "normal"),
       "normal_fn(x) must classify as normal")
expect(isTRUE(res_normal$formals$x$evidence$delayed_assign_forced),
       "normal_fn(x) must force the delayedAssign sentinel")
expect(isTRUE(res_normal$formals$x$evidence$error_sentinel_forced),
       "normal_fn(x) must force the error sentinel")

# 2. Label-only deparse(substitute(x)) (forced and unforced) vs real data masking
label_fn <- function(x) {
  lbl <- deparse(substitute(x))
  list(label = lbl, value = x + 1)
}
res_label <- probe_function(label_fn, "label_fn", "base", inspect_s3 = FALSE)
expect(identical(res_label$formals$x$classification, "normal"),
       "deparse(substitute(x)) with normal evaluation must classify as normal")
expect(isTRUE(res_label$formals$x$evidence$ast_substitute),
       "label_fn(x) must record ast_substitute = TRUE")
expect(isTRUE(res_label$formals$x$evidence$ast_substitute_label_only),
       "label_fn(x) must record ast_substitute_label_only = TRUE")

pure_label_fn <- function(x) deparse(substitute(x))
res_pure_label <- probe_function(pure_label_fn, "pure_label_fn", "base", inspect_s3 = FALSE)
expect(!identical(res_pure_label$formals$x$classification, "captures_promise"),
       "unforced label-only deparse(substitute(x)) must not emit captures_promise")
expect(isTRUE(res_pure_label$formals$x$evidence$ast_substitute_label_only),
       "pure_label_fn(x) must record ast_substitute_label_only = TRUE")

mask_fn <- function(data, expr) eval(substitute(expr), data, parent.frame())
res_mask <- probe_function(mask_fn, "mask_fn", "base", inspect_s3 = FALSE)
expect(identical(res_mask$formals$data$classification, "normal"),
       "mask_fn(data) must classify as normal")
expect(identical(res_mask$formals$expr$classification, "captures_promise"),
       "mask_fn(expr) must classify as captures_promise")
expect(isTRUE(res_mask$formals$expr$evidence$data_mask_unforced),
       "mask_fn(expr) must record data_mask_unforced = TRUE")
expect(!isTRUE(res_mask$formals$expr$evidence$ast_substitute_label_only),
       "mask_fn(expr) must not be marked label-only")

# 3. Nested closure isolation: inner substitute() does not affect outer formal
nested_fn <- function(x) {
  inner <- function(x) substitute(x)
  x + 1
}
res_nested <- probe_function(nested_fn, "nested_fn", "base", inspect_s3 = FALSE)
expect(identical(res_nested$formals$x$classification, "normal"),
       "nested_fn(x) must classify as normal")
expect(!isTRUE(res_nested$formals$x$evidence$ast_substitute),
       "inner closure substitute() must not mark outer formal ast_substitute")

# 4. Call-site quoting vs caller-promise capture
for (nm in c("quote", "bquote")) {
  r <- probe_function(get(nm, envir = baseenv()), nm, "base")
  expect(identical(r$formals$expr$classification, "quoted_expression"),
         sprintf("base::%s(expr) must classify as quoted_expression", nm))
  expect(identical(r$formals$expr$evidence$forwarding_mode, "call_site_literal"),
         sprintf("base::%s(expr) must observe call_site_literal forwarding", nm))
}
for (nm in c("alist", "expression")) {
  r <- probe_function(get(nm, envir = baseenv()), nm, "base")
  expect(identical(r$formals[["..."]]$classification, "quoted_expression"),
         sprintf("base::%s(...) must classify as quoted_expression", nm))
}
res_sub <- probe_function(base::substitute, "substitute", "base")
expect(identical(res_sub$formals$expr$classification, "captures_promise"),
       "base::substitute(expr) must classify as captures_promise")
expect(identical(res_sub$formals$expr$evidence$forwarding_mode, "caller_promise"),
       "base::substitute(expr) must observe caller_promise forwarding")

res_da <- probe_function(base::delayedAssign, "delayedAssign", "base")
expect(identical(res_da$formals$x$classification, "normal"),
       "base::delayedAssign(x) must classify as normal")
expect(identical(res_da$formals$value$classification, "captures_promise"),
       "base::delayedAssign(value) must classify as captures_promise")

# 5. Conditional forcing (branching without capture stays normal)
cond_fn <- function(cond, a, b) if (cond) a else b
res_cond <- probe_function(cond_fn, "cond_fn", "base", inspect_s3 = FALSE)
expect(identical(res_cond$formals$a$classification, "normal"),
       "cond_fn(a) must classify as normal")
expect(identical(res_cond$formals$b$classification, "normal"),
       "cond_fn(b) must classify as normal")
expect(isTRUE(res_cond$formals$a$evidence$conditional_forcing),
       "cond_fn(a) must record conditional_forcing = TRUE")
expect(isTRUE(res_cond$formals$b$evidence$conditional_forcing),
       "cond_fn(b) must record conditional_forcing = TRUE")

res_ifelse <- probe_function(base::ifelse, "ifelse", "base")
expect(identical(res_ifelse$formals$yes$classification, "normal"),
       "base::ifelse(yes) must classify as normal")
expect(identical(res_ifelse$formals$no$classification, "normal"),
       "base::ifelse(no) must classify as normal")
expect(isTRUE(res_ifelse$formals$yes$evidence$conditional_forcing),
       "base::ifelse(yes) must record conditional_forcing = TRUE")
expect(isTRUE(res_ifelse$formals$no$evidence$conditional_forcing),
       "base::ifelse(no) must record conditional_forcing = TRUE")

# 6. Missing arguments: optional vs required-with-missing()-guard
miss_fn <- function(x, y) if (missing(y)) x else x + y
res_miss <- probe_function(miss_fn, "miss_fn", "base", inspect_s3 = FALSE)
expect(identical(res_miss$formals$x$classification, "normal"),
       "miss_fn(x) must classify as normal")
expect(identical(res_miss$formals$y$classification, "normal"),
       "miss_fn(y) must classify as normal")
expect(!isTRUE(res_miss$formals$x$evidence$missing_argument_ok),
       "miss_fn(x) must not be missing_argument_ok")
expect(isTRUE(res_miss$formals$y$evidence$missing_argument_ok),
       "miss_fn(y) must record missing_argument_ok = TRUE")
expect(isTRUE(res_miss$formals$y$evidence$ast_missing_check),
       "miss_fn(y) must record ast_missing_check = TRUE")

req_guard_fn <- function(x) if (missing(x)) stop("x must be supplied") else x
res_req_guard <- probe_function(req_guard_fn, "req_guard_fn", "base", inspect_s3 = FALSE)
expect(isFALSE(res_req_guard$formals$x$evidence$missing_argument_ok),
       "missing(x) guard that stops must not set missing_argument_ok = TRUE")
expect(isTRUE(res_req_guard$formals$x$evidence$ast_missing_check),
       "req_guard_fn(x) must record ast_missing_check = TRUE separately")

# 7. `...` forwarding vs capture
fwd_dots_fn <- function(...) sum(...)
res_fwd_dots <- probe_function(fwd_dots_fn, "fwd_dots_fn", "base", inspect_s3 = FALSE)
expect(identical(res_fwd_dots$formals[["..."]]$classification, "normal"),
       "fwd_dots_fn(...) must classify as normal")
expect(isTRUE(res_fwd_dots$formals[["..."]]$evidence$dots_forwarding),
       "fwd_dots_fn(...) must record dots_forwarding = TRUE")

cap_dots_fn <- function(data, ...) eval(substitute(list(...)), data, parent.frame())
res_cap_dots <- probe_function(cap_dots_fn, "cap_dots_fn", "base", inspect_s3 = FALSE)
expect(identical(res_cap_dots$formals[["..."]]$classification, "captures_promise"),
       "cap_dots_fn(...) must classify as captures_promise")

# 8. S3 dispatch (subset, transform, with, within, t.test) and honest per-method evidence
res_subset <- probe_function(base::subset, "subset", "base")
expect(isTRUE(res_subset$s3_generic), "base::subset must be detected as s3_generic")
expect("subset.data.frame" %in% unlist(res_subset$s3_methods_inspected),
       "base::subset must inspect subset.data.frame")
expect(identical(res_subset$formals$subset$classification, "captures_promise"),
       "base::subset(subset) must classify as captures_promise via S3 dispatch")
expect(identical(res_subset$formals$select$classification, "captures_promise"),
       "base::subset(select) must classify as captures_promise via S3 dispatch")
expect(is.na(res_subset$formals$subset$evidence$delayed_assign_forced) &&
       is.na(res_subset$formals$subset$evidence$data_mask_unforced) &&
       is.na(res_subset$formals$subset$evidence$missing_argument_ok),
       "S3-only formal must leave unprobed generic witness fields NA")
expect("subset.data.frame" %in% unlist(res_subset$formals$subset$evidence$s3_method_evidence),
       "S3-only formal must cite contributing S3 methods")

res_transform <- probe_function(base::transform, "transform", "base")
expect(isTRUE(res_transform$s3_generic), "base::transform must be detected as s3_generic")
expect(identical(res_transform$formals[["..."]]$classification, "captures_promise"),
       "base::transform(...) must classify as captures_promise via S3 dispatch")

res_with <- probe_function(base::with, "with", "base")
expect(isTRUE(res_with$s3_generic), "base::with must be detected as s3_generic")
expect(identical(res_with$formals$expr$classification, "captures_promise"),
       "base::with(expr) must classify as captures_promise via S3 dispatch")

res_within <- probe_function(base::within, "within", "base")
expect(isTRUE(res_within$s3_generic), "base::within must be detected as s3_generic")
expect(identical(res_within$formals$expr$classification, "captures_promise"),
       "base::within(expr) must classify as captures_promise via S3 dispatch")

res_ttest <- probe_function(stats::t.test, "t.test", "stats")
expect(isTRUE(res_ttest$s3_generic), "stats::t.test must be detected as s3_generic")
expect("t.test.formula" %in% unlist(res_ttest$s3_methods_inspected),
       "stats::t.test must inspect t.test.formula")
expect(identical(res_ttest$formals$subset$classification, "captures_promise"),
       "stats::t.test(subset) must classify as captures_promise via t.test.formula")

# 9. Acceptance check: full curated base.json eval set (all 19 functions across
#    base + stats) plus package:base raw >= 90% agreement.
curated_base_fns <- names(Filter(
  function(f) !is.null(f$eval) && length(f$eval) > 0L,
  jsonlite::read_json(file.path(root, "stubs", "base", "base.json"), simplifyVector = FALSE)$functions
))
curated_report <- generate_nse_report(
  "base", root, functions = curated_base_fns, include_standard = TRUE, isolate = FALSE
)
c_comp <- curated_report$summary$stub_comparison
expect(identical(c_comp$curated_eval_entries, 36L),
       "full curated base.json check must cover all 36 curated eval entries")
expect(identical(c_comp$curated_eval_agreed, 28L),
       sprintf("expected 28/36 raw agreed on full curated base.json set, got %d",
               c_comp$curated_eval_agreed))
expect(identical(c_comp$disagreements_count, 0L),
       sprintf("expected 0 unexplained disagreements on full curated base.json set, got %d",
               c_comp$disagreements_count))
expect(identical(c_comp$documented_exceptions_count, 8L),
       "the 8 formula-interface entries must be recorded as documented exceptions")
expect(identical(curated_report$functions$aov$formals$subset$evidence$s3_method_evidence, list()) &&
       "stats::lm" %in% unlist(curated_report$functions$aov$formals$subset$evidence$delegate_evidence) &&
       !is.null(curated_report$functions$aov$match_call_delegates[["stats::lm"]]$formals$subset),
       "aov(subset) must cite stats::lm under delegate_evidence and retain delegate per-formal evidence")

# Preserving original forcing witness alongside data-mask witness (S11)
hybrid_mask_fn <- function(.data = NULL, expr) {
  if (is.null(.data)) expr else eval(substitute(expr), .data, parent.frame())
}
res_hybrid <- probe_function(hybrid_mask_fn, "hybrid_mask_fn", "base", inspect_s3 = FALSE)
expect(identical(res_hybrid$formals$expr$classification, "captures_promise") &&
       isTRUE(res_hybrid$formals$expr$evidence$data_mask_unforced) &&
       isTRUE(res_hybrid$formals$expr$evidence$delayed_assign_forced),
       "data-mask witness must preserve original unmasked forcing witness results")

base_only_report <- generate_nse_report(
  "base", root, stub_only = TRUE, include_standard = FALSE, isolate = FALSE
)
b_comp <- base_only_report$summary$stub_comparison
expect(b_comp$curated_eval_agreement_rate >= 0.90,
       sprintf("package:base curated eval agreement (%.2f%%) must be >= 90%%",
               100 * b_comp$curated_eval_agreement_rate))
expect(b_comp$all_stub_formals_agreement_rate >= 0.90,
       sprintf("package:base all-stub-formals agreement (%.2f%%) must be >= 90%%",
               100 * b_comp$all_stub_formals_agreement_rate))
expect(identical(base_only_report$provenance$package, "base"),
       "report provenance must record package")
expect(nzchar(base_only_report$provenance$package_version),
       "report provenance must record package_version")
expect(nzchar(base_only_report$provenance$r_version),
       "report provenance must record r_version")
expect(!is.null(base_only_report$provenance$probe_inputs$sentinel_symbol),
       "report provenance must record probe_inputs")

# 10. Tidyverse .data data-masking and re-export provenance (dplyr / rlang)
if (requireNamespace("dplyr", quietly = TRUE)) {
  dp_rep <- generate_nse_report(
    "dplyr", root, functions = c("filter", "mutate", "quo", "enquo"), isolate = FALSE
  )
  expect(identical(dp_rep$functions$filter$formals[["..."]]$classification, "captures_promise"),
         "dplyr::filter(...) must classify as captures_promise")
  expect(identical(dp_rep$functions$mutate$formals[["..."]]$classification, "captures_promise"),
         "dplyr::mutate(...) must classify as captures_promise")
  expect(identical(dp_rep$functions$quo$source_package, "rlang") &&
         identical(dp_rep$functions$quo$formals$expr$classification, "quoted_expression"),
         "dplyr::quo re-export must resolve with rlang provenance and quoted_expression")
  expect(identical(dp_rep$functions$enquo$source_package, "rlang") &&
         identical(dp_rep$functions$enquo$formals$arg$classification, "captures_promise"),
         "dplyr::enquo re-export must resolve with rlang provenance and captures_promise")
}

# 11. CLI stdout smoke test, --output file, worker crash isolation, and stubs/ guard
rscript <- file.path(R.home("bin"), "Rscript")
gen_script <- file.path(root, "scripts", "gen_nse_observed.R")

cli_out <- system2(
  rscript,
  c("--vanilla", shQuote(gen_script), "base", "--functions", "quote"),
  stdout = TRUE, stderr = TRUE
)
expect(is.null(attr(cli_out, "status")), "CLI stdout run must exit 0")
parsed_cli <- jsonlite::fromJSON(paste(cli_out, collapse = "\n"), simplifyVector = FALSE)
expect(identical(parsed_cli$functions$quote$formals$expr$classification, "quoted_expression"),
       "CLI stdout JSON must classify quote(expr) as quoted_expression")

tmp_review <- tempfile("nse-observed-review-", fileext = ".json")
on.exit(unlink(tmp_review), add = TRUE)
file_status <- system2(
  rscript,
  c("--vanilla", shQuote(gen_script), "base", "--functions", "delayedAssign",
    "--output", shQuote(tmp_review)),
  stdout = TRUE, stderr = TRUE
)
expect(is.null(attr(file_status, "status")) && file.exists(tmp_review),
       "--output must write JSON report to the review file")
parsed_file <- jsonlite::read_json(tmp_review, simplifyVector = FALSE)
expect(identical(parsed_file$functions$delayedAssign$formals$value$classification, "captures_promise"),
       "--output JSON must classify delayedAssign(value) as captures_promise")

# Worker isolation: rlang::node_caar segfaults if called with numeric 1, so the
# isolated CLI run must survive and classify node_caar as unknown while still
# probing sibling functions.
if (requireNamespace("rlang", quietly = TRUE)) {
  tmp_rlang <- tempfile("nse-observed-rlang-", fileext = ".json")
  on.exit(unlink(tmp_rlang), add = TRUE)
  rlang_status <- system2(
    rscript,
    c("--vanilla", shQuote(gen_script), "rlang", "--functions", "quo,node_caar,enquo",
      "--output", shQuote(tmp_rlang)),
    stdout = TRUE, stderr = TRUE
  )
  expect(is.null(attr(rlang_status, "status")) && file.exists(tmp_rlang),
         "isolated rlang run must survive node_caar crash")
  parsed_rlang <- jsonlite::read_json(tmp_rlang, simplifyVector = FALSE)
  expect(identical(parsed_rlang$functions$node_caar$formals$x$classification, "unknown") &&
         identical(parsed_rlang$functions$node_caar$formals$x$evidence$runtime_status, "crashed_or_timed_out"),
         "crashed probe must record unknown / crashed_or_timed_out")
  expect(identical(parsed_rlang$functions$quo$formals$expr$classification, "quoted_expression"),
         "sibling functions must still be probed after worker bisection")
}

# Safety guard: refuse absolute, fresh relative, dangling symlink, and --worker
# paths targeting stubs/.
old_wd <- setwd(root)
on.exit(setwd(old_wd), add = TRUE)
dangling_target <- file.path(root, "stubs", "base", "dangling_target.json")
dangling_link <- tempfile("nse-dangling-link-", fileext = ".json")
on.exit(unlink(c(dangling_link, dangling_target)), add = TRUE)
stopifnot(file.symlink(dangling_target, dangling_link))

for (forbidden_target in c(
  file.path(root, "stubs", "base", "should_never_be_written.json"),
  file.path("stubs", "base", "review-missing.json"),
  file.path("nonexistent_dir", "..", "stubs", "base", "dotdot.json"),
  dangling_link
)) {
  guard_out <- suppressWarnings(system2(
    rscript,
    c("--vanilla", shQuote(gen_script), "base", "--functions", "quote",
      "--output", shQuote(forbidden_target)),
    stdout = TRUE, stderr = TRUE
  ))
  expect(!is.null(attr(guard_out, "status")) && attr(guard_out, "status") != 0L,
         sprintf("gen_nse_observed.R must refuse --output %s", forbidden_target))
  expect(any(grepl("never writes into stubs/", guard_out, fixed = TRUE)),
         "refusal message must explain that stubs/ is never written directly")
}
expect(!file.exists(file.path(root, "stubs", "base", "should_never_be_written.json")) &&
       !file.exists(file.path(root, "stubs", "base", "review-missing.json")) &&
       !file.exists(dangling_target),
       "no forbidden target inside stubs/ may be created")

worker_in <- tempfile("nse-worker-guard-in-", fileext = ".rds")
on.exit(unlink(worker_in), add = TRUE)
saveRDS(list(package = "base", functions = "quote", include_standard = FALSE), worker_in)
worker_forbidden <- file.path("stubs", "base", "worker_forbidden.rds")
worker_guard <- suppressWarnings(system2(
  rscript,
  c("--vanilla", shQuote(gen_script), "--worker", shQuote(worker_in), shQuote(worker_forbidden)),
  stdout = TRUE, stderr = TRUE
))
expect(!is.null(attr(worker_guard, "status")) && attr(worker_guard, "status") != 0L &&
       !file.exists(worker_forbidden),
       "--worker must also refuse output paths inside stubs/")

cat(sprintf(
  "NSE observed candidate generator verified (full base.json curated eval: %d/%d agreed + %d documented formula exceptions = %.1f%%; package:base curated: %.1f%% [%d/%d], all formals: %.1f%% [%d/%d]).\n",
  c_comp$curated_eval_agreed,
  c_comp$curated_eval_entries,
  c_comp$documented_exceptions_count,
  100 * c_comp$curated_eval_agreement_excluding_exceptions,
  100 * b_comp$curated_eval_agreement_rate,
  b_comp$curated_eval_agreed,
  b_comp$curated_eval_entries,
  100 * b_comp$all_stub_formals_agreement_rate,
  b_comp$all_stub_formals_agreed,
  b_comp$all_stub_formals
))
