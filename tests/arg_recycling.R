#!/usr/bin/env Rscript
# Regression tests for scripts/audit_arg_recycling.R:
# 1. Simulated unfixed length: "arg0" declarations for round, signif, log,
#    startsWith, endsWith, and substring must each be caught and fail exit 1.
# 2. Valid length: "arg0" / "arg1" / "arg2" declarations must pass exit 0.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1L]]))))
audit_script <- file.path(root, "scripts", "audit_arg_recycling.R")
rscript <- file.path(R.home("bin"), "Rscript")

run_audit <- function(functions) {
  fixture <- tempfile("recycling-audit-")
  on.exit(unlink(fixture, recursive = TRUE), add = TRUE)
  dir.create(file.path(fixture, "base"), recursive = TRUE)
  jsonlite::write_json(
    list(schema_version = "2", package = "base", version = "0.0.0", functions = functions),
    file.path(fixture, "base", "base.json"),
    auto_unbox = TRUE
  )
  output <- suppressWarnings(system2(
    rscript,
    c("--vanilla", shQuote(audit_script), "--stubs-dir", shQuote(fixture)),
    stdout = TRUE,
    stderr = TRUE
  ))
  status <- attr(output, "status")
  if (is.null(status)) status <- 0L
  list(status = as.integer(status), output = output)
}

# 1. Every historical recycling bug (plus variadic `file.exists`) must fail when
#    declared as length: "arg0".
unfixed <- list(
  round = list(params = list("x", "digits"), return = list(mode = "double", length = "arg0")),
  signif = list(params = list("x", "digits"), return = list(mode = "double", length = "arg0")),
  log = list(params = list("x", "base"), return = list(mode = "double", length = "arg0")),
  startsWith = list(params = list("x", "prefix"), return = list(mode = "logical", length = "arg0")),
  endsWith = list(params = list("x", "suffix"), return = list(mode = "logical", length = "arg0")),
  substring = list(params = list("text", "first", "last"), return = list(mode = "character", length = "arg0")),
  file.exists = list(params = list("..."), return = list(mode = "logical", length = "arg0"))
)

bad <- run_audit(unfixed)
stopifnot(identical(bad$status, 1L))
for (fn in names(unfixed)) {
  stopifnot(any(grepl(paste0("base::", fn, " declares length: arg0"), bad$output, fixed = TRUE)))
}

# 2. Valid length: argN entries (unary and multi-formal) must pass.
valid <- list(
  abs = list(params = list("x"), return = list(mode = "opaque", length = "arg0")),
  substr = list(params = list("x", "start", "stop"), return = list(mode = "character", length = "arg0")),
  grepl = list(params = list("pattern", "x"), return = list(mode = "logical", length = "arg1")),
  gsub = list(params = list("pattern", "replacement", "x"), return = list(mode = "character", length = "arg2")),
  chartr = list(params = list("old", "new", "x"), return = list(mode = "character", length = "arg2"))
)
good <- run_audit(valid)
stopifnot(identical(good$status, 0L))
stopifnot(any(grepl("0 recycling violations", good$output, fixed = TRUE)))

cat("Argument-recycling audit detection and valid-entry controls verified.\n")
