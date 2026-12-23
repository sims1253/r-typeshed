# Changelog

## [Unreleased]

### Package updates

- Record `jsonlite` 2.1.0 in `upstream-versions.json` (from 2.0.0) and
  update the inventory test pin and `pinned_versions.R`; no export or
  formal changes.

## [0.9.1] - 2026-12-20

Data-revision release: updates `cmdstanr` (1.0.0), `dbplyr` (2.6.1), `purrr`
(1.3.0), `shiny` (1.16.0 and 1.16.1), and `Matrix` (1.7-8) export and
parameter inventories. No schema changes.

### Package updates

- Record `shiny` 1.16.1 in `upstream-versions.json` (from 1.16.0) and
  update the inventory test pin; no export or formal changes.

- Update `cmdstanr` (`0.0.2`, upstream 1.0.0): add the 32 missing exported
  functions, update `cmdstan_model` and `cmdstanr_example` formals for
  1.0.0, remove the non-exported `compile` entry (replaced by
  `compile_stan_file`, typed as returning a length-1 non-missing character
  path).

- Update `dbplyr` (`0.0.2`, upstream 2.6.1): add 191 missing exported
  functions from `dbplyr` 2.6.1 while preserving existing curated entries.

- Update `purrr` (`0.0.7`, upstream 1.3.0): add the optional `.progress`
  parameter to `compact`, `discard`, `keep`, `imodify`, `lmap`, `lmap_at`,
  `lmap_if`, `map_if`, `modify`, `modify2`, `modify_at`, and `modify_if`,
  and bump the inventory test pin.

- Update `shiny` (`0.0.4`, upstream 1.16.0): add the optional `placeholder`
  parameter to `numericInput` and `updateNumericInput` and bump the
  inventory test pin.

- Record `Matrix` 1.7-8 in `upstream-versions.json` (from 1.7-7) and update
  the inventory test pin; no export or formal changes.

## [0.9.0] - 2026-12-14

Completeness, generic/assertion contracts, and provenance release for `ry`
0.16.0: emits the per-package `standard_packages` ownership index across all
seven standard R packages (`base` 0.0.43, reference R 4.6.2), completes export
and lazydata inventories for `dplyr`, `purrr`, `tidyr`, `recipes`, `bayesplot`,
`posterior`, `brms`, `shiny`, `generics`, and `carrier`, fixes
`base::match.arg()` formals and return length, pilots `checkmate_assert` /
`vctrs_assert` assertion provenance and claim-specific `"audited"` provenance,
and adds the embedded `SpecialCallProvenance` consumer CI gate.

### Package updates

- Advance `.github/ry-consumer` to `cb64424b` (`ry` 0.16 schema support) and
  document `standard_packages`, claim-specific `provenance`, and generalized
  `checkmate_assert` / `vctrs_assert` assertions in `schema/SCHEMA.md`.

