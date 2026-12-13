#!/usr/bin/env Rscript
# Compare the bundled dplyr inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "dplyr"
version <- "1.2.1"

if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}
doc <- jsonlite::read_json(file.path(root, "stubs", pkg, paste0(pkg, ".json")))
# #180: dplyr must remain partial=false (absent or FALSE) so library(dplyr)
# does not suppress RY010 across callers.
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

# #180: set-operation re-exports and if_else must carry `...` so ry does not
# fall back to base set-ops without `...`.
param_names <- function(sig) {
  vapply(sig$params, function(p) if (is.character(p)) p else p$name, character(1))
}
for (fn in c("intersect", "union", "setdiff", "setequal", "symdiff")) {
  stopifnot(identical(param_names(doc$functions[[fn]]), c("x", "y", "...")))
}
stopifnot("..." %in% param_names(doc$functions[["if_else"]]))

cat("dplyr complete export/lazydata inventory and set-op re-exports verified.\n")
