#!/usr/bin/env Rscript
# Regression and mutation self-tests for scripts/audit_return_examples.R:
# 1. Bogus stub return claims (wrong mode on base::"/", wrong class, wrong
#    fixed/symbolic length, wrong na: false) must fail exit 1 with clear
#    diagnostics.
# 2. Wrong example expectations and missing stub functions must fail exit 1.
# 3. Uninstalled packages in examples/ must be skipped cleanly (exit 0).
# 4. The real repository examples/ against stubs/ must pass exit 0.

args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1L]]))))
audit_script <- file.path(root, "scripts", "audit_return_examples.R")
rscript <- file.path(R.home("bin"), "Rscript")

run_fixture_audit <- function(stub_docs, example_docs) {
  fixture <- tempfile("return-examples-test-")
  on.exit(unlink(fixture, recursive = TRUE), add = TRUE)
  stubs_dir <- file.path(fixture, "stubs")
  examples_dir <- file.path(fixture, "examples")
  dir.create(stubs_dir, recursive = TRUE)
  dir.create(examples_dir, recursive = TRUE)

  for (pkg in names(stub_docs)) {
    dir.create(file.path(stubs_dir, pkg), recursive = TRUE)
    jsonlite::write_json(
      stub_docs[[pkg]],
      file.path(stubs_dir, pkg, paste0(pkg, ".json")),
      auto_unbox = TRUE
    )
  }
  for (pkg in names(example_docs)) {
    jsonlite::write_json(
      example_docs[[pkg]],
      file.path(examples_dir, paste0(pkg, ".json")),
      auto_unbox = TRUE
    )
  }

  output <- suppressWarnings(system2(
    rscript,
    c("--vanilla", shQuote(audit_script),
      "--stubs-dir", shQuote(stubs_dir),
      "--examples-dir", shQuote(examples_dir)),
    stdout = TRUE,
    stderr = TRUE
  ))
  status <- attr(output, "status")
  if (is.null(status)) status <- 0L
  list(status = as.integer(status), output = output)
}

# 1. Cautionary example from #114: base::"/" falsely claiming mode: "integer"
#    on `10L / 3L` (which returns double 3.333333 in R) must fail exit 1.
bad_mode <- run_fixture_audit(
  stub_docs = list(
    base = list(
      schema_version = "2",
      package = "base",
      version = "0.0.0",
      functions = list(
        "/" = list(
          params = list("e1", "e2"),
          return = list(mode = "integer", length = "longest_arg_or_zero", na = TRUE)
        )
      )
    )
  ),
  example_docs = list(
    base = list(
      schema_version = "1",
      package = "base",
      functions = list(
        "/" = list(
          list(
            call = "10L / 3L",
            expect = list(typeof = "double", length = 1L, anyNA = FALSE)
          )
        )
      )
    )
  )
)
stopifnot(
  identical(bad_mode$status, 1L),
  any(grepl("base::/ declares return mode 'integer', but `10L / 3L` returned 'double'",
            bad_mode$output, fixed = TRUE))
)

# 2. Wrong class, wrong length (literal & arg0), and wrong na: false on stub.
bad_contracts <- run_fixture_audit(
  stub_docs = list(
    base = list(
      schema_version = "2",
      package = "base",
      version = "0.0.0",
      functions = list(
        cut = list(
          params = list("x", "breaks", "labels"),
          return = list(mode = "integer", length = "arg0", class = list("factor"), na = TRUE)
        ),
        round = list(
          params = list("x", "digits"),
          return = list(mode = "double", length = "arg0", na = TRUE)
        ),
        length = list(
          params = list("x"),
          return = list(mode = "integer", length = "2", na = FALSE)
        ),
        sum = list(
          params = list("...", "na.rm"),
          return = list(mode = "integer", length = "1", na = FALSE)
        )
      )
    )
  ),
  example_docs = list(
    base = list(
      schema_version = "1",
      package = "base",
      functions = list(
        cut = list(
          list(call = "cut(1:10, 3, labels = FALSE)",
               expect = list(typeof = "integer", class = list("integer"), length = 10L, anyNA = FALSE))
        ),
        round = list(
          list(call = "round(1.23, c(0, 1, 2))",
               expect = list(typeof = "double", length = 3L, anyNA = FALSE))
        ),
        length = list(
          list(call = "length(1:5)",
               expect = list(typeof = "integer", length = 1L, anyNA = FALSE))
        ),
        sum = list(
          list(call = "sum(c(1L, NA_integer_))",
               expect = list(typeof = "integer", length = 1L, anyNA = TRUE))
        )
      )
    )
  )
)
stopifnot(
  identical(bad_contracts$status, 1L),
  any(grepl("base::cut declares return class [factor]", bad_contracts$output, fixed = TRUE)),
  any(grepl("base::round declares return length 'arg0' (1)", bad_contracts$output, fixed = TRUE)),
  any(grepl("base::length declares return length '2'", bad_contracts$output, fixed = TRUE)),
  any(grepl("base::sum declares return na: false", bad_contracts$output, fixed = TRUE))
)

# 3. Wrong example `expect` and missing stub function must fail exit 1.
bad_expect <- run_fixture_audit(
  stub_docs = list(
    base = list(
      schema_version = "2",
      package = "base",
      version = "0.0.0",
      functions = list(
        cut = list(
          params = list("x", "breaks"),
          return = list(mode = "integer", length = "arg0", na = TRUE)
        )
      )
    )
  ),
  example_docs = list(
    base = list(
      schema_version = "1",
      package = "base",
      functions = list(
        cut = list(
          list(call = "cut(1:10, 3)", expect = list(length = 5L))
        ),
        nonexistent_fn = list(
          list(call = "nonexistent_fn()", expect = list(length = 1L))
        )
      )
    )
  )
)
stopifnot(
  identical(bad_expect$status, 1L),
  any(grepl("expected length 5, got 10", bad_expect$output, fixed = TRUE)),
  any(grepl("base::nonexistent_fn is not declared", bad_expect$output, fixed = TRUE))
)

# 4. Uninstalled package in examples/ must be skipped cleanly (exit 0).
uninstalled <- run_fixture_audit(
  stub_docs = list(
    rt_nonexistent_pkg_xyz = list(
      schema_version = "2",
      package = "rt_nonexistent_pkg_xyz",
      version = "0.0.0",
      functions = list(
        foo = list(params = list(), return = list(mode = "integer", length = "1", na = FALSE))
      )
    )
  ),
  example_docs = list(
    rt_nonexistent_pkg_xyz = list(
      schema_version = "1",
      package = "rt_nonexistent_pkg_xyz",
      functions = list(
        foo = list(list(call = "rt_nonexistent_pkg_xyz::foo()", expect = list(length = 1L)))
      )
    )
  )
)
stopifnot(
  identical(uninstalled$status, 0L),
  any(grepl("SKIP: package rt_nonexistent_pkg_xyz is not installed", uninstalled$output, fixed = TRUE))
)

# 5. Real repository examples/ must pass against real stubs/.
real_out <- suppressWarnings(system2(
  rscript,
  c("--vanilla", shQuote(audit_script)),
  stdout = TRUE,
  stderr = TRUE
))
real_status <- attr(real_out, "status")
if (is.null(real_status)) real_status <- 0L
stopifnot(
  identical(as.integer(real_status), 0L),
  any(grepl("with 0 violations.", real_out, fixed = TRUE))
)

cat("Pinned return-example audit detection, skip semantics, and repository corpus verified.\n")