- Emit the per-package `standard_packages` ownership index (`exports`,
  `lazydata`, and `internals` across `base`, `datasets`, `grDevices`,
  `graphics`, `methods`, `stats`, and `utils`) in `stubs/base/base.json`
  (`0.0.43`) via `scripts/gen_standard_globals.R` (and enforce freshness in
  `--check`), paired with `tests/inference/embedded/standard-packages-clean.R`
  (#183).

- Add `checkmate` (`0.0.2`, 14 `assert_*` functions) and `vctrs` (`0.0.5`,
  `vec_assert` and `vec_check_size`) assertion provenance pilots using
  `checkmate_assert` and `vctrs_assert`, pinned in `tests/checkmate.R`,
  `tests/vctrs.R`, and `tests/inference/checkmate-vctrs-assertions-{clean,diag}.R`
  (#181).

- Add claim-specific `"provenance": {"return": "audited"}` pilot on all
  example-audited entries in `base` (`0.0.43`, 54 functions), `mirai` (`0.0.4`,
  `status`), and `vctrs` (`0.0.5`, 4 functions), and expand pinned return
  examples in `examples/base.json` (+15 functions) and `examples/vctrs.json`
  (4 functions) (#182).

- Complete export and lazydata inventories for `dplyr` 0.0.3 (283 functions,
  6 datasets including `.data`, `starwars`, and `storms`, plus `intersect`,
  `union`, `setdiff`, `setequal`, `symdiff`, and `if_else` with `...`),
  `purrr` 0.0.6 (184 functions), `tidyr` 0.0.2 (70 functions, 19 lazydata
  datasets), and `recipes` 0.0.2 (204 functions), while keeping `partial`
  false so attaching these packages does not suppress `RY010` (#180). Verified
  by `tests/dplyr.R`, `tests/purrr.R`, `tests/tidyr.R`, `tests/recipes.R`, and
  `tests/inference/generics-setops-clean.R`.

- Fix `base::match.arg` in `base` 0.0.42: declare the full formal list
  `arg` (required), `choices` (optional), and `several.ok` (default), and
  relax the return contract from unconditional `length: "1", na: false` to
  `length: "unknown", na: true` (`several.ok = TRUE` can return length > 1,
  and `match.arg(NULL, character(0))` returns `NA_character_`; part of #181).
  Pinned in `examples/base.json`, `tests/base_lengths.R`,
  `tests/inference/match-arg-clean.R`, and `tests/inference/dump-match-arg.R`.

- Record `vctrs` 0.7.4 and update the inventory test pin. The exported
  functions and their formal names are unchanged.

- Record `Matrix` 1.7-7 in `upstream-versions.json` (from 1.7.6); no
  export or formal changes. The export set, every exported function's
  formals and defaults, and the lazy datasets match 1.7.6 exactly;
  `tests/Matrix.R` now pins 1.7.7.

- Record `ggplot2` 4.0.5 in `upstream-versions.json` (from 4.0.3); no
  export or formal changes. The export set, every exported function's
  formals and defaults, and the lazy datasets match 4.0.3 exactly, and
  `tests/ggplot2.R` passes against 4.0.5.

- Update the curl stub to 0.0.2 for curl 8.3.0. The new `curl_ready(con)`
  requires a connection and returns one non-missing logical value.

- Record `curl` 8.2.0 in `upstream-versions.json` (from 8.0.0); no export
  or formal changes. The export set and every exported function's formals
  and defaults match 8.0.0 exactly; `tests/curl.R` now pins 8.2.0.

- Move the reference R release to 4.6.2: `base` and `grid` in
  `upstream-versions.json` (from 4.6.1) and the CI `r-version` move
  together, as `.github/workflows/ci.yml` requires. Between the R 4.6.1 and
  4.6.2 sources, `src/library/base/R` and `src/library/grid` are unchanged;
  `stats` only registers new `MPLfree1way` S3 methods, which add no exports.
  CI's `gen_standard_globals.R --check` confirms the base inventory under
  4.6.2.

- Refresh `covr` to stub revision 0.0.2 against covr 4.1.0
  (`upstream-versions.json` moves from 4.0.0): add the nine new
  instrumentation exports `base_r_code_coverage`, `base_r_compiled_coverage`,
  `base_r_exclusions`, `instrument_base_r`, `instrument_packages`,
  `local_instrumented_packages`, `trace_coverage`, `uninstrument_base_r`, and
  `uninstrument_packages`. Every formal without a default is forced by its
  body and stays required. Curated returns: `base_r_exclusions()` is a
  named `list<len=3>`, `instrument_base_r()` an invisible `list<len=4>`,
  `instrument_packages()` and `local_instrumented_packages()` a logical
  vector with one element per package (`length: "arg0"`, `na: false`),
  `uninstrument_base_r()` returns `NULL`, and `uninstrument_packages()`
  returns `packages` (`"arg0"`). The coverage runners
  (`base_r_code_coverage`, `base_r_compiled_coverage`, `trace_coverage`) stay
  opaque like the existing runners. Existing formals, the
  `colorblind_palette` dataset, and the 13 S3 registrations are unchanged.
  `tests/covr.R` now pins covr 4.1.0 and the new returns and requiredness,
  and `dump-covr` pins `base_r_exclusions()` and `instrument_packages()`.

- Update the partial shiny stub to 0.0.3 for shiny 1.15.0. Add 265
  functions and expand 12 testing, reactive and rendering signatures.
  Preserve expression capture and injected bindings, keep `deleteFile`
  optional in `renderImage`, and describe cache keys, event expressions,
  dynamic dots and selected function, logical and null returns.

- Record `mirai` 2.7.4 in `upstream-versions.json` (from 2.7.3); no export or
  formal changes. The flagged `everywhere`, `mirai`, and `try_mirai`
  signatures are unchanged, and `.expr` remains required: each still errors
  with "missing expression" when it is omitted. `tests/mirai.R` now pins
  2.7.4.

- Record `survival` 3.8-13 in `upstream-versions.json` (from 3.8-12); no
  export or formal changes, so the stub stays at revision 0.0.3. The 3.8-13
  R sources change only function bodies (`clabel` and variable-attribute
  preservation in `coxph`/`fromtimeline`, `plot.survfit`/`lines.survfit`
  `xmax` handling, a `survfitAJ` index fix). None of them makes an
  optional formal required (`lines.survfit` still handles a missing
  `xmax`), so the deliberate `"required": false` flags from revision 0.0.2
  stay valid. The generator's
  `survfit` note (`formula, ...`) reports the generic's real formals; the
  stub keeps `survfit.formula`'s complete order on purpose so positional
  arguments and the data-mask contract follow the formula method (see the
  0.0.2 correction of the curated survival signatures).

- Refresh `future` to stub revision 0.0.3 against future 1.83.0
  (`upstream-versions.json` moves from 1.76.0): `availableCores` and
  `availableWorkers` gain `threadsPerWorker` between `default` and `which`,
  matching R's formal order, so the sixth positional argument is now
  `threadsPerWorker` rather than `which`. Both are re-exports from
  parallelly, which added the formal in 1.50.0 (future 1.83.0 only requires
  parallelly >= 1.48.0, so older parallelly installs still lack it). The
  new formal has a default and neither entry carries positional `eval` or
  callback metadata, so no other metadata moves. No other export or formal
  changed; returns stay `{opaque, unknown, na: true}`.

- Refresh `bayesplot` to stub revision 0.0.2 against bayesplot 1.17.0
  (`upstream-versions.json` moves from 1.16.0). Add the 167 missing exported
  functions with generated formals and opaque returns. The stub now lists all
  175 exports, so drop `"partial": true`. Replace the abbreviated `(x, ...)` and
  `(y, yrep, ...)` params of `mcmc_areas`, `mcmc_dens`, `mcmc_hist`,
  `mcmc_trace`, `ppc_dens_overlay`, `ppc_hist`, `ppc_scatter`, and `ppc_stat`
  with their full 1.17.0 formal lists. `x`, `y`, and `yrep` are required
  because each call errors without them. Their curated `ggplot` returns are
  unchanged. The PIT plots accept a precomputed `pit` instead of draws, so
  `y`, `yrep`, and (for `ppc_loo_pit`) `lw` are optional
  (`"required": false, "default": false`) in `ppc_loo_pit`,
  `ppc_loo_pit_data`, `ppc_loo_pit_ecdf`, `ppc_loo_pit_overlay`,
  `ppc_loo_pit_qq`, `ppc_pit_ecdf`, and `ppc_pit_ecdf_grouped`. Each call
  succeeds with only `pit`, plus `group` for `ppc_pit_ecdf_grouped`, where
  `group` stays required.

- Refresh `posterior` to stub revision 0.0.2 against posterior 1.8.1
  (`upstream-versions.json` moves from 1.7.0) and complete its export
  inventory: add the 125 missing exported functions as generated entries
  (opaque returns with `na: true`) and the two exported S4 method tables
  (`.__T__diag:base`, `.__T__drop:base`) under `datasets`, then drop
  `"partial": true`. Correct the curated signatures to the real formals with
  full `RY090` metadata while keeping their return metadata:
  `as_draws_df(x, ...)` (was `.x`), `summarise_draws(.x, ...)` and
  `summarize_draws(.x, ...)` (were `x`), and add the trailing `...` to
  `extract_variable()`, `extract_variable_matrix()`, `nvariables()`, and
  `variables()`. `variables()`, `nvariables()`, `chain_ids()`, `draw_ids()`,
  `iteration_ids()`, and `reserved_variables()` keep `x` optional
  (`"required": false`), because calling them without `x` dispatches to
  their `NULL` methods and succeeds in R. Widen the returns to match those
  `NULL` paths: `variables()` returns a `character`-or-`null` union
  (`variables(NULL)` is `NULL`), and `nvariables()`, `nchains()`,
  `ndraws()`, and `niterations()` return a scalar `integer`-or-`double`
  union, because the `NULL` methods return double `0` and `niterations()`
  returns a double for `draws_matrix` and `draws_rvars` objects.

- Record brms 2.24.1. The saved-fit paths in `brm` and `brm_multiple`
  and the formula helpers that capture expressions still allow omitted
  arguments, so the existing signatures stand.

- Refresh `brms` to stub revision 0.0.2 against brms 2.24.0
  (`upstream-versions.json` moves from 2.23.0): add the 326 missing exported
  functions with generated formals and unknown returns. `brm` now lists its
  full 2.24.0 formal sequence; `formula` and `data` are marked
  `"required": false, "default": false` because `brm(fit = <brmsfit>)` and
  `brm(file = ...)` return without forcing them; `brm_multiple()` gets the
  same flags because a saved `file` fit returns early. `posterior_linpred` gains
  `transform` to match the re-exported `rstantools` generic
  `(object, transform, ...)`. The unexported `fitted.brmsfit` moves from
  `functions` to `s3_methods` (`fitted`/`brmsfit`). Formula helpers that only
  `substitute()` their argument and do not error when it is omitted (`cs`,
  `cse`, `mo`, `me`, `constant`, and the `resp_*` addition terms) mark that
  argument non-required. Generated formals were cross-checked against the
  brms 2.24.0 source tarball.

### New stubs

- Add `generics` 0.0.1 covering all 39 callable exports in `generics` 0.1.4
  (including `intersect`, `union`, `setdiff`, and `setequal` with `...`),
  recorded in `upstream-versions.json` and pinned by `tests/generics.R` (#180).

- Add carrier 0.0.1 with its complete export inventory from carrier 0.4.0
  (`upstream-versions.json` moves from 0.3.0.4): `crate(.fn, ...,
  .parent_env, .error_arg, .error_call)` with only `.fn` required, and
  `is_crate(x)`, plus the registered `print.crate` S3 method (returns its
  argument invisibly, `"arg0"`). `crate()` returns `function<len=1>` with
  class `crate` and `na: false`: every non-error path (function literal,
  formula, existing closure, namespace function, primitive, existing crate)
  ends in `new_crate()`. `is_crate()` returns `logical<len=1>`, `na: false`
  (`inherits()`). `tests/carrier.R` pins carrier 0.4.0 against live R
  (exports, formals, requiredness, S3 registrations, and each `crate()`
  input path), and `carrier-clean`/`carrier-diag`/`dump-carrier` pin
  inference.

### CI and tooling

- Add an embedded/vendored consumer check (`scripts/embedded_inference_gate.sh`
  and the `embedded-consumer` job in `.github/workflows/ci.yml`) that builds
  the pinned `ry` consumer with candidate `stubs/` vendored into
  `crates/ry-typeshed/vendor/` and runs `tests/inference/embedded/` without
  `--typeshed` so `SpecialCallProvenance::Proven` code paths are exercised.
  Covers special forms (`local("a") + 1L`), assertion provenance
  (`rlang::check_bool()`), network effects (`RY124` on top-level
  `utils::download.file()`), and candidate-stub version drift, plus a live
  divergence witness proving `--typeshed` suppresses `SpecialCallProvenance`
  (#184).

## [0.8.1] - 2026-12-06

Data-revision bug-fix release: keeps the unforced `stage`/`when`/`what`
arguments of `lifecycle::signal_stage()`, `signal_experimental()`, and
`signal_superseded()` optional so `ry` does not emit false-positive `RY091`
warnings. No schema changes.

### Function semantics

- Fix `lifecycle` 0.0.3 signaller formal metadata: mark `signal_stage(stage, what)`,
  `signal_experimental(when, what)`, and `signal_superseded(when, what)` as
  non-required (`"required": false, "default": false`). In `lifecycle` 1.0.5,
  `signal_stage()` is a no-op returning `invisible()` and the deprecated
  signallers forward without forcing `when` or `what`, so omitting them
  succeeds in R. Keeping explicit `"default": false` preserves `RY090`
  unknown-argument checking while preventing false-positive `RY091`. Pinned in
  `tests/lifecycle.R` and `tests/inference/lifecycle-signallers-{clean,diag}.R`.

## [0.8.0] - 2026-12-06

Stub and verification tooling release: updates `S7` to 1.0.1 and refreshes
`lifecycle` 1.0.5 with full `RY090` parameter metadata and audited contracts,
drops false `length: "arg0"` claims on `base::substring()` and
`purrr::list_modify()`, and adds pinned R-executed return examples, the
argument-recycling audit, the unified test runner, the offline observed-type
harness, and the NSE promise-witness candidate generator. No schema changes.

### Tooling

- Add an offline observed-type harness (`scripts/trace_observed_types.R`) that
  traces installed package examples, tests, or custom R scripts with
  `base::trace()` exit hooks and diffs observed return `typeof`, `class`,
  `length` (including `argN` relative lengths), `anyNA`, and `is.null` against
  stub return contracts to emit structured JSON and human-readable review
  candidates without ever auto-applying diffs, with unit and CLI integration
  tests in `tests/observed_types.R` (#115; optional OOPSLA'20 corpus bootstrap
  tracked separately in #160).
- Add `scripts/gen_nse_observed.R` to generate NSE (`eval`) metadata candidates
  from GNU R runtime promise witnesses (`delayedAssign` forcing sentinels,
  error-on-eval sentinels, differential data-mask probes, and call-site vs
  caller-promise forwarding wrappers) combined with closure AST inspection
  (`substitute`, `match.call`, `sys.call`, distinguishing label-only
  `deparse(substitute(x))` from real capture) and S3 method dispatch (#121).
  Emits a structured JSON candidate report with provenance, per-formal
  evidence, stub disagreements, and unannotated candidates to stdout or a
  review file, and refuses to write into `stubs/` directly. `tests/nse_observed.R`
  covers conditional forcing, missing arguments, `...` forwarding, S3 dispatch,
  and verifies >= 90% agreement against curated `base` `eval` entries.
- Add a unified test and audit runner (`scripts/run_tests.R`, with
  `--suite required|drift|all` and `--list`) wired into CI to auto-discover
  `tests/*.R` and run the configured repo audits, plus a mechanical
  `length: argN` argument-recycling audit (`scripts/audit_arg_recycling.R`)
  with unit tests in `tests/test_runner.R` and `tests/arg_recycling.R` (#142).
- Fix `.github/workflows/update-typeshed.yml` and switch it to a daily capped
  round-robin (default 4 packages per run, oldest-updated stubs first,
  excluding open automation drafts before capping), bump `r-lib/actions` to
  `v2.14.0`, and share a single prebuilt `ry` consumer binary via
  `scripts/fetch_ry.sh` with SHA-256 verification and source-build fallback
  (#151).

### Function semantics

- Add pinned, R-executed return examples under `examples/<pkg>.json` (schema in
  `schema/examples.schema.json`) and a mechanical audit
  `scripts/audit_return_examples.R` wired into `scripts/run_tests.R --suite required`
  (#114). Each example evaluates in a fresh `Rscript --vanilla` subprocess and
  checks both the example's `expect` (`typeof`, `class`, `length`, `anyNA`,
  `is_null`) and the stub's declared `return`, `return_length`, and
  `return_mode` contracts against live R. Initial corpus covers 38 high-reach
  `base`/`stats`/`utils` functions and `mirai::status`, with mutation
  self-tests in `tests/return_examples.R`.
- Drop the false `length: "arg0"` claims on `base::substring()` (`base` 0.0.41)
  and `purrr::list_modify()` (`purrr` 0.0.5) after the new mechanical
  argument-recycling audit (`scripts/audit_arg_recycling.R`) caught that
  `substring()` recycles `first`/`last` and `list_modify()` grows when `...`
  supplies new named elements (#142).
- Refresh `lifecycle` stub to 0.0.2 against `lifecycle` 1.0.5: add explicit
  `required` / `default` parameter metadata across all parameterized exports so
  `ry` enables `RY090` unknown-argument checks on every non-variadic
  parameterized call (e.g. catching invalid `always = TRUE` on
  `deprecate_stop()` and unknown arguments on `is_present()`), add
  `no_return: true` on `deprecate_stop()`, `injection: {"expr": "full"}` on
  `expect_defunct()` and `expect_deprecated()`, audited return contracts on
  `badge()`, `is_present()`, `last_lifecycle_warnings()`,
  `pkg_lifecycle_statuses()`, and `signal_*()`, and register
  `print.lifecycle_warnings` in `s3_methods` (#152).
- Update the `S7` stub to 0.0.3 with the full export inventory from `S7` 1.0.1
  (50 functions and 25 `class_*` values): add the 18 new 1.0.x exports (including `:=` with
  `eval: {"lhs": "quoted_symbol", "rhs": "quoted_expression"}` and
  `scope_effect: "unknown_bindings"`, `convert_lazy`, `deprecated_class`,
  `deprecated_generic`, `deprecated_property`, `new_external_class`,
  `prop_info`, `S4_contains`, and the `S7_*` introspection/lifecycle helpers)
  and refresh changed formals on `check_is_S7`, `new_object` (`.parent` ->
  `_parent`), `new_S3_class`, and `set_props` (`object` -> `_object`) (#150).
  Remove the temporary `haven@2.5.5` CI pin now that `S7` 1.0.1 satisfies
  `haven` 2.6.0's `S7 (>= 1.0.0)` requirement. `tests/S7.R` pins `S7` 1.0.1
  against live R.

## [0.7.3] - 2026-12-05

Data-revision release: completes the `R6` export inventory and drops false exact
class and fixed length claims on `stats::lm()`, `stats::aov()`, and `stats::glm()`.
No schema changes.

### Function semantics

- Complete `R6` 0.0.2 with its full export inventory from `R6` 2.6.1 (`R6Class`,
  `is.R6`, `is.R6Class`), its registered S3 methods, and drop its `"partial": true`
  marker so `library(R6); Thing <- R6Class(...)` keeps the search path closed for
  ry's R6 member and arity checks (#148). `tests/R6.R` pins `R6` 2.6.1 against
  live R.
- Drop exact closed `class` vectors and fixed `length` claims from `stats::lm()`,
  `stats::aov()`, and `stats::glm()` (`base` 0.0.40), keeping `mode = "list"`,
  `length = "unknown"`, and `na = false` (#147). Multi-response `lm()` returns
  `c("mlm", "lm")`, `aov()` returns `c("aov", "lm")`, `c("maov", "aov", "mlm", "lm")`,
  or `c("aovlist", "listof")` for `Error()` strata, `method = "model.frame"` returns
  a `data.frame`, and list length varies with `x = TRUE` / `model = FALSE`.
  `tests/model_fit_returns.R` pins these contracts against live R.

## [0.7.2] - 2026-12-01

Data-revision release: completes the `vctrs` export inventory and fixes
`base::Sys.getenv()` return length for empty inputs. No schema changes.

### Function semantics

- Complete `vctrs` 0.0.4 with its full export inventory from `vctrs`
  0.7.3 (200 exported functions) and drop its `"partial": true` marker.
  Many tidyverse packages (`purrr`, `dplyr`, `tidyr`, `ggplot2`,
  `tibble`) whole-package `import(vctrs)`, so a complete inventory keeps
  `RY010` active on typos and preserves strict `stopifnot()` scalar
  proofs (sims1253/ry#945). The 11 existing curated entries keep their
  contracts; newly added inventory entries list formal names only, with
  `"injection": {"...": "splice"}` on the 11 additional dynamic-dots
  helpers (`df_list`, `list_of`, `vec_cbind`, `vec_expand_grid`,
  `vec_interleave`, `vec_pall`, `vec_pany`, `vec_ptype_common`,
  `vec_ptype_show`, `vec_rbind`, `vec_type_common`). `tests/vctrs.R`
  pins `vctrs` 0.7.3 against live R.
- Fix `base::Sys.getenv()` (`base` 0.0.39) return length from `"arg0"`
  to `"unknown"`: in GNU R, `Sys.getenv(character(0))` returns all
  environment variables rather than a zero-length character vector.
  Pinned with a live-R witness in `tests/base_lengths.R`.

## [0.7.1] - 2026-11-28

Data-revision release: completes the testthat export inventory. No schema
changes.

### Function semantics

- Complete testthat 0.0.3 with its full export inventory from testthat
  3.3.2: 187 functions and the 20 exported R6 reporter generators
  (`ProgressReporter`, `CheckReporter`, ...) under `datasets`, and drop its
  `"partial": true` marker. ry attaches testthat to every package test
  file, so a partial stub left the search path open in all of them, and a
  misspelled name in a test stopped reporting `RY010` when testthat was
  not installed (sims1253/ry#944). The new entries list formal names only,
  so they make no arity claims. Arguments testthat quasiquotes declare a
  tidy-evaluation `injection`: the `object` and `expected` of
  `expect_equal()` and the other `quasi_label(enquo())` expectations, the
  `object` of `expect_error()`, `expect_no_error()` and their siblings,
  `setup()`/`teardown()`/`try_again()` code, and the `...` of the mocking
  helpers (`"splice"`). Expectations that also force the original promise
  (`expect_match()`, `expect_output_file()`, the snapshot helpers) declare
  none, since `expect_match(!!"abc", "abc")` errors. `expect_known_value()`,
  and `expect_s3_class()`/`expect_s4_class()` with `class = NA`, force it
  only on some paths, so their `full` is an approximation. The deprecated
  `expect_less_than()`/`expect_more_than()` forward `...` and declare none. `describe`, `it`, `test_path` and
  `test_that` keep their curated contracts. `tests/testthat.R` pins
  testthat 3.3.2 against live R.

## [0.7.0] - 2026-11-27

Schema-2 vocabulary and stub release paired with ry 0.13.0: replaces
`double_or_int` with `input_mode` (including multi-mode outcomes and
`drop_controls`), adds `any_value_zero` and optional `control_params` to
`recycled_values`, adds the top-level `partial` stub marker, completes
the `S7` export inventory, adds `covr` 4.0.0 stubs, and fixes base
return contracts through base 0.0.38. Requires a consumer at or after
`.github/ry-consumer` (`9924ee79`, ry 0.13.0).

### Schema documentation

- Add top-level `"partial": true` for hand-authored stubs that cover
  only a subset of a package's exports, telling consumers to keep
  unlisted exports open instead of closing the namespace (#138,
  sims1253/ry#926).
- Extend `input_mode` with multi-mode outcomes (arrays of concrete
  modes, such as `["integer", "double"]` for `sum()` integer overflow)
  and explicit `drop_controls` (such as `["na.rm", "finite"]` for
  `range()`) (#134, sims1253/ry#922).
- Extend `recycled_values` with optional `control_params` and top-level
  `any_value_zero: "zero"` for functions that recycle across value
  arguments and empty whenever any value argument has length zero
  (#137, sims1253/ry#922).
- Document schema-2 versioning and consumer-pin compatibility policy in
  `schema/SCHEMA.md` (#141).
- Define the `input_mode` `return_mode` rule: the result mode follows
  the data arguments' mode, joined on R's coercion ladder and mapped
  through an explicit `modes` table, with an optional `empty` mode for
  an integer result when the data supply no element. Remove the
  undefined `double_or_int` mode. Validating these stubs needs a ry that
  accepts the rule (sims1253/ry#914).

### New stubs

- Add covr 0.0.1 with its complete export inventory from covr 4.0.0:
  31 exported functions, the `colorblind_palette` dataset
  (`character<len=3>`, `na: false`), and 13 registered S3 methods.
  Curated return contracts cover `in_covr` (`logical<len=1>`,
  `na: false`), `percent_coverage` (`double<len=1>`, `na: true`,
  since empty coverage returns `NaN`), `tally_coverage` and
  `zero_coverage` (`data.frame` lists), while `package_coverage` and
  the other coverage runners stay conservative opaque returns without an
  unconditional `coverage` class (`package_coverage(clean = FALSE)`
  and error paths vary). `tests/covr.R` pins covr 4.0.0 against live R,
  and `covr-clean`/`covr-diag`/`dump-covr` pin inference (#139).

### Function semantics

- Complete S7 0.0.2 with its full export inventory from S7 0.2.2:
  32 functions (preserving `new_class`'s `self` injection) and all 25
  exported `class_*` type descriptors under `datasets` (`class_double`,
  `class_character`, `class_any`, etc.). Mark the 20 remaining
  intentionally partial hand-authored stubs (`withr`, `rex`, `testthat`,
  `R6`, `htmltools`, `dbplyr`, `patrick`, `bench`, `box`, `zeallot`,
  `cmdstanr`, `foreach`, `Rcpp`, `loo`, `tidyselect`, `brms`,
  `bayesplot`, `shiny`, `vctrs`, `posterior`) with `"partial": true` so
  unlisted exports do not cause false `RY010` warnings. `tests/S7.R`
  pins S7 0.2.2 against live R, and `s7-clean`/`partial-stub-clean` pin
  inference (#138, sims1253/ry#926).
- Revise base to 0.0.38 (#134, #136, #137):
  - `sum()` maps `"integer"` to `["integer", "double"]` in `input_mode`
    so integer overflow to double (`sum(2147483647L, 1L)`) is modeled
    soundly.
  - `range()` declares `drop_controls: ["na.rm", "finite"]` so
    `range(NA_integer_, finite = TRUE)` widens to integer/double like
    `na.rm = TRUE`.
  - `round()`, `signif()`, `log()`, `startsWith()`, and `endsWith()`
    replace `length: "arg0"` with `recycled_values` (`any_value_zero:
    "zero"`), capturing recycling across `digits`/`base`/`prefix`/
    `suffix` and empty-input behavior.
  - `file.exists()` drops `length: "arg0"` for `length: "unknown"`
    because it concatenates `...` (`length(file.exists("a", c("b", "c")))`
    is 3).
  - `rowsum()`, `Sys.getenv()`, `chartr()`, and `startsWith()` set
    `na: true` (`rowsum()` returns `NA` on `NA` input or integer
    overflow, `Sys.getenv(..., unset = NA)` returns `NA`, and `chartr()`
    and `startsWith()` propagate `NA`).
  - `rank()` returns `union[integer, double]` with `na: true`
    (`ties.method = "first"` returns integer; `na.last = "keep"`
    preserves `NA`).
  - `tests/input_modes.R`, `tests/base_lengths.R`,
    `tests/base_classes_na.R`, `tests/result_modes.R`, and
    `dump-recycled-math.R` pin every contract against live R.

### Continuous integration

- Advance `.github/ry-consumer` to `9924ee79` (ry #922/#926 support)
  and add `S7` (0.2.2) and `covr` (4.0.0) to `scripts/ci_packages.R`,
  `upstream-versions.json`, and `.github/workflows/ci.yml`.

- Run the inference gate and its self-tests with
  `RY_NO_INSTALLED_LIBRARIES=1`. The gate's comment promised no
  installed-library discovery, but nothing set the variable, so a
  package installed on the runner or on a developer's machine could
  change a fixture's verdict: a planted `dplyr` whose `NAMESPACE`
  exports only `select` turned a clean `box::use(dplyr[filter])`
  fixture into an `RY010`. A new `installed-library` self-test plants
  that library and requires the gate to stay green (#140).
- Pin the ry consumer that accepts `input_mode` (sims1253/ry#914). Its
  newer checker keeps argument lengths on union returns
  (sims1253/ry#910), so the `math-union` fixture now expects
  `exp(1)` as `union[double<len=1>, complex<len=1>]`.

### Function semantics

- Revise base to 0.0.37: the last twelve `double_or_int` entries use the
  `input_mode` rule. `sum()`, `cumsum()`, and `diff()` keep complex, and
  `abs()` of complex is double. `max()`, `min()`, `range()`, `pmax()`,
  and `pmin()` keep character, and `max()`, `min()`, and `range()` are
  double for empty data (`max(integer(0))` is `-Inf`). `pmax()` and
  `pmin()` make no claim for all-logical data, which stays logical for
  one argument (`pmax(c(TRUE, FALSE))`) but is integer for two
  (`pmax(TRUE, FALSE)`). `cumsum()`, `cummax()`, and `cummin()` coerce
  character to double, and `rowsum()` accepts only integer and double.
  Logical input is integer for the rest. ry inferred `max(integer(0))`
  as integer and `pmax(c(TRUE, FALSE))` as integer, and made no claim
  for `max("a", "b")` or `sum()` of complex.
  `tests/input_modes.R` pins every cell against live R, and
  `dump-input-modes.R` pins the inferred bindings (#125,
  sims1253/ry#866).
- Revise base to 0.0.36: `dim()` becomes opaque, like `nrow()` and
  `ncol()`. Its integer/NULL union made ry report RY001 for the valid
  row-count test `if (dim(m)[1L])` on a matrix, because indexing kept the
  NULL member; the schema cannot say that only dim-less values give
  `NULL`.
- Revise base to 0.0.35: `table()`, `proc.time()`, `ordered()`,
  `interaction()`, and `dist()` declare the classes R gives them
  (`"table"`, `"proc_time"`, `c("ordered", "factor")`, `"factor"`, and
  `"dist"`), and `proc.time()` has length 5, not 3. `factor()`,
  `as.factor()`, and `ts()` become opaque because their class depends on
  the input: `factor(x, ordered = TRUE)` and `as.factor()` of an ordered
  factor give `c("ordered", "factor")`, and `ts()` of a matrix gives
  `c("mts", "ts", "matrix", "array")` and keeps the data's mode. ry no
  longer reports RY033 for `ordered(x) < "b"`, which `Ops.ordered`
  allows, or RY061 in the dead `else` branch of
  `if (inherits(proc.time(), "proc_time"))`. `factor`, `as.factor`,
  `ordered`, `interaction`, `dist`, `ts`, `addmargins`, `as.table`,
  `basename`, `ceiling`, `dirname`, `fft`, `floor`, `ftable`, `mvfft`,
  `prop.table`, `trunc`, `ts.intersect`, and `ts.union` declared
  `na: false` but return `NA` for `NA` input,
  so they now declare `na: true` (`round` changes with #124).
  `proc.time()` does too, because ?proc.time gives `NA` child times on
  Windows. `tests/base_classes_na.R` pins each class, length, and `NA`
  witness against live R, and the `base-classes-*` inference fixtures pin
  the silenced diagnostics, a `table(x) + "x"` control that must still
  fire, and the classed bindings (#128, #129, sims1253/ry#866).
- Revise base to 0.0.34: `names()`, `rownames()`, `colnames()`, and
  `dim()` return a union with `NULL`, because each returns `NULL` when
  the attribute is absent, as for a plain vector. The character
  accessors can also return `NA` names. `dimnames()` gets a typed entry
  returning a list or `NULL` and leaves the untyped ambient inventory.
  `nrow()` and `ncol()` also return `NULL` without a `dim`, but they
  become opaque instead: a `NULL` member made ry report RY001 for the
  idiomatic `if (nrow(df))` on a data frame and for a comparison on
  `nrow(data) - 1` (two new findings in ggplot2), and the schema cannot
  tie `NULL` to the input lacking a `dim`. `NROW()` and
  `NCOL()` stay scalar integers. ry no longer reports RY040 for
  `names(1:3) + 1`, which R evaluates to `numeric(0)`.
  `tests/nullable_accessors.R` pins each contract against live R, and
  the `nullable-accessors-*` inference fixtures pin the silenced
  arithmetic, a quiet `if (nrow(df))`, a `dim(m) + "x"` control that
  must still fire, and the nullable bindings (#127, sims1253/ry#866).
- Revise base to 0.0.33: `mean()`, `prod()`, `round()`, and `cumprod()`
  return a double/complex union, like `signif()`, and `sign()` returns
  double. They used `double_or_int`, which consumers resolve to integer
  for integer input, but GNU R returns double for logical, integer, and
  double input and complex for complex input (`sign()` rejects
  complex), so ry inferred `mean(1:3)` and `round(1L)` as integer.
  `round()` can also return `NA`. `seq()` and `seq.int()` return an
  integer/double union, because the mode depends on argument values:
  `seq(1, 10)` is integer and `seq(1, 10, by = 2)` is double.
  `sample()` and `ave()` become opaque. `sample(10)` permutes
  `seq_len(10)`, while `sample(c(1.5, 2))` keeps the mode of `x`, and
  `ave()` assigns `FUN`'s results into a copy of `x`, which keeps or
  promotes the mode of `x` (`ave(1:3, FUN = length)` is integer,
  `ave(c(1.5, 2.5), FUN = length)` double).
  Three more `double_or_int` entries had the same faults:
  `colSums()` and `rowSums()` return the double/complex union, since
  they are never integer, and `median()` becomes opaque, since it keeps
  the mode of `x` for an odd count (`median(1:3)` is integer,
  `median(TRUE)` logical) and averages for an even one (`median(1:4)` is
  double). The rest of `double_or_int` follows the input's mode and is
  left to #125. `tests/result_modes.R` pins each contract against live
  R, and `dump-result-modes.R` pins the inferred bindings (#124, #126,
  sims1253/ry#866).

## [0.6.4] - 2026-10-31

Data-revision release with export inventories for lubridate, knitr, and
data.table (#43), data.table constructor returns and quoted column
names, and fixes to base, rlang, and knitr stubs. No schema changes.

### New stubs

- Add lubridate 0.0.1 with its complete export inventory from lubridate
  1.9.5: 159 functions plus 46 exported non-function values — the four
  `.__C__*` S4 class objects (`Duration`, `Interval`, `Period`,
  `Timespan`), 39 `.__T__*` method tables, and the `NA_Date_`,
  `NA_POSIXct_`, and `origin` constants — and the `lakers` lazy dataset,
  recorded as opaque dataset values. Keep formal lists inference-only and
  returns uniformly `{opaque, unknown, na: true}` per the documented
  inventory convention, resolving `import(lubridate)` for its 845 CRAN
  reverse dependencies. `library(tidyverse)` now also resolves lubridate
  through tidyverse's `attaches` list instead of treating it as an
  unstubbed package that can supply any name; forcats is the only core
  package left in that position. The runtime oracle
  `tests/lubridate.R` pins the installed version at 1.9.5 and compares
  every export, formal list, and lazy dataset with the installed
  namespace. CI installs lubridate pinned at 1.9.5 in the generators job
  and as an upstream-drift probe. Part of the prioritized backlog in #43.

- Add knitr 0.0.1 with its complete export inventory from knitr 1.52:
  120 functions plus 13 exported non-function values — the ten
  `new_defaults` stores (`opts_chunk`, `opts_current`, `opts_hooks`,
  `opts_knit`, `opts_template`, `cache_engines`, `knit_code`,
  `knit_engines`, `knit_hooks`, `knit_patterns`), the `knit_theme`
  set/get pair, the `all_patterns` pattern list, and the `rand_seed`
  expression — recorded as opaque dataset values, like the R6
  generators in set6 and scales. The stores' `$get`/`$set` members are
  not modeled; no semantics are claimed beyond name and formal
  resolution. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory
  convention, resolving `import(knitr)` for its 483 CRAN reverse
  dependencies plus the 11,676 packages that need it through Suggests
  for their vignettes. The runtime oracle `tests/knitr.R` pins the
  installed version at 1.52 and compares every export and formal list
  with the installed namespace. CI installs knitr pinned at 1.52 in
  the generators job and as an upstream-drift probe. Part of the
  prioritized backlog in #43.

- Add data.table 0.0.1 with its complete export inventory from
  data.table 1.18.6.1: 129 functions plus 12 exported non-function
  values — the eight `[.data.table` frame symbols (`.SD`, `.BY`,
  `.N`, `.I`, `.GRP`, `.NGRP`, `.ROW`, `.EACHI`), `.Last.updated`,
  and the three `.__C__*` S4 class values (`IDate`, `ITime`,
  `data.table`) — recorded as opaque dataset values. This is the
  inventory slice only: formal lists stay inference-only and returns
  uniformly `{opaque, unknown, na: true}` per the documented
  inventory convention, and no `[.data.table` semantics are claimed
  beyond name and formal resolution; the `:=`/`j` NSE scoping #43
  calls for remains deliberate follow-up beyond inventory. Resolves
  `import(data.table)` for its 1,641 CRAN reverse dependencies. The
  runtime oracle `tests/data.table.R` pins the installed version at
  1.18.6.1 and compares every export and formal list with the
  installed namespace. CI installs data.table pinned at 1.18.6.1 in
  the generators job and as an upstream-drift probe. Part of the
  prioritized backlog in #43.

### Function semantics

- Revise data.table to 0.0.2: `data.table()`, `rbindlist()`, `CJ()`, and
  `SJ()` return a list of class `c("data.table", "data.frame")` instead
  of an opaque value. A consumer can then treat `dt[val > 1]` as a column
  mask: before, ry closed the search path for `library(data.table)` and
  reported `val` as RY010. The other constructors stay opaque.
  `fread(data.table = FALSE)` returns a plain data frame, `copy()` copies
  any object, `as.data.table()` is an S3 generic whose methods can
  return anything, and `setDT()` keeps the classes that follow
  `"data.frame"`. `setkey()`, `setorder()`, and `frank()` declare their
  `...` as `quoted_expression`, and `substitute2()` declares its `expr`
  that way, because they capture column names with `substitute()`. A
  `...` mode is the default for formals without their own entry, so each
  of these stubs declares its other formals, such as `x` and `na.last`,
  as `normal`.
  `setindex()`, `measure()`, `rollup()`, `cube()`, and `groupingsets()`
  also declare `...` that way, but only part of their `...` is quoted.
  `setindex(...)` forwards to `setkey()`, so its `...` also carries the
  evaluated table and `verbose`. `measure()` evaluates its named
  arguments as conversion functions. The `rollup()`, `cube()`, and
  `groupingsets()` methods quote `j` and evaluate `by`, `.SDcols`, `id`,
  `label`, and `sets`. The schema cannot mark part of `...`, and
  declaring it eager would report the column names in `setindex(dt, a)`,
  `measure(value.name, dim)`, and `rollup(dt, j = sum(amount), by = "g")`.
  Before, ry read the 0.0.1 stub as declaring all six eager, so
  `setorder(dt, grp)` reported `grp` as RY010. `tests/data.table.R` pins
  the returns and the quoted arguments against live R, and the
  `data-table-*` inference fixtures pin the column mask and the quoted
  arguments with true-error controls.

- Revise base to 0.0.31: `Sys.Date()` returns class `"Date"` and
  `Sys.time()` returns class `c("POSIXct", "POSIXt")`, both still double
  scalars that are never `NA`. They used to return class-less doubles, so
  ry treated `is.numeric(Sys.Date())` as TRUE (R says FALSE) and reported
  RY061 for `$` inside `if (is.numeric(x))` or `if (!inherits(x, "Date"))`
  branches that never run. `date()` already returned a plain string.
  `tests/date_time_returns.R` pins the returns against live R. The
  `date-time-*` inference fixtures pin the dead branches and two
  neighboring true-error controls, and `dump-date-time.R` pins the
  classed binding types (sims1253/ry#710).

- Revise rlang to 0.1.6: `lhs %<~% rhs` is
  `delayedAssign(as_string(substitute(lhs)), substitute(rhs))` in the
  caller's frame, so its `lhs` is now `quoted_symbol` (a name to bind,
  never read) and its `rhs` is `captures_promise`, matching base
  `delayedAssign`'s `value` (sims1253/ry#706). pkgload's
  `desc_desc %<~% desc::desc` lazy imports no longer read the bound
  name as an unbound variable. The `lazy-assign-*` inference fixtures pin
  both silent captures and an evaluating `env_bind_lazy(.env)` control.

- Revise knitr to 0.0.2: `all_labels(...)` captures its filters with
  `match.call()` and evaluates each against a chunk's options, and
  `all_rcpp_labels(...)` forwards `...` to it, so both now mark `...` as
  `quoted_expression`. `all_labels(engine == "R")` and
  `all_rcpp_labels(echo)` no longer read chunk option names as unbound
  variables. `tests/knitr.R` pins the capture against live R, and the
  `knitr-labels-*` inference fixtures pin both silent captures and an
  eager `knit_child()` control.

- Revise base to 0.0.32: `sprintf()` returns `character(0)` when `fmt` or
  any value is zero-length, like `file.path()`, so its length is now
  `longest_arg_or_zero` instead of `longest_arg`. ry inferred
  `sprintf("%s", character(0))` as length one, and with a guarded
  `length(x) > 1L` operand it would claim at least two elements for a
  result that may be empty. `tests/base_lengths.R` pins the spec against
  live R, and `dump-sprintf.R` pins the empty binding type.

## [0.6.3] - 2026-10-24

Data-revision release with stub fixes found by ry's top-500 package probe
(sims1253/ry#688, #709, #711), plus CI consolidation. No schema changes.

### Continuous integration

- Trim the R oracle installs in the `generators` and `drift` CI jobs to
  `Depends`/`Imports`/`LinkingTo` of the explicit package list in
  `scripts/ci_packages.R`, which still names every namespace the tests
  load. `tests/install_set6_deps.R` reuses the exact archived `ooplah`,
  `dictionar6`, and `set6` versions from a cached library instead of
  recompiling them, still checking each version and loading its
  namespace. The library cache version hashes that installer, so a pin
  change starts a fresh cache.

### Function semantics

- Revise rlang to 0.1.5: `caller_arg(arg)` captures its argument with
  `substitute()` and never evaluates it, so its `arg` is now
  `captures_promise` (sims1253/ry#688). A validator such as the
  insightsengineering standalone `check_not_missing(x, arg_name =
  rlang::caller_arg(x))` (vendored by cards) then
  no longer counts as forcing `x`. The `caller-arg-*` inference fixtures
  pin the silent capture and an evaluating `caller_env(n)` control.

- Revise base to 0.0.30: `cut` joins the declared S3 generics
  (sims1253/ry#711), and the generated method inventory gains
  `cut.default`, `cut.Date`, and `cut.POSIXt`. The `cut.dendrogram`
  entry was never selected because `cut` was not a generic, so
  `cut(dend, h = h)$lower`, the documented way to split a dendrogram,
  took the generic's integer return and reported `$` on an atomic
  vector. Dispatch now picks `cut.dendrogram` for a dendrogram, an
  unknown receiver is opaque, and a plain numeric vector keeps the
  integer return. The `cut-generic-*` inference fixtures pin both field
  accesses and the numeric control.

- Revise base to 0.0.29 with data-frame and matrix returns
  (sims1253/ry#709). `read.table` and `read.csv` now return a
  `data.frame` instead of a class-less list, and `read.csv2`,
  `read.delim`, and `read.delim2` move from the untyped ambient
  functions to the same return. `merge` returns an opaque value: base's
  methods always return a data frame, but registered methods return
  their own classes (`merge(<dendrogram>, <dendrogram>)` is a
  dendrogram, zoo returns zoo), and `merge` is not a declared S3
  generic, so a `merge.data.frame` method entry would never be
  selected. `gc` returns a double `c("matrix", "array")`, which may
  hold `NA` in its `limit (Mb)` column when a memory limit is set. Column
  arithmetic such as `merge(a, b)[, 1] - 1`, `merge(a, a)[1] + 1`,
  `100 * read.csv(p)[, c("x", "y")]`, and `gc()[, 1] * c(56, 8)` no
  longer reports list arithmetic. `tests/dataframe_returns.R` pins the
  returns against live R, and new `tests/inference/dataframe-returns-*.R`
  fixtures pin the column arithmetic and two true-error controls.

- Revise survival to 0.0.3: `survfit` and `survfit.formula` return an
  opaque value instead of a class-less list (sims1253/ry#709). Every fit
  inherits `"survfit"`, but multi-state and Cox curves return
  `c("survfitms", "survfit")` and `c("survfitcox", "survfit")`, and the
  schema cannot say "inherits" without claiming the exact class. The
  class-less list made `quantile(fit)` the default double quantile, so
  `quantile(fit)$quantile[, "50"]` reported RY061. The
  `survfit-returns-*` inference fixtures pin the field access and a
  default-quantile control.

- Revise future to 0.0.2 with the complete export inventory of future
  1.76.0: the 86 functions added next to `%<-%` carry the installed formal
  lists, `required` exactly on the formals without a default (each errors
  when omitted; none has a `missing()` branch), and the conservative
  `{opaque, unknown, na: true}` return. Curated facts: `supportsMulticore()`
  returns one non-NA logical, and the exported `FUTURE` constant is declared
  under `datasets` as one non-NA string.
- Declare future's captured formals `quoted_expression`: `x` and `value` of
  `%<-%` and `%->%` (`%<-%` previously captured only `x` and now lists both
  formals as required); `expr` of `future`, `minifuture`, `Future`,
  `UniprocessFuture`, and `MultiprocessFuture`; and `futureAssign`'s
  `value`. Unlike testthat's `code`, a future expression is evaluated
  elsewhere, later, or never (`lazy = TRUE`, another R process), and its
  assignments do not reach the caller. Two uses are mis-modelled and need
  consumer support for conditional evaluation and forwarding: with
  `substitute = FALSE` the argument is evaluated in the caller
  (`future({x <- 1L}, substitute = FALSE)`), and a wrapper forwarding its
  own formal (`submit <- function(e) future(e)`) has it forced by globals
  detection when the future is created; in both, caller assignments happen
  immediately, so a consumer can keep a stale type and report a false error.
  Every other formal stays `normal`: the nine modifier operators evaluate
  `fassignment` at once with `eval(fassignment, parent.frame())`, and the
  nested `%<-%` carries its own capture; and `backtrace`'s `future`,
  `futureOf`'s `var`, and the `strategy` of `plan` and `%plan%` capture
  syntax but resolve every name, subscript, and strategy component in the
  caller (`plan(list({x <- 1L; sequential}))` assigns `x`). Modifier right
  operands, `futureCall`'s `FUN`, and `futureAssign`'s `x` are ordinary
  arguments. Each claim was checked against future 1.76.0 under
  `plan(sequential)`.
- Complete the igraph export inventory (igraph 0.0.2) from igraph 2.3.4.
  The 0.0.1 stub had only `graph_from_literal` and `from_literal`; the 831
  other exported functions are added with their formals and conservative
  `{opaque, unknown, na: true}` returns. The eight non-function exports go
  under `datasets` instead: `.data` and `.env` (rlang's pronouns) as opaque
  values, `drl_defaults` as a length-5 list, and the five `igraph.drl.*`
  parameter presets as length-25 lists.
- Curate igraph's argument capture against the installed namespace.
  `graph.formula(...)` reads its dots through `match.call()` like
  `graph_from_literal`, so it gets the same `quoted_expression` contract.
  The 45 `make_()` constructor specs built by `constructor_spec()`
  (`ring`, `directed_graph`, `gnp`, `tree`, ...) capture their formals
  with `rlang::enquos()` and declare `captures_promise`. For example,
  `directed_graph(stop("x"))` returns a spec without signalling. Formals
  these specs evaluate up front keep normal evaluation: `chung_lu(variant)`,
  `degseq(deterministic)`, and the `check_dots_empty()` dots of
  `bipartite_gnm`, `bipartite_gnp`, `growing`, and `wheel`. The
  `with_vertex_`, `with_edge_`, and `with_graph_` modifiers keep their dots
  as `match.call()` expressions and `eval()` them later, outside the caller,
  so they are `quoted_expression`. The layout specs (`in_circle`,
  `with_fr`, ...) and the `normalize`/`component_wise` modifiers evaluate
  their arguments immediately and stay normal. `make_graph`, `graph`, and
  `graph.famous` capture `...` literally only when `edges` is a formula and
  otherwise evaluate them, which a per-parameter `eval` mode cannot express,
  so they stay undeclared. The re-exported `%>%` now matches magrittr's stub.
- Return the `igraph.vs` and `igraph.es` classes from `V()` and `E()`.
  Correct `from_literal`'s class from `igraph` to `igraph_constructor_spec`,
  and its `...` from `quoted_expression` to `captures_promise`: it captures
  through `constructor_spec()`'s `rlang::enquos()`, so a wrapper forwarding
  its dots passes the caller's expressions through.
- Make `dominator_tree(root)` required, since a missing `root` aborts. Make
  formals optional where a call without them succeeds in igraph 2.3.4:
  `cutat(no, steps)`, `get.{edge,graph,vertex}.attribute(name)`,
  `graph.bfs`/`graph.dfs(neimode)`, the four color formals of
  `graph.get.isomorphisms.vf2` and `graph.get.subisomorphisms.vf2`,
  `mod.matrix(membership)`, `shape_noclip(el, params)`, and
  `shape_noplot(coords, params)`.
- Refresh mirai to 0.0.3 from the mirai 2.7.3 namespace. Add the 27
  exported functions the stub lacked (`daemon`, `daemons_set`, `info`,
  `race_mirai`, `with_daemons`, the `*_config` helpers, and others) with
  their full formal lists, and declare the exported bytecode values
  `.flat`, `.progress`, and `.stop` under `datasets` as non-callable
  `{opaque, 1, na: false}` values instead of functions.
- Correct the formals of `call_mirai(x)`, `collect_mirai(x, options)`,
  `daemons(n, url, remote, dispatcher, ..., sync, seed, memory, serial, tls,
  pass, .compute)`, `everywhere`, `mirai`, `mirai_map`, `stop_mirai(x)`,
  `try_mirai`, `unresolved(x)`, and `is_mirai(x)`, which listed `.x` or
  dropped formals. `x`, `.expr`, and `mirai_map`'s `.x`/`.f` are required;
  `daemons`' `n` stays optional because `daemons(url = ...)` works without it.
- Declare `.expr` of `mirai`, `try_mirai`, and `everywhere` as
  `quoted_expression`: each captures its own call-site expression with
  `substitute()` and evaluates it on a daemon, so names supplied through
  `...` (`mirai(a + b, a = 1, b = 2)`) no longer warn RY010. The caller
  forces `.expr` only when it is a bare symbol bound in the calling frame;
  `...` is evaluated through `list(...)` and keeps `normal` evaluation.
- Correct the return claims: `collect_mirai` may be `NA`; `call_mirai`
  returns its argument (`arg0`); `mirai` is a `c("mirai", "recvAio")`
  environment of unknown length; `everywhere` returns a `mirai_map` list,
  not `NULL`; `mirai_map`'s length follows the elements or rows of `.x`
  (unknown); `stop_mirai` returns one non-NA logical per mirai, not
  `NULL`; and `daemons` returns a non-NA scalar logical without the
  unconditional, misspelled `mirai_daemons` class (`TRUE` classed
  `c("miraiDaemons", <profile>)` when set, unclassed `FALSE` when reset).
- Curate returns for added functions: the `is_*` predicates, `daemons_set`,
  `on_daemon`, and `require_daemons` return a non-NA scalar logical;
  `remote_config`, `cluster_config`, `http_config`, and `serial_config`
  return lists of length 5, 4, 8, and 3; `local_url` returns non-NA strings,
  one per port;
  `register_serial` and `stop_cluster` return `NULL`.
- `tests/mirai.R` pins mirai 2.7.3 and checks exports, formal order and
  requiredness, the `.expr` capture, and each return claim at runtime; the
  `mirai-clean`/`mirai-diag` inference fixtures pin the RY010 behavior.
- Refresh survival to stub revision 0.0.2 against survival 3.8-12
  (`upstream-versions.json` moves from 3.8-11). The inventory now covers
  every exported function: the 72 new exports keep returns
  `{opaque, unknown, na: true}` except where noted below, and their
  complete formal lists carry reviewed requiredness. A formal without a
  default is `required: false` when the body handles `missing()`,
  forwards it to `model.frame` through `match.call()`, or never forces
  it, so `aareg(Surv(time, status) ~ age, lung)` and
  `rttright(Surv(time, status) ~ 1, lung)` no longer report missing
  `weights`/`subset`/`na.action`. `dsurvreg`/`psurvreg`/`qsurvreg`'s
  `parms` and `yates`'s `options` are optional. Formals needed only
  under some arguments are optional too, since a false RY091 is worse
  than a missed one: `varmat`, `y2`, and `strata2` of `coxsurv.fit` and
  `survfitcoxph.fit` (unused with `se.fit = FALSE` and no individual
  trajectory), and `rownames` of `coxph.fit`, `agreg.fit`, and
  `agexact.fit` (unused with `resid = FALSE`). Formals the body rejects
  when absent stay required: `survcondense`'s `id` ("id is required"),
  `fromtimeline`'s `data` and `id`, `survcheck`'s `id` ("an id argument
  is required"), `yates`'s `fit` and `term`, `Surv`'s `time`, and the
  `formula` of each formula interface except `survSplit`, whose
  data-frame form omits it.
- Declare the formula contract (`formula` quoted, `data_mask_source:
  "data"`) on the new formula interfaces, masking exactly the arguments
  each body evaluates through `model.frame`: `weights`/`subset`/`cluster`
  for `aareg`; `weights`/`subset`/`id` for `finegray` and `rttright`;
  `subset`/`id` for `fromtimeline` and `survSplit`;
  `subset`/`weights`/`id` for `survcondense`; `weights`/`subset` plus
  `rmap` (substituted and evaluated in the model frame) for `pyears` and
  `survexp`; `weights`/`subset` for `survConcordance`; `subset` for
  `survobrien`; `weights`/`subset` and the `...` forwarded to `coxph`
  for `clogit`; and `weights`/`subset`/`id`/`cluster`/`istate`/`etype`
  for `survfit.formula`. `clogit` masks all of `...` because `coxph`'s
  `id`/`cluster`/`istate` arrive through it and `eval` can only name
  formals, so forwarded controls such as `init = age` are masked too:
  a deliberate over-approximation that loses diagnostics rather than
  reporting a false RY010 on `cluster = id` (recorded in the entry's
  return `note`). A new `concordance` `formula` S3 method entry carries
  the same contract; the `concordance(object, ...)` generic stays open
  for fitted models such as `concordance(fit1, fit2)`. The pinned
  consumer does not yet apply S3 method `eval` contracts, so
  `concordance(Surv(time, status) ~ age, data = d, subset = age > 50)`
  still warns RY010 until it does.
- Correct the curated survival signatures. `survreg` takes its real
  order (`formula, data, weights, subset, na.action, dist, init, scale,
  control, parms, model, x, y, robust, cluster, score, ...`), so the
  seventh positional argument is `init`, and drops the invented `offset`
  formal. `survfit` lists `survfit.formula`'s complete order, so
  the sixth positional argument is `stype` rather than the masked `id`,
  and stays inference-only so other methods' arguments (`newdata`)
  remain open. Its return drops the `["survfit"]` class claim, matching
  `survfit.formula`: multi-state fits return `c("survfitms", "survfit")`
  and Cox curves `c("survfitcox", "survfit")`. `Surv` is `(time, time2, event, type, origin)` without
  `...`; `survcheck` gains `istate0` and `timefix`; `survdiff` replaces
  `...` with `rho` and `timefix`.
- Correct survival returns: `Surv` may contain `NA`
  (`anyNA(Surv(c(NA, 2), c(1, NA)))` is `TRUE`), `cluster(x)` returns
  `x` unchanged (`"arg0"`), `is.Surv` returns one non-`NA` logical, and
  `strata` returns a factor. New `tests/inference/survival-*.R` fixtures
  pin the optional formals, the masked arguments, the required `id`, and
  the corrected positional order.

### Validation and audits

- Run schema validation, the inference gate, and its mutation self-test in
  one `Consumer (validate and inference)` CI job, replacing the separate
  `validate` and `inference` jobs that each built the pinned ry. The job
  reuses a cached ry executable only when the consumer revision, `rustc`
  fingerprint, platform, `Cargo.lock`, and workflow file all match; only
  master pushes save it, and a cache miss builds with `--locked`. The
  inference and mutation steps still run when validation fails.

- Run `tests/dataframe_returns.R` in the `generators` CI job. The check
  pins the reader, `merge`, and `gc` returns against live R and was
  previously local-only.

## [0.6.2] - 2026-10-12

Schema additions that need a consumer accepting them (ry #652, unreleased
after ry 0.11.0): `zero_if_any_param_zero` with a single parameter, the
`zero_if_all_params_zero` and `same_emptiness` rules, and the top-level
`attaches` list.
`.github/ry-consumer` advances to that revision.

### New stubs

- Add tidyverse 0.0.1 with its six-function export inventory from tidyverse
  2.0.0 (formal lists inference-only, returns uniformly
  `{opaque, unknown, na: true}`) and the new top-level `attaches` list
  naming the nine core packages `library(tidyverse)` attaches, in
  `tidyverse:::core` order. Consumers resolve dplyr, tidyr, purrr, and the
  other stubbed core packages after `library(tidyverse)` instead of
  special-casing it; forcats and lubridate have no stubs and keep the
  search path open. The runtime oracle `tests/tidyverse.R` compares the
  exports, formals, and attach list with the installed namespace.

### Function semantics

- Re-count the elements of `head`, `tail`, `unique`, `setdiff`, `na.omit`,
  `subset`, `window`, and `union` (base 0.0.28). Each keeps
  `return: "arg0"` for its mode and class but adds a `return_length` rule,
  so the result no longer claims the input's length: `head(x, 1)` on a
  length-3 `x` is no longer length 3. Only an empty input proves the
  result length; `union` needs both inputs empty, `subset` an empty
  condition (`subset(numeric(0), TRUE)` is `NA`), and `unique` is empty
  exactly when its input is.
  `tests/selection_lengths.R` pins the rules with live-R witnesses.
- Document how `return: "arg0"` composes with `return_length`, the
  single-parameter `zero_if_any_param_zero`, `zero_if_all_params_zero`,
  `same_emptiness`, and `attaches` in `schema/SCHEMA.md`.
- Add testthat's block verbs `test_that(desc, code)`, `describe(description,
  code)`, and `it(description, code = NULL)` (testthat 0.0.2) with testthat
  3.3.2's formals and their invisible logical result. `code` keeps the
  default `normal` evaluation: each verb captures it with `substitute()` and
  evaluates it once in `new.env(parent = parent.frame())`, so a wrapper that
  forwards its own `code` formal forces that promise in the wrapper's
  caller like any ordinary argument. `quoted_expression` and
  `captures_promise` would wrongly mark such forwarded arguments as never
  evaluated. The fresh child frame is scoping, not an evaluation mode, and
  stays with the consumer.

## [0.6.1] - 2026-10-12

Function-semantics revisions that move facts ry carried locally into the
stubs. The new `schema_effect` values need a consumer that accepts them
(ry #613, unreleased after ry 0.11.0); `.github/ry-consumer` advances to
that revision.

### Function semantics

- Declare dplyr's column-reshaping verbs (dplyr 0.0.2): `group_by` uses the
  new `group_by` schema effect instead of `preserve`, so grouping by a new
  named expression (`group_by(df, big = x > 1)`) adds that column to the
  inferred result schema; `rename`, `relocate`, and `transmute`
  use the new `rename`, `relocate`, and `transmute` effects. `schema/SCHEMA.md`
  documents all four values.
- Complete `median`'s formals as `x, na.rm, ...` (base 0.0.27), matching
  `formals(median)` in R 4.6.1. The entries stay untyped and optional, so
  arity checks are unchanged. `scripts/audit_function_semantics.R` now
  compares them with `formals(stats::median)`.
- Add `vctrs::vec_cast` (vctrs 0.0.3) with vctrs 0.7.3's formals, `x` and
  `to` required, and an opaque return. Parameters stay untyped: which modes
  `x` accepts depends on `to`.
- Add `box::export` (box 0.0.2): its dots are captured unevaluated as
  names (box 1.2.3 `R/export.r` reads `match.call()`) and it returns
  `invisible()`, so the return is `NULL`. `box::use` also ends in
  `invisible()` ("has no return value", `R/use.r`), so its return changes
  from opaque to `NULL`.

## [0.6.0] - 2026-09-22

Inventory and function-semantics release paired with ry 0.11.0: seven new
export inventories (xml2, Matrix, RColorBrewer, MASS, zoo, gridExtra,
curl), the base return-contract corrections through base 0.0.26 (density
families, complex-capable math, `AIC`/`BIC`, `append`, `as.vector`,
`R.version`, `ifelse`), and the documented `return_mode` rule. The
`ifelse` `test_template` entry requires a consumer that accepts the rule
(ry #472, first released in ry 0.11.0): vendor this revision against ry
0.11.0 or newer.

### New stubs

- Add xml2 0.0.1 with its complete export inventory from xml2 1.6.0:
  67 functions plus the four exported `.__C__*` S4 class objects
  (`xml_document`, `xml_missing`, `xml_node`, `xml_nodeset`) recorded
  as opaque dataset values. Keep formal lists inference-only and
  returns uniformly `{opaque, unknown, na: true}` per the documented
  inventory convention, resolving `import(xml2)` for its 474 CRAN
  reverse dependencies. The runtime oracle `tests/xml2.R` pins the
  installed version at 1.6.0 and compares every export, formal list,
  and opaque return against the live namespace, with behavioral
  spot-checks for document parsing, XPath extraction, URL joins, and
  the round-trip through the registered `as.character` S3 method; CI
  installs the recorded reference version and runs the oracle in the
  generators job and as an upstream-drift probe. Part of the
  prioritized backlog in #43.

- Add Matrix 0.0.1 with its complete export inventory from Matrix 1.7.6:
  202 functions plus 215 exported S4 values — 108 `.__C__*` class-definition
  objects and 107 `.__T__*` method tables (following the jsonlite
  method-table and tibble class-object precedents) — recorded as opaque
  dataset values. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(Matrix)` for its 1,610 CRAN reverse dependencies.
  Matrix's four data/ datasets (`CAex`, `KNex`, `USCounties`, `wrld_1deg`)
  ship under `LazyData: no` (upstream's `LazyDataNote`: "not possible,
  since we use data/*.R and our S4 classes"), so they are reachable only
  through `data()`, never `::`, and stay outside the inventory; the oracle
  pins that boundary with the ggplot2-style lazydata union. Matrix is a
  recommended package, so CI installs it pinned at 1.7.6 (upgrading the
  runner's bundled 1.7-5) for a deterministic oracle. Part of the
  prioritized backlog in #43.

- Add RColorBrewer 0.0.1 with its complete export inventory from
  RColorBrewer 1.1.3 (CRAN 1.1-3): 3 functions plus the exported
  `brewer.pal.info` palette-catalog data frame recorded as an opaque
  dataset value. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(RColorBrewer)` for its 461 CRAN reverse dependencies
  and 1.27M downloads/month. The runtime oracle `tests/RColorBrewer.R`
  pins the installed version at 1.1.3 and compares every export, formal
  list, and opaque return against the live namespace, with behavioral
  spot-checks for palette extraction and the catalog; CI installs the
  recorded reference version and runs the oracle in the generators job
  and as an upstream-drift probe. Part of the prioritized backlog in #43.

- Add MASS 0.0.1 with its complete export inventory from MASS 7.3.66:
  77 functions plus the 87 lazy-data datasets (`cats`, `Boston`, ...),
  which are public through `::` without appearing in the namespace export
  list, recorded as opaque dataset values per the inventory convention.
  Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}`, resolving `import(MASS)` for its 2,176
  CRAN reverse dependencies. MASS is a recommended package bundled with
  R; CI still pins it through the normal CRAN install path
  (`upstream-versions.json`) so the oracle's version gate stays
  deterministic when the runner's bundled recommended set moves. Part of
  the prioritized backlog in #43.

- Add zoo 0.0.1 with its complete 122-function export inventory from zoo
  1.9-0 (recorded as 1.9.0): every export resolves to a function, so no
  dataset values. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(zoo)` for its 457 CRAN reverse dependencies and 695K
  downloads/month. The runtime oracle `tests/zoo.R` pins the installed
  version at 1.9.0 and compares every export, formal list, and opaque
  return against the live namespace, with behavioral spot-checks for
  series construction (`zoo()`, `coredata`, `index`), `na.locf` forward
  carry, `rollmean` windows, and locale-independent `yearmon` formatting;
  CI installs the recorded reference version and runs the oracle in the
  generators job and as an upstream-drift probe. Part of the prioritized
  backlog in #43.

- Add gridExtra 0.0.1 with its complete 16-function export inventory from
  gridExtra 2.3.1. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(gridExtra)` for its 504 CRAN reverse dependencies and
  968K monthly downloads. Part of the prioritized backlog in #43.

- Add curl 0.0.1 with its complete export inventory from curl 8.0.0: 44
  functions plus the 105 exported libcurl option constants
  (`CURLAUTH_*`, `CURL_HTTP_VERSION_*`, `CURLPROXY_*`, ...) recorded as
  opaque dataset values. Keep formal lists inference-only and returns
  uniformly `{opaque, unknown, na: true}` per the documented inventory
  convention, resolving `import(curl)` for its 470 CRAN reverse
  dependencies and 1.41M downloads last month (see #43 for methodology).
  Part of the prioritized backlog in #43.

### Function semantics

- Complete the distribution-family length/missingness sweep in base
  0.0.26: the remaining eight families' density/CDF/quantile entries
  (`dbeta`/`pbeta`/`qbeta`, `dbinom`/`pbinom`/`qbinom`,
  `dchisq`/`pchisq`/`qchisq`, `dexp`/`pexp`/`qexp`, `df`/`pf`/`qf`,
  `dgamma`/`pgamma`/`qgamma`, `dlnorm`/`plnorm`/`qlnorm`, `dt`/`pt`/`qt`)
  receive the same verified correction as the normal, Poisson, and uniform
  families in 0.0.23 — recycling across all numerical value arguments
  (including family shape parameters and `ncp`), any empty value argument
  emptying the result, and missing numerics propagating — so the returns
  drop the false `length: "arg0"` and `na: false` claims for
  `{"mode": "double", "length": "unknown", "na": true}`, with the formal
  lists completed (`log` on the densities; `lower.tail`/`log.p` on the
  CDF/quantile entries). Six previously-missing inventory entries join
  the stub with verified formals and the corrected shape: `qpois`,
  `qbinom`, `dgeom`, `pgeom`, and `qgeom` (all removed from the
  ambient-function list as typed entries), plus `dmultinom`, which is
  verified separately as a scalar density — one value per call regardless
  of input lengths — and therefore declares `length: "1"` with `na: true`.
  The `r*` generators stay untouched: their `n` semantics differ. Pinned
  live by the extended `tests/density_lengths.R`.
- Declare the complex-capable math returns as double/complex unions in
  base 0.0.25: `exp`, `log`, `log10`, `log2`, `sqrt`, `sin`, `cos`, `tan`,
  `asin`, `acos`, `atan`, `sinh`, `cosh`, `tanh`, and `signif` each
  produced complex results for complex input on R 4.6.1 while promising a
  real-only double, so `exp(complex(...))` inferred as double. Each entry
  now returns `{"mode": "union", "members": ["double", "complex"]}`,
  keeping `length: "arg0"` and the existing NA claim; integer inputs
  still give double, hence double stays in the union. `signif` also
  moves from `na: false` to `na: true`: `signif(NA_real_)` is `NA` on
  live R, so the old claim was false. Bare-string params stay
  inference-only; only the return contracts changed. Deliberately
  unchanged: `log1p`, `expm1`, `gamma`, `lgamma`, `digamma`, `trigamma`,
  `floor`, `ceiling`, and `trunc` keep their double returns because
  complex input errors (`unimplemented complex function`) on this R, and
  the `*pi` variants carry no stub entry and reject complex input the
  same way. The `double_or_int` family (`round`, `abs`, `sign`, `sum`,
  `prod`, `mean`, `cumsum`, `cumprod`) is untouched: its declared mode is
  not concrete double and its integer contract needs its own audit.
  Encoded as a union rather than opaque because the pinned consumer
  (ry 0.10.0 at b97cc653) resolves union returns member-wise — probed
  `base::exp(base::complex(real = 1, imaginary = 1))` infers
  `union[double, complex]` instead of the false `double`, with no new
  diagnostics. Pinned by `tests/complex_math.R`, which flips red on any
  reverted return and witnesses the exclusions' live-R errors.

- Correct the base `R.version` family in base 0.0.24: `R.version` is a
  list value, not a function — only `R.Version()` is callable — so the
  phantom zero-argument `functions` entries for `R.version` and its alias
  `version` are removed and `R.Version` gains the conservative signature
  `{"params": [], "return": {"mode": "list", "length": "unknown",
  "na": false}}`. The lowercase spellings stay inventoried where values
  belong (`R.version`, `R.version.string`, and `version` in ambient
  globals; `pi` remains the model: typed in `datasets`, absent from both
  `functions` and the ambient lists).
- Harden the namespace audit against the same class of mistake: entries in
  `functions` that resolve to an existing but non-callable object now fail
  with a contextual `is not callable but declared as a function`
  diagnostic — in the base pass (the `is.null(fn)` formal-audit skip no
  longer stands in for validation) and in the non-base passes (existence
  and export membership additionally establish callability) — while
  legitimate callable re-exports and registered S3 methods still pass.
  Covered by isolated fixtures in `tests/audits.R`: phantom `R.version`
  and `pi` fail, correct `R.Version` passes, a non-base
  exported-value-as-function fails, and a callable re-export plus a
  registered S3 method pass.

- Correct the return lengths and missingness of the normal, Poisson, and
  uniform density/CDF/quantile entries in base 0.0.23: `dnorm`, `dpois`,
  and `dunif` no longer claim `length: "arg0"` with `na: false`, and the
  same correction applies to their verified-identical `pnorm`, `ppois`,
  `punif`, `qnorm`, and `qunif` siblings. Live R on 4.6.1 shows the result
  recycles across all numerical value arguments — `dnorm(0, mean = c(0, 1))`
  has length 2, and any empty value argument empties the result
  (`dnorm(c(0, 1), mean = numeric(0))` has length 0, unlike `paste`, which
  recycles `""` for zero-length inputs) — while `log`, `lower.tail`, and
  `log.p` contribute only their first element, and missing numerics
  propagate (`dnorm(NA_real_)` is `NA`). That any-empty rule is exactly
  what the schema's `recycled_values` cannot express (it zeroes only when
  all values are empty, or — under a `recycle0` control — when one is, and
  these functions take no such control), so the honest encoding is
  `{"mode": "double", "length": "unknown", "na": true}`: it stops the
  false scalar fact ry was resolving from `arg0` without overstating a
  precise recycling rule. The formal lists are completed along the way
  (`log` on the densities; `lower.tail` and `log.p` on the CDF/quantile
  entries). The `rnorm`, `rpois`, and `runif` generators are untouched:
  their `n` semantics differ. The remaining distribution families
  (beta, binomial, chi-squared, exponential, F, gamma, log-normal, t)
  show the same `arg0`/`na: false` shape and are left for follow-up.

- Correct `AIC` and `BIC` in base 0.0.22: complete the public formal
  sequences (`AIC(object, ..., k = 2)`, `BIC(object, ...)`, verified
  against the installed stats generics) and keep the conservative
  opaque, unknown-length, possibly-missing return. Multi-model calls
  return data frames with `df`/`AIC` and `df`/`BIC` columns, so the old
  scalar-double contract was wrong for a common supported API shape and
  turned legitimate `a$AIC` / `b$BIC` column accesses into false RY061
  atomic-vector errors; `BIC` can additionally return `NA` when the
  observation count cannot be established. A data-frame return would
  break the single-model case and overclaim method behavior, so the
  result stays unknown pending a sound overload/dispatch model. Any
  consumer precision must account for S3 methods and unknown dots, not
  just count syntactic arguments.

- Keep `append` results opaque in base 0.0.20: restore the complete
  inference-only formals `x`, `values`, `after` and replace the
  `concat_of_args` return with `{opaque, unknown, na: true}`. The old
  contract folded the insertion-position control into the result, so an
  explicit `after` manufactured a spurious element: `append(1L, 2L,
  after = 0)` claimed `double` of length 3 where R gives an integer of
  length 2, and `if (append(logical(0), TRUE, after = 0L)) 1L` drew a
  false RY001. Precise inference needs a value-contributor consumer rule
  that excludes `after` from mode and length aggregation; until then the
  conservative unknown keeps the checker honest while the genuine
  length-2 error `if (append(FALSE, TRUE)) 1L` stands as the qualifying
  control. Pinned live by `tests/append.R`.
- Declare `ifelse`'s test-template return mode in base 0.0.19:
  `ifelse(test, yes, no)` builds its result from the `test` vector itself
  and overwrites only the selected positions, so the result mode is
  `logical` whenever the test is zero-length or entirely `NA` — even when
  the branches agree on another mode — and otherwise the mode join of the
  branches. Expressed with the new `return_mode` rule
  `{"kind": "test_template", "test": "test", "values": ["yes", "no"]}`,
  the mode-dimension analog of `seq_len`'s `return_length` mechanism, so
  checkers can flag mode collapses (ry's RY106) instead of trusting the
  plain `yes_or_no` join. Mirrors the spec ry has been carrying in its
  local typeshed overlay; a vendor sync from this release is a no-op for
  this entry and lets ry drop the overlay.
- Correct `as.vector`'s return contract in base 0.0.21: it is not an
  identity function, so the `arg0` return becomes opaque/unknown and the
  formals gain the missing `mode` (`as.vector(x, mode)`). `mode` can change
  the storage type (`as.vector(1L, mode = "list")` is a list), factors
  default-coerce to character, and atomic results lose attributes — each
  previously survived as a false input fact (and a false RY061 on
  `v$missing` after a `mode = "list"` coercion). Precise coercion modeling
  — omitted mode, literal supported modes, factor default, attribute
  stripping, dispatch — is future consumer work.

### Schema documentation

- Document the `return_mode` rule in the schema reference:
  `test_template` names the test formal and the value-contributing
  formals of a result seeded from the test's storage, with the `logical`
  collapse on zero-length or all-`NA` tests. Accepted by
  `ry typeshed validate` alongside the `return_length` rules; consumers
  must vendor against a ry that accepts it (ry #472, ahead of 0.10.0 at
  the pinned consumer) before validating this revision's stubs.

### Validation and audits

- Single-source the CI package list and make the pinned-version gate
  spelling-tolerant: the `ci_packages` vector now lives once in
  `scripts/ci_packages.R`, sourced by both consumers — the installer and
  drift renderings in `scripts/render_ci_packages.R` and the drift-report
  version table in `scripts/report_drift.R`, whose hand-copied second copy
  went stale three times during the RColorBrewer..curl inventory batch
  (RColorBrewer and xml2 sat stale until pullfrog's review of #84, which
  also caught MASS; #82 caught curl), silently dropping rows from the
  table that exists to say which version a moved package went to.
  `tests/pinned_versions.R` compares each oracle's version pin against
  the recorded entry as a `package_version` object with an exact-string
  fallback for unparseable values (the same guard style as `same_version`
  in `scripts/update_typeshed.R`, defined locally so the test stays
  self-contained): the monthly publish step commits CRAN's canonical dash
  spelling into `upstream-versions.json`, so after a dash-spelled bump
  (zoo 1.9-0 → 1.9-1) the exact-string gate failed even once the curator
  updated the oracle to the matching dot form. `Rplots.pdf` (a local
  graphics-device artifact committed on PR branches twice during the
  batch) is now ignored.

- Gate candidate stubs through ry inference, not just schema validation: a
  new `inference` CI job builds the pinned ry and runs the bounded
  `tests/inference/` corpus through the checker with the candidate stubs,
  asserting inferred types and diagnostic identities for the `append`,
  `as.vector`, `AIC`, density-length, `R.Version`, and complex-math
  corrections — each former false fact must stay absent while a neighboring
  true-error control still fires — plus known-safe, higher-order, and
  eval/injection pairs. A mutation self-test reverts one schema-valid
  contract per run and proves the gate fails with useful expected/actual
  output, so a green run means the checker agrees, not just the parser.

- Make the reference-oracle CI reproducible and split upstream drift out
  of it: the generators job now pins the R release to the recorded
  reference (4.6.1, tied to the `base`/`grid` entries in
  `upstream-versions.json`) and installs exact package versions rendered
  at job runtime from that single file
  (`scripts/render_ci_packages.R pinned`), so no version literal lives in
  the workflow and re-running a fixed catalog revision selects the same
  packages. The CI-only packages that previously floated
  (ggplot2, htmltools, carrier) are recorded in the version source, which
  the renderer validates for coverage and well-formedness. A new
  informational `drift` job (`continue-on-error`) installs latest CRAN
  releases, reports every changed version against the recorded pins in
  its step summary (`scripts/report_drift.R`), and re-runs the inventory
  oracles as non-failing probes — a new upstream release can no longer
  break unrelated PRs, and true export/formal/semantic changes stay
  visible. `tests/pinned_versions.R` locks the single source with mocked
  version metadata: a bump must flow to the installer verbatim, a missing
  or malformed entry must fail loudly, pinned and drift must cover the
  same package set, and every inventory oracle's version assertion must
  equal the recorded reference, so the version source, installer, oracle
  expectations, and update planner cannot silently disagree.

- Keep the drift signal behavioral and the oracle assertions robust
  (review follow-ups on #68, #70, #73, #76): the drift job sets
  `RT_TYPESHED_DRIFT`, which skips the inventory oracles' recorded-version
  gates so a harmless upstream version bump can no longer fail a probe
  before its export/formal checks run — version movement belongs to the
  report table, not the probe verdicts. The expected-error pins in
  `tests/density_lengths.R` and the complex-math exclusion pins in
  `tests/complex_math.R` assert the error class (`length > 1`, mentions
  `complex`) instead of exact base-R wording, surviving upstream message
  rewording across R bumps. `tests/pinned_versions.R` additionally covers
  the archived-set oracle's named-vector pins (`set6`, `dictionar6`) and
  excludes the archived-set installer's tooling pin (`ooplah`), which is
  not an audited namespace.

### Review automation

- Disable the OCR launcher's detached self-updater and bump the CLI pin
  to 1.12.7: the launcher (bin/ocr.js) spawns a background
  `npm i -g @alibaba-group/open-code-review@latest` whenever npm has
  moved past the installed version, and that detached install removes
  and re-creates `/usr/local/bin/ocr` mid-run — with the pin at 1.12.5
  behind npm's 1.12.7, the first configured review died in the action's
  Configure step with `Cannot find module '/usr/local/bin/ocr'` after
  ten successful `ocr config set` calls hit the replacement window.
  `OCR_NO_UPDATE: "1"` on the job makes the version solely a function
  of the `ocr_version` pin (which is the point of pinning); bumping the
  pin to current npm latest removes the latent window for this release.
- Add an OpenCodeReview LLM review-bot workflow
  (`.github/workflows/ocr-review.yml`): PRs from MEMBER/OWNER/COLLABORATOR
  authors are reviewed automatically on open, push, and reopen, and any
  maintainer can request or refresh a review — fork PRs included — by
  commenting `/open-code-review` or `@open-code-review` on the PR, so
  untrusted authors cannot spend LLM quota. The reusable action is pinned
  by commit SHA and the CLI by version (`ocr` 1.12.5) for supply-chain
  hygiene; running it requires repository secret `OCR_LLM_URL`, secret
  `OCR_LLM_AUTH_TOKEN`, and variable `OCR_LLM_MODEL` (plus optional
  variable `OCR_LLM_USE_ANTHROPIC` to select the Anthropic protocol
  instead of the OpenAI-compatible one).

### Generators and update automation

- Compare upstream versions as `package_version` objects in
  `scripts/update_typeshed.R`: CRAN's `available.packages()` metadata
  reports some versions in their canonical dash spelling (zoo 1.9-0,
  RColorBrewer 1.1-3, MASS 7.3-66, Matrix 1.7-6), and
  `upstream-versions.json` mixes spellings by construction — curation
  records the dot-normalized `as.character(packageVersion())` form
  (RColorBrewer 1.1.3) while the monthly publish step commits CRAN's
  canonical string from the plan matrix (survival is already recorded
  as 3.8-11). Strict `identical()` comparisons across that mix made
  dash-spelled packages register as changed on every monthly plan run
  and then crash the prepare job's expected-version assert
  (`Expected zoo 1.9-0, installed 1.9.0`; spotted in review of #81).
  Both comparison sites — `changed_packages()` and the
  `prepare_package()` assert — now go through a shared `same_version()`
  helper that parses either spelling as a version object and falls back
  to exact string comparison for unparseable values; the normalization
  is load-bearing for every consumer comparing recorded values against
  CRAN metadata, since post-fix dash-spelled packages reach the publish
  step — and its CRAN-spelling write — routinely instead of dying at
  the assert. This also repairs the behavior of the already-merged
  RColorBrewer pin, which the old comparison saw as perpetually
  changed. Regression fixtures in `tests/updates.R` pin dash-versus-dot
  equality in planning, dash-form acceptance in the prepare assert, and
  that a genuinely different version still stops.

## [0.5.1] - 2026-09-15

Data-revision release completing the ry 0.10.0 vendor sync: dynamic-dots
injection metadata for the tibble and vctrs constructors, fixing the false
RY021 that appeared once the tibble inventory resolved previously-unresolved
callees. No schema or inventory changes; consumers on ry 0.10.0 can update
in place.

### Function semantics

- Declare dynamic-dots injection for the tibble constructors (tibble
  0.0.2): `data_frame`, `tibble`, `tibble_row`, and `lst` are quos-based
  constructors whose dots defuse `!!` on the right-hand side as well as
  `!!!` splice and `!!name :=`, so they declare
  `"injection": {"...": "full"}`, matching the existing `dplyr::tibble`
  re-export. `add_row`, `add_column`, and their deprecated alias
  `add_case` declare the same mode: they forward `...` straight into
  `tibble()` (tibble 3.3.1 `R/add.R`), so their dots are quos-defused
  too. `new_tibble` declares `"injection": {"...": "splice"}`: its dots
  go through `pairlist2()` to set named attributes (tibble 3.3.1
  `R/new.R`), so — unlike the quos-based constructors — it splices but
  rejects bare-RHS `!!`. `tribble`, `frame_data`, and `frame_matrix`
  stay undeclared for now: their arguments are formulas, not dynamic
  dots, and no corpus site splices into them. The remaining `...`
  entries in the inventory take ordinary dots: the
  `as_tibble`/`as.tibble`/`as_data_frame`/`glimpse` S3 forwarders, and
  `num`, `char`, `view`, `set_num_opts`, and `set_char_opts`, whose
  dots must be empty (`check_dots_empty()`).
- Add `vctrs::data_frame` with the same contract (vctrs 0.0.2): a
  dynamic-dots constructor with its real control formals (`.size`,
  `.name_repair`, `.error_call`) and `"injection": {"...": "splice"}`
  (its dots go through `list2()`). Pinned live by the
  `audit_function_semantics.R` formals loop and statically by
  `tests/dynamic_dots.R`.
- Without these declarations, a resolvable-but-metadata-less entry is
  worse than no entry: ggplot2's `data_frame0 <- function(...)`
  forwarding stopped inheriting the unresolved-callee injection fallback
  once tibble's inventory resolved the name, and `data_frame0(!!!x)` /
  `data_frame0(!!aes := v)` emitted false RY021 on the splice sites
  (found in the ry 0.10.0 vendor-sync corpus run).

## [0.5.0] - 2026-09-14

Inventory release paired with ry 0.10.0: new export inventories for scales,
readr, checkmate, and httr, plus corrected base length semantics. base 0.0.18
introduces the `longest_arg_or_zero` symbolic length, so consumers must
vendor against a ry that accepts it (ry #459, in 0.10.0) before validating
this release's stubs.

### New stubs

- Add scales 0.0.1 with its complete export inventory from scales 1.4.0:
  210 functions plus the exported `Range`/`DiscreteRange`/`ContinuousRange`
  R6 generators recorded as opaque dataset values. Keep formal lists
  inference-only and returns uniformly `{opaque, unknown, na: true}` per
  the documented inventory convention, resolving `import(scales)`. Part
  of the prioritized backlog in #43.

- Add readr 0.0.1 with its complete export inventory from readr 2.2.0:
  98 functions plus the five exported ChunkCallback-family R6 generators
  recorded as opaque dataset values. Keep formal lists inference-only and
  returns uniformly `{opaque, unknown, na: true}` per the documented
  inventory convention, resolving `import(readr)`. Part of the backlog
  in #43.

- Add checkmate 0.0.1 with its complete 370-function export inventory from
  checkmate 2.3.4. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(checkmate)`. Part of the prioritized backlog in #43.

- Add httr 0.0.1 with its complete export inventory from httr 1.4.9:
  87 functions plus the exported `Token`, `Token1.0`, `Token2.0`, and
  `TokenServiceAccount` R6 generators recorded as opaque dataset values.
  Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(httr)`. Part of the prioritized backlog in #43.

- Add jsonlite 0.0.1 with its complete export inventory from jsonlite 2.0.0:
  23 functions plus the five exported `.__T__*` S4 method-table environments
  for base generics, recorded as opaque dataset values. Keep formal lists
  inference-only and returns uniformly `{opaque, unknown, na: true}` per the
  documented inventory convention, resolving `import(jsonlite)` for its 1,692
  CRAN reverse dependencies. Part of the prioritized backlog in #43.

- Add lifecycle 0.0.1 with its complete 16-function export inventory from
  lifecycle 1.0.5. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(lifecycle)`. Part of the prioritized backlog in #43.

- Add tibble 0.0.1 with its complete export inventory from tibble 3.3.1:
  45 functions plus the exported `.__C__tbl_df` S4 class object recorded
  as an opaque dataset value. Keep formal lists inference-only and returns
  uniformly `{opaque, unknown, na: true}` per the documented inventory
  convention, resolving `import(tibble)`. Part of the prioritized backlog
  in #43.

- Add stringr 0.0.1 with its complete 63-function export inventory from
  stringr 1.6.0. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(stringr)` for its 2,259 CRAN reverse dependencies.
  Part of the prioritized backlog in #43.

- Add glue 0.0.1 with its complete 16-function export inventory from
  glue 1.8.1. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(glue)` for its 975 CRAN reverse dependencies. Part
  of the prioritized backlog in #43.

- Add magrittr 0.0.1 with its complete 42-function export inventory from
  magrittr 2.0.5. Keep formal lists inference-only and returns uniformly
  `{opaque, unknown, na: true}` per the documented inventory convention,
  resolving `import(magrittr)` for its 2,255 CRAN reverse dependencies.
  Part of the prioritized backlog in #43.

- Add set6 0.0.1 and dictionar6 0.0.1 with complete export inventories from
  set6 0.2.4 and dictionar6 0.1.3. Record R6 generators as opaque values,
  keep function formals inference-only, and leave return types unknown.

- Add the exported `tags` value in htmltools 0.0.1 and its identical shiny
  re-export in shiny 0.0.2. Describe the lists under namespace/import lookup;
  keep individual tag-constructor results unspecified.

- Add ggplot2 0.0.3 with all 498 exported functions, 145 exported values, and
  11 lazy datasets, verified against ggplot2 4.0.3. Keep formals inference-only
  and results unknown; preserve the verified `.pt` scalar type and curate
  expression capture for aesthetic mappings, labels, `benchplot`, and rlang re-exports.

- Add grid 0.0.1 with all 248 exported function signatures and `emptyCoords`,
  inventoried from R 4.6.1. Keep returns unknown and formal lists inference-only;
  mark captured drawing expressions without claiming that they are forced.
- Add vctrs 0.0.1 with conservative declarations for `obj_is_list`, `vec_in`,
  `vec_set_union`, `vec_size`, and `vec_slice` used by the hermetic tidyverse audit,
  plus `vec_c`, `vec_cast_common`, `vec_recycle_common`, and `vec_size_common`.

### Function semantics

- Correct `file.path` recycling in base 0.0.18: the return length is
  `longest_arg_or_zero`, not `1`. ?file.path produces a path for every
  element only when every argument has positive length; any zero-length
  argument yields an empty character vector (unlike `paste`, which
  recycles `""` for zeros). Removes ry's false RY105 dead-guard claims on
  `length(file.path(...)) > 0` shapes (learnr, blogdown, pkgload).
- Correct `seq_len` in base 0.0.18: the result length is the *value* of
  `length.out` (`1:n`), not the argument's vector length. Expressed with
  the documented `return_length: param_value` mechanism — a literal count
  keeps the exact length, anything dynamic stays unknown — so
  `seq_len(nrow(df))` no longer claims length 1. Removes ry's false RY105
  claims on the brulee shape.

- Correct `mirai::status` in mirai 0.0.2: the formal is `.compute` (character,
  miraiCluster, or NULL), not `.x`, and the return is a named list. `connections`
  (integer) and `daemons` (character URL or `0L`) are always present; `mirai`
  (named integer) and `memory` (named numeric) appear only under a dispatcher, so
  no `columns` schema is declared. Verified against mirai 2.7.2 `R/daemons.R`
  source and runtime on R 4.6.1 with mirai 2.7.1; removes ry's false RY061 on
  `status()$mirai` and `status()$connections`.

- Keep `Find` results unknown in base 0.0.17. No match returns NULL or the
  supplied no-match value; a matching list element can have any length or
  contain missing values. Preserve callback invocation metadata without
  borrowing a scalar result from the input or predicate.

- Keep `Filter` and `Position` results unknown in base 0.0.16. Filtering can
  change length, introduce missing values, or dispatch to an arbitrary subset
  result; `Position` can return any supplied no-match value. Preserve callback
  invocation metadata independently of these result contracts.

- Describe `stats::model.extract` bare component names as quoted symbols in
  base 0.0.15. Keep frame evaluation ordinary and results unknown; do not claim
  arbitrary component expressions are never evaluated by coercion methods.

- Complete `expand.grid` formals and keep its result opaque. Ordinary results
  are data frames with vector columns; input subsetting methods can change the
  construction result through caller-frame effects.

- Complete `confint` formals and keep its dispatched result opaque with unknown
  length and possible missingness. Methods can return lists, and ordinary linear
  model confidence intervals can contain missing entries.

- Keep base `Reduce` and purrr `reduce` results opaque with unknown length and
  possible missingness. Initializers and callbacks can return arbitrary shapes;
  empty and singleton folds can return without invoking a callback.

- Complete `grep` formals and keep its result opaque: `value` selects matching
  strings or indices, long-vector indices can be double, and missing patterns
  can produce missing results. Verify modes, argument matching, and coercion in R.
- Declare full tidy-evaluation injection for `ggplot2::aes` aesthetics and
  `ggplot2::vars` dots, verified with symbol unquoting and list splicing.

- Keep `rapply` returns opaque: its default `how = "unlist"` flattens recursive
  results, while `"replace"` retains input structure and `"list"` returns a list.
  Remove the input-length claim from its simplification metadata; nested leaves
  and callback results can change output length. Runtime controls cover all modes.

- Keep `regmatches` returns opaque because match data and `invert` select
  between a character vector and lists of variable-length character vectors.
  Include the `invert` formal.
- Keep `sort` and `sort.int` returns opaque because `index.return = TRUE` produces a
  list instead of the input vector type. Complete their verified formals.

- Complete `matrix`, `array`, and row/column summary formals so named controls
  such as `byrow`, `dimnames`, `na.rm`, and `dims` can match their R arguments.

- Complete `delayedAssign` and `substitute` environment formals for argument
  matching; preserve their existing capture modes and inference-only parameters.

- Restore completed base higher-order formals and hermetic dependency metadata.
  Base is revision 0.0.18, purrr is 0.0.4, rlang is 0.1.4, and mirai is
  0.0.2 after the changes below.
- Declare sole-argument forcing contracts for base `force`, `identity`,
  `invisible`, `is.function`, `is.null`, `length`, `message`, `stop`, `typeof`,
  and `warning`, plus `rlang::abort`.
- Complete public base higher-order formal lists, including controls after
  `...`, for exact, partial, and positional argument matching. Remove the
  phantom `...` from `Reduce` and cover `Map`'s named-callback call shape.
- Correct purrr higher-order formal lists, seven callback positions, and
  `walk2` callback arity. Supply both callback arguments for `imap`; remove
  unsupported callback-result refinements from `accumulate` and `map_if`.
- Correct typed `map2_*` and `pmap_*` results to atomic vectors. Keep their
  lengths unknown because recycling and component sizes cannot be derived from
  one formal argument. Allow missing results throughout the typed map family.
- Correct constructor formals and distinguish size values from argument lengths.
  Declare typed callback requirements and tidy-evaluation/splicing modes.
- Declare `quoted_expression` evaluation for `base::quote`, `bquote`, and
  `expression`, alongside the existing `alist` declaration, and for
  `rlang::expr` and `quo`. Declare `captures_promise` for `base::substitute`
  and `rlang::exprs`, which can defuse the enclosing caller's supplied promise.
- For `base::delayedAssign`, mark only `value` as `captures_promise`. The
  target name `x` is evaluated to a string; `eval.env` and `assign.env` also evaluate
  normally. These changes cover the quoting helpers with existing stubs;
  they do not add stubs for `evalq`, `local`, or `makeActiveBinding`, or quoting
  metadata to rlang's `sym`, `abort`, `inform`, `new_formula`, or `new_quosure`.
- Make `rlang::quo(expr)` optional: `quo()` returns an empty quosure. Correct
  `rlang::env_get_list(default)` optionality and add five exported typed
  missing-value constants.
- Correct zero-argument declarations for base coercions. `as.raw` requires `x`;
  `as.character`, `as.double`, `as.integer`, `as.logical`, `as.numeric`, and
  `rep` accept omitted `x`, recorded explicitly as `required: false`.
  Add missing `...` formals to `as.double` and `as.logical`; `as.numeric`
  and `as.double` now agree. Keep `data`'s polymorphic return opaque.
- Record syntactic defaults separately from omittability. `Reduce(init)`,
  `exists(frame)`, `sample(size)`, `source(file)`, and `source(exprs)` can be
  omitted through `missing()` handling without having a default expression.
- Keep `base::rep` return length unknown; the retired `x_times` symbolic
  length is no longer supported by the consumer schema.
- Keep `vctrs::vec_in` NA-capable because `na_equal = FALSE` can produce
  missing results. Make its length unknown: it follows vector size rather than
  R length, so a three-row, two-column data frame produces three results.

### Dataset declarations

- Correct lengths and columns for `OrchardSprays` and `Theoph`; remove two
  phantom factor columns from `OrchardSprays`. Declare `rivers`, `discoveries`,
  and `WorldPhones` as double, and `pressure` as a 19-row, two-column data frame.
- Remove the nonexistent `USAccdeaths` alias in favor of `USAccDeaths`.
  Keep `.Options` opaque and NA-capable, and `sunspot.month`'s length unknown.
- Correct ordered-factor class order to `c("ordered", "factor")` for
  `CO2$Plant`, the three ordered `esoph` columns, `Loblolly$Seed`,
  `ChickWeight$Chick`, `DNase$Run`, `Indometh$Subject`, `Orange$Tree`, and
  `Theoph$Subject`.
- Declare `npk$N`, `npk$P`, and `npk$K` as integer factors, and `rock$area`
  as integer rather than double.
- Preserve complete grouped-data class vectors for `CO2`, `Theoph`,
  `ChickWeight`, `Loblolly`, `DNase`, `Indometh`, and `Orange`. Add the missing
  `ts` class for `freeny$y` and `c("matrix", "array")` for `WorldPhones`.
  Class order remains available to the consumer's S3 dispatch walk.

### Generators and update automation

- Prepare draft PRs for named packages or monthly upstream updates, preserving
  curated entries and reporting signature drift. Track packages bundled with
  base R, including grid, through the installed R release rather than CRAN;
  do not try to install those packages separately.
- Generate schema-2 drafts with exported re-exports and unknown returns that
  permit NA. Preserve structured parameters and curated formal order during NSE
  generation so positional callback metadata keeps its meaning.
- Update existing stub files even when directory names differ from package
  names. Reject duplicate package stub paths before writing.
- Keep enclosing parameters required when only a nested function calls
  `missing()` or `nargs()`. Apply the same scope rule in generators and audits.

### Validation and audits

- Inspect dataset missingness only for a non-NA claim, preventing warnings for
  opaque classed environments such as ggproto objects.

- Use ry for schema validation and move duplicate validator fixture coverage
  into the consumer. Resolve stub packages from their headers, including Rcpp
  and S7, without extra CI paths. Replace handwritten audit JSON readers with
  jsonlite.
- Fail the namespace audit on invalid formal names, while distinguishing
  reviewed forwarding. Add tests that prove audit failures are detected.
- Discover higher-order declarations in installed packages and verify formal
  order, callback positions, and structured `default`/`required` metadata
  against installed formals and reviewed omittability. The current inventory
  has 12 base and 25 purrr higher-order declarations.
- Witness quoted-expression and captured-promise behavior in R and rlang,
  including both the forced target name and deferred value of `delayedAssign`.
  Probe assertions through their declared `subject_param`; reject missing
  witness values rather than substituting `NULL`.
- Audit allowlisted zero-argument primitives against runtime behavior and
  formal sequences. A successful zero-argument call requires an optional first
  formal; `as.raw` rejects omission. Fail on an empty reviewed inventory.
- Audit all 119 base dataset declarations against the base namespace or the
  datasets lazy-data environment without inherited lookups. Check existence,
  mode, length, exact class order, and declared NA restrictions, including
  214 column declarations in 46 entries. Diagnose missing mode/length fields
  and named value failures; allow absent class/NA claims and treat `na: true`
  as a conservative upper bound. Document the default-search-path provenance
  of base dataset entries in the schema reference.

### Schema documentation

- Document the `longest_arg_or_zero` symbolic length in the schema
  reference: the recycling rule whose result is empty when any argument is
  empty, the ?file.path behavior that distinguishes it from `paste`'s
  `longest_arg`. Accepted by `ry typeshed validate` alongside the existing
  symbolic lengths.

- Document `na` semantics in the schema reference: `true` claims
  NA-capability, `false` claims never-NA, and an absent field declares
  neither way and is not a non-NA guarantee. Record the inventory convention
  of uniform `na: true` on opaque entries with unknown missingness
  (ggplot2, grid, vctrs, set6, dictionar6), reserving `na: false` for values
  known never to be NA such as the htmltools/shiny `tags` lists.

## [0.4.0] - 2026-07-24

Schema 2 release for ry 0.7.0 function-semantics debt. This is a deliberate
schema bump: consumers must update to a schema-2-capable ry before vendoring
this release.

### Declarative semantics

- Added reusable `predicate` metadata and corrected `rlang::is_null` to its
  real required `x` formal, scalar non-missing logical return, and NULL
  predicate target.
- Added provenance-gated `assertion` metadata for the real standalone rlang
  `check_bool`, `check_string`, `check_number_whole`, `check_number_decimal`,
  and `check_data_frame` helpers. Only the documented `arg`/`call`
  standalone-types-check fingerprint is accepted.
- Added sound `return_length` rules: `base::intersect` preserves the exact
  fact that an empty input yields an empty result (all other bounded lengths
  remain unknown), while `paste`/`paste0` distinguish recycled values from `sep`,
  `collapse`, and `recycle0`, including all-empty, collapse, and `recycle0`
  outcomes.
- Added `conditional_scope_effect` and accurately declared `base::source`:
  default sourcing affects the current scope only at top level, while
  `local = TRUE` affects a caller frame.
- Completed base `paste`, `paste0`, and `source` public formal sequences for
  exact argument matching.

### Validation and audits

- Added a strict schema-contract validator with valid/invalid fixtures and a
  provenance audit against installed base R and rlang. The audit verifies the
  argument-binding names, controls, targets, and outcomes for every declared
  intersect, paste/paste0, source, predicate, and assertion semantic.
- CI runs the new schema validator and function-semantics provenance audit, pinned
  to schema-2 consumer ry commit `65a009be4005e0357d72b05663b913cdd4fc46f2`.
  That cross-repository bootstrap commit must be pushed to ry before this CI
  checkout can resolve; no ry release is required. Its vendored `SOURCE` may
  retain the prior r-typeshed stub commit because these final changes only
  affect CI/docs and the stubs are byte-identical.

## [0.3.0] - 2026-07-17

Driven by the ry 0.5.0 top-500 CRAN audit and the subsequent
generalization pass: stub-data fixes for the largest measured
false-positive families, three new metadata capabilities, and two new
package stubs that let ry drop its remaining hardcoded package knowledge.

### Schema additions (documented in SCHEMA.md)

- `no_return: true` function metadata: the call never returns
  (`base::stop`, `q`, `quit`; `rlang::abort`; `cli::cli_abort`). Lets the
  checker narrow guard-clause continuations from data instead of a
  hardcoded name list.
- `captures_promise` eval mode: the parameter's argument is captured
  unevaluated (rlang `enquo`/`enexpr`/`ensym`, plural forms, `quos`).
  Drives the checker's user-NSE quoting detection and forwarding.
- `data_mask_source: "<param>"` function metadata: named arguments with a
  `data_mask` eval mode evaluate inside the named parameter rather than
  the first argument. Used by formula interfaces where `data` is not
  argument 1.

### New stubs

- rlang (438 exports) and cli (213 exports), generated mechanically, with
  hand-curated `no_return` and `captures_promise` metadata.

### Fixed stub data (audit-verified false positives)

- `base::readLines` — `con` has a default (`stdin()`); was wrongly
  required (RY091 on every `readLines()`).
- `base::tapply` — gained a `higher_order` simplify spec and an opaque
  fallback return; was typed plain `list`, flagging valid array
  arithmetic (RY040).
- `base::mapply` — result kind is now `simplify` (`SIMPLIFY = TRUE`
  default); was `list_of_callback_return`.
- `base::append` — returns the concatenation of its arguments; was
  `arg0`, so `append(NULL, x)` stayed length 0 (RY001/RY002 cascades).
- `base::data`, `load`, `source`, `sys.source` — declared
  `scope_effect: unknown_bindings` (they inject statically unknowable
  bindings).
- stats/base formula interfaces (`lm`, `glm`, `aov`, …) and survival
  (`survfit`, `coxph`, `survreg`, `survdiff`) — `weights`/`subset`/
  `offset`/`id`/`cluster`/`istate` evaluate in the `data` mask via
  `data_mask_source`.
- shiny — NSE metadata for `reactive`, `observe`, `observeEvent`,
  `eventReactive`, `isolate`, the `render*` family, and `testServer`
  (quoted expressions), plus return types.

### Generators and audit

- New `scripts/param_optionality.R` (shared by `gen_typeshed.R` and
  `audit_typeshed.R`): AST-based detection of `missing(param)` /
  `maybe_missing(param)` / `nargs()` handling, so parameters that are
  optional-by-convention are never emitted as `required` (the
  `rlang::env_get(default=)` false-positive class). The audit reports
  eight base-R candidates of the same shape (`.libPaths::new`,
  `glm::data`, `read.table::file`, …) — left unchanged pending
  corpus corroboration.
- `audit_typeshed.R` — dependency-free formals comparison against the
  local R installation (`--base-formals-only` mode); re-running it now
  reports zero required/default mismatches.

## [0.2.0] - 2026-07-16

- CI runs the generators on every push: `gen_standard_globals.R --check`
  staleness gate and the namespace audit (`audit_typeshed.R`) via
  r-lib/actions setup-r.
- Audit understands re-exports; dropped the fabricated `purrr::vec_sort`
  and dbplyr test-helper stubs.
- Harvest registered-but-unexported S3 methods; declare `alist()`
  quoting.
- README: fixed the ry link; documented the NSE/base generators in the
  contribution flow.

## [0.1.0] - 2026-07-13

- Initial import of base R and ten package stubs from ry.
- The imported data was verified losslessly before the temporary import-verification script was removed.
- `scripts/gen_standard_globals.R`: mechanical generation of the base
  `globals.ambient` / `globals.ambient_functions` split from a local R
  installation (with `--check` staleness mode), plus a mechanical dataset
  inventory via `data(package = ...)`; base symbol existence is now closed
  by construction.
- Expanded `base` stubs: ambient value/function split (2000+ functions),
  datasets, and mask/eval metadata for `subset`/`transform`/`with`.
- New package stubs: dbplyr, igraph, recipes, withr, R6, S7, patrick, rex,
  rlist, box, zeallot, future, bench — covering the NSE and injected-binding
  semantics identified by the top-300 CRAN audit.
- Expanded dplyr, tidyr, and survival stubs with data-mask/tidy-select
  parameter metadata.
- New `injects` function metadata in the schema (documented in SCHEMA.md):
  declares bindings a function makes visible inside specific arguments,
  either fixed names (R6 `self`/`private`/`super`) or names taken from
  string arguments (`withr::with_tempfile`).
- `scripts/gen_nse_metadata.R`: derives `data_mask`/`tidy_select` eval
  metadata mechanically from installed packages' Rd documentation markers
  (`<data-masking>`/`<tidy-select>`); full dplyr/tidyr coverage and a new
  tidyselect stub are generated this way.
- New `scope_effect: unknown_bindings` function metadata: marks calls that
  make the caller's scope unanalyzable (`base::attach`, `Rcpp::sourceCpp`).
- Further new stubs: foreach, shiny (`testServer` injects
  `session`/`input`/`output`), Rcpp, tinytest.
