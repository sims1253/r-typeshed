#!/usr/bin/env Rscript
# Compare the bundled R6 inventory with the installed CRAN namespace (#148).
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "R6"
version <- "2.6.1"

if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}

doc <- jsonlite::read_json(file.path(root, "stubs", "R6", "R6.json"))
stopifnot(!isTRUE(doc$partial))

exports <- getNamespaceExports(pkg)
functions <- exports[vapply(exports, function(name) {
  is.function(getExportedValue(pkg, name))
}, logical(1))]
values <- setdiff(exports, functions)

stopifnot(setequal(names(doc$functions), functions))
stopifnot(length(values) == 0L)
stopifnot(is.null(doc$datasets) || length(doc$datasets) == 0L)

for (name in functions) {
  sig <- doc$functions[[name]]
  param_names <- vapply(sig$params, function(p) {
    if (is.character(p)) p else p$name
  }, character(1))
  expected_params <- names(formals(getExportedValue(pkg, name)))
  if (is.null(expected_params)) expected_params <- character(0)
  stopifnot(identical(param_names, expected_params))
}

# Preserve curated injects on R6Class.
stopifnot(length(doc$functions$R6Class$injects) == 1L)
stopifnot(identical(
  unlist(doc$functions$R6Class$injects[[1]]$names),
  c("self", "private", "super")
))

# Pin predicate return contracts.
logical_scalar <- list(mode = "logical", length = "1", na = FALSE)
stopifnot(identical(doc$functions$is.R6$return, logical_scalar))
stopifnot(identical(doc$functions$is.R6Class$return, logical_scalar))

# Verify registered S3 methods match the installed namespace.
ns <- getNamespace(pkg)
s3_tbl <- getNamespaceInfo(pkg, "S3methods")
expected_s3 <- sort(paste(s3_tbl[, 1], s3_tbl[, 2], sep = "."))
stub_s3 <- sort(vapply(doc$s3_methods, function(m) {
  paste(m$generic, m$class, sep = ".")
}, character(1)))
stopifnot(identical(stub_s3, expected_s3))

# Live-R witnesses for is.R6 and is.R6Class.
Thing <- R6::R6Class("Thing", public = list(run = function() 1))
inst <- Thing$new()
for (x in list(NULL, NA, 1L, "a", list(), Thing, inst)) {
  r1 <- R6::is.R6(x)
  r2 <- R6::is.R6Class(x)
  stopifnot(is.logical(r1), length(r1) == 1L, !is.na(r1))
  stopifnot(is.logical(r2), length(r2) == 1L, !is.na(r2))
}
stopifnot(R6::is.R6Class(Thing), !R6::is.R6(Thing))
stopifnot(R6::is.R6(inst), !R6::is.R6Class(inst))

cat("R6 2.6.1 exports, formals, S3 methods, injects, and predicates verified.\n")
