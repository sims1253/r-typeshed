# Contributing to r-typeshed

Stubs describe package behavior for [ry](https://github.com/sims1253/ry).
Use the [schema reference](schema/SCHEMA.md) when editing them and check
[consumer compatibility](README.md#versioning) before validation.

## Adding a package

Run commands from the repository root. Install `jsonlite` and the R package
you want to describe before running either generator.

1. Create `stubs/<package>/` and save the generator's JSON output to
   `stubs/<package>/<package>.json`. The generator writes to standard output;
   it does not save a file. For example, for a new `digest` stub:

   ```bash
   mkdir -p stubs/digest
   Rscript --vanilla scripts/gen_typeshed.R digest > stubs/digest/digest.json
   ```

   For an existing package, use [Package update drafts](#package-update-drafts)
   to preserve its curated entries.
2. For packages that document NSE per argument with `<data-masking>` /
   `<tidy-select>` Rd markers (tidyverse style), run
   `Rscript --vanilla scripts/gen_nse_metadata.R <package>` to derive the `eval`
   metadata from the installed package.
   For other packages (or to audit `captures_promise` and `quoted_expression`
   candidates across any installed package), run the runtime promise-witness
   candidate generator:

   ```bash
   Rscript --vanilla scripts/gen_nse_observed.R <package> --output review-nse.json
   ```

   `gen_nse_observed.R` combines `delayedAssign` forcing sentinels, error-on-eval
   sentinels, data-mask differential probes, forwarding wrappers, closure AST
   inspection (`substitute`, `match.call`, `sys.call`, excluding label-only
   `deparse(substitute(x))`), and S3 method dispatch. It emits a JSON review
   report with provenance, per-formal evidence, disagreements against existing
   stub `eval` entries, and unannotated candidates — and refuses to write into
   `stubs/` directly.
3. Hand-curate return types, remaining evaluation modes, `injects`,
   `injection`, and `scope_effect` entries, aliases, datasets, and methods.
   If a hand-authored stub intentionally covers only a subset of the
   package's exports rather than a complete export inventory, set
   `"partial": true` at the top level so consumers keep the package's
   namespace open for unlisted exports.
4. Run the [local checks](#local-checks).
5. Open a pull request containing `stubs/<package>/<package>.json`.

The generators produce drafts for review. Replace the generated `"draft"`
version with a stub data revision before submitting it. Record each stub data
change under `[Unreleased]` in `CHANGELOG.md`. NSE generation writes
to the existing stub file, even when its directory uses different capitalization,
and preserves curated evaluation metadata and parameter order. New parameters
are appended so positional metadata keeps its meaning. Review the order against
the installed package before submitting changes. The generator stops if multiple
files match the package name.

## Local checks

Install the same pinned R dependencies used by CI (plus the archived `set6`
oracle packages):

```bash
Rscript --vanilla -e 'if (!requireNamespace("pak", quietly = TRUE)) install.packages("pak", repos = "https://cloud.r-project.org"); pak::pkg_install(system2("Rscript", c("--vanilla", "scripts/render_ci_packages.R", "pinned"), stdout = TRUE))'
Rscript --vanilla tests/install_set6_deps.R
```

Run the unified regression suite and audits (discovers all `tests/*.R`
automatically, plus the repo-level audits including the `length: argN`
argument-recycling audit and the pinned return-example audit):

```bash
Rscript --vanilla scripts/run_tests.R --suite required
ry typeshed validate stubs/
```

To inspect discovered checks without running them, run the advisory upstream
drift probes, or run the argument-recycling or return-example audits standalone:

```bash
Rscript --vanilla scripts/run_tests.R --suite required --list
Rscript --vanilla scripts/run_tests.R --suite drift
Rscript --vanilla scripts/audit_arg_recycling.R
Rscript --vanilla scripts/audit_return_examples.R
```

Run the inference gate (needs a pinned-ry build; see below):

```bash
scripts/inference_gate.sh <ry-binary> stubs/
scripts/inference_mutation_test.sh <ry-binary>
scripts/embedded_inference_gate.sh <ry-embedded-binary> stubs/
```

The namespace audit skips packages that are not installed. Install the package
you changed to check its declarations. Schema validation checks every stub,
but does not verify its behavior against R.

## Pinned return examples

Pinned return examples live in sidecar files under `examples/<package>.json`
(conforming to `schema/examples.schema.json`) so `stubs/<package>/<package>.json`
remains strictly compatible with `ry typeshed validate` (`deny_unknown_fields`).
Each entry pairs a self-contained R `call` expression with expected live-R
observations (`typeof`, `class`, `length`, `anyNA`, `is_null`).

`scripts/audit_return_examples.R` (run automatically by
`scripts/run_tests.R --suite required`) evaluates each package's examples in a
fresh `Rscript --vanilla` subprocess and verifies both that the live R result
matches `expect` and that the stub's declared `return`, `return_length`, and
`return_mode` contracts are consistent with that result. Packages that are not
installed are skipped cleanly, matching `audit_typeshed.R`.

## Inference gate

Schema validation agrees on JSON vocabulary; it cannot tell whether the
checker reads a declaration the way R behaves. The consumer CI job runs
schema validation, inference, and its mutation self-test using one build of
the pinned ry from `.github/ry-consumer`. It reuses that exact executable
while the consumer revision, compiler, and build configuration are unchanged.
The inference step runs `tests/inference/` through the
checker's inference with the candidate stubs, and asserts inferred types
and diagnostic identities — not just counts.

- `tests/inference/*-clean.R` must check with zero diagnostics;
  `*-diag.R` must produce exactly the diagnostics in
  `tests/inference/expectations.json` (rule code, severity, line, column).
- `tests/inference/dump-*.R` pin inferred binding types in
  `tests/inference/dump-expectations.json`. `dump-types` has no
  `--typeshed` flag at the pin, so the gate stages the fixtures in a
  scratch project whose `ry.toml` points at the candidate stubs.
- The corpus covers semantic fixes across fixture families (including `append`,
  `as.vector`, `AIC`, density lengths, `R.Version`, complex-math union
  returns, `vapply` templating, `data()` unknown bindings, partial stubs,
  `S7`/`R6`, `covr`, and `model_fit` returns), verifying corrected inference
  behavior alongside diagnostic controls where present.
- `scripts/inference_mutation_test.sh` is the self-test: it copies
  `stubs/`, applies a deliberate schema-valid semantic mutation (for
  example reverting `dnorm`'s length to `"arg0"`), and asserts the gate
  fails with useful expected/actual output. A green gate run means
  little without it — run the self-test after touching the corpus.
- The gate is hermetic: it sets `RY_NO_INSTALLED_LIBRARIES=1`, so a
  package installed on the machine cannot supply or gate a name the
  candidate stubs should supply or miss.
  `scripts/inference_mutation_test.sh <ry-binary> installed-library`
  plants a library whose `dplyr` exports only `select`, shows that it
  turns `box-installed-namespace-clean.R` into an `RY010` when ry may
  read libraries, and requires the gate to stay green.
- The gate proves the candidate stubs supplied each fact two ways: the
  `--typeshed` override (plus the `ry.toml` override for `dump-types`)
  selects the candidate tree, and a stale-embedded cross-check re-runs
  the dump fixtures with no override, where the release binary's older
  embedded snapshot must still show the pre-fix facts. If a future pin
  refreshes the embedded catalog past these fixes, that cross-check
  degrades to a warning rather than failing the job.
- Because `--typeshed` registers stubs as user overrides and disables
  `SpecialCallProvenance::Proven`, the `embedded-consumer` CI job also builds
  the pinned `ry` with candidate `stubs/` vendored into
  `crates/ry-typeshed/vendor/` and runs `scripts/embedded_inference_gate.sh`
  over `tests/inference/embedded/` without `--typeshed`.

How a schema change lands in ry first: the checker and its schema
vocabulary live in the ry repository, so new return kinds, metadata, or
inference rules are implemented and released there. This repo then
adopts the new vocabulary in stubs, and the pin in
`.github/ry-consumer` advances to the ry revision whose release notes
cover the change. The inference corpus only uses vocabulary the pinned
ry understands; when the pin advances, extend the fixtures to the newly
supported semantics and refresh any stale-embedded expectations.

Intentionally uncovered: precise recycling rules the schema cannot
express (densities stay `unknown` rather than claiming a rule), S3
dispatch precision beyond the conservative opaque returns, overloads
that depend on argument counts (multi-model `AIC`), and the remaining
distribution families noted in PR #70. The corpus is representative by
design — a changed stub with no fixture is a changed stub with no net.

The set6 and dictionar6 inventories use archived CRAN releases. Install `R6`,
`Rcpp`, and `checkmate`, then run `Rscript --vanilla tests/install_set6_deps.R`
before their runtime checks. The installer uses ooplah 0.2.0, dictionar6 0.1.3,
and set6 0.2.4, matching the package versions in the corpus investigation.

## Package update drafts

In Actions, run **Prepare typeshed updates** and enter a package name. This
works for a new package or one with existing stubs. From the command line:

```bash
gh workflow run update-typeshed.yml --repo sims1253/r-typeshed -f package=dplyr
```

The same workflow checks upstream versions daily and opens a capped batch of
draft PRs (default 4 per run, configurable via `max_packages`), prioritizing
the least-recently-updated stubs first and skipping packages with an open
automation draft. An empty package input runs that check immediately. CRAN supplies package
releases; `cmdstanr` uses Stan's R-universe repository. Base-priority packages
such as `base` and `grid` follow the R installation used by CI and do not need
a separate package install.

Each selected package gets a draft PR. The generators add missing exported
functions with unknown return types and derive documented NSE metadata.
Existing curated entries stay intact, including positional callback metadata.
Formal-name and declared-requiredness changes, and entries no longer exported,
are listed for review. Return behavior and default-value changes still need
manual inspection. Base updates refresh only its generated inventory.

The PR includes schema-validation and R-audit results, including failures that
need cleanup. An open automation draft is left alone so reruns cannot overwrite
reviewer edits. Approve any waiting CI workflows in GitHub, curate the draft,
and mark it ready for review; this workflow never merges its own PRs.

`upstream-versions.json` tracks observed package releases separately from stub
data revisions. Its initial baseline records versions observed on 2026-09-06;
it does not claim that every curated signature was verified against those
versions. Subsequent draft PRs record the installed version used to generate
their updates. A release with no generated code changes can therefore produce
a version-only PR with review notes.

## Generated base inventory

`stubs/base/base.json`'s ambient symbol split and dataset inventory are
generated by `scripts/gen_standard_globals.R` from a local R
installation; CI runs its `--check` mode so the file cannot go stale
silently.

## Offline observed-type harness

`scripts/trace_observed_types.R` is an offline, out-of-process stub review
tool (tooling only: `ry` itself never runs R). For an installed package, it
instruments exported functions with lightweight `base::trace()` exit hooks,
runs the package's Rd examples (and optionally installed tests or custom R
scripts), records observed return `typeof`, `class`, `length` (including
relative `argN` lengths), `anyNA`, and `is.null`, and diffs them against the
stub's declared return contract:

```bash
Rscript --vanilla scripts/trace_observed_types.R glue --examples
Rscript --vanilla scripts/trace_observed_types.R stats --functions sd,lm,rnorm,quantile --examples
Rscript --vanilla scripts/trace_observed_types.R stats --no-examples --script path/to/probe.R --json-out report.json
```

Pass `--json` for structured JSON on stdout, `--json-out <path>` to save the
JSON report alongside the human-readable summary, `--tests` to include
installed package tests, or `--fail-on-suspect` to exit non-zero when suspect
candidates are found. Diffs are review candidates only and are never
auto-applied to stubs. Note that `base::trace()` exit hooks cannot observe
functions that call `on.exit(..., add = FALSE)` internally (such functions
override the installed exit hook and report zero observations); see `#160` for
the optional one-time OOPSLA'20 signature corpus bootstrap pass deferred from
`#115`.
