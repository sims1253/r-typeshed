#!/usr/bin/env Rscript
# Compare the bundled recipes inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "recipes"
version <- "1.4.0"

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

cat("recipes complete export inventory verified.\n")
