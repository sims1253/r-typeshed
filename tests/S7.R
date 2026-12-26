#!/usr/bin/env Rscript
# Compare the bundled S7 inventory with the installed CRAN namespace (#138).
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "S7"
version <- "1.0.1"
source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(
  root, pkg, version,
  check_partial = TRUE,
  allow_structured_params = TRUE
)

# Preserve curated injects on new_class and binding/quoting semantics on `:=`.
stopifnot(length(doc$functions$new_class$injects) == 1L)
stopifnot(identical(
  unlist(doc$functions$new_class$injects[[1]]$names),
  c("self", "private", "super")
))
stopifnot(identical(
  doc$functions[[":="]]$eval,
  list(lhs = "quoted_symbol", rhs = "quoted_expression")
))
stopifnot(identical(doc$functions[[":="]]$scope_effect, "unknown_bindings"))
stopifnot(identical(
  doc$functions$new_object$params[[1]],
  list(name = "_parent", required = TRUE)
))
stopifnot(identical(doc$functions$deprecated_generic$params[[2]], "dispatch_args"))

# Partial-stub completeness markers on intentionally partial stubs (#138).
for (rel in c("stubs/withr/withr.json", "stubs/rex/rex.json")) {
  partial_doc <- jsonlite::read_json(file.path(root, rel))
  stopifnot(isTRUE(partial_doc$partial))
}

# Local runtime witness: S7 class definition using exported class_double and `:=`.
`:=` <- S7::`:=`
Range := S7::new_class(
  properties = list(start = S7::class_double, end = S7::class_double)
)
stopifnot(exists("Range", inherits = FALSE))
stopifnot(identical(Range@name, "Range"))
r <- Range(start = 1, end = 10)
stopifnot(S7::S7_inherits(r, Range))
stopifnot(identical(r@start, 1), identical(r@end, 10))

cat("S7 exports, values, formals, injects, := semantics, and partial markers verified.\n")
