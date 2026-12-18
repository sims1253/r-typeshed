#!/usr/bin/env Rscript
# Compare the bundled purrr inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "purrr"
version <- "1.3.0"

if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}
doc <- jsonlite::read_json(file.path(root, "stubs", pkg, paste0(pkg, ".json")))
stopifnot(is.null(doc$partial) || isFALSE(doc$partial))

exports <- getNamespaceExports(pkg)
functions <- exports[vapply(exports, function(name) {
  is.function(getExportedValue(pkg, name))
}, logical(1))]
values <- setdiff(exports, functions)
lazydata <- asNamespace(pkg)$.__NAMESPACE__.$lazydata
if (is.environment(lazydata)) {
  values <- union(values, setdiff(ls(lazydata, all.names = TRUE), functions))
}

stopifnot(setequal(names(doc$functions), functions))
stopifnot(setequal(names(doc$datasets), values))

# purrr::is_null re-exports rlang::is_null (primitive base::is.null), so its
# formal list is hand-curated rather than empty from formals().
stopifnot(identical(doc$functions[["is_null"]]$params, list(list(name = "x", required = TRUE))))

cat("purrr complete export inventory verified.\n")
