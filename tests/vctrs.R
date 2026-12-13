#!/usr/bin/env Rscript
# Compare the bundled vctrs inventory with the installed CRAN namespace.
# Many tidyverse packages (`purrr`, `dplyr`, `tidyr`, `ggplot2`, `tibble`)
# whole-package `import(vctrs)`, so a complete inventory keeps RY010 active
# and preserves strict scalar-assertion proofs without needing vctrs installed.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "vctrs"
version <- "0.7.4"
opaque <- list(mode = "opaque", length = "unknown", na = TRUE)
curated <- c(
  "data_frame", "obj_is_list", "vec_in", "vec_set_union", "vec_size",
  "vec_slice", "vec_c", "vec_size_common", "vec_recycle_common",
  "vec_cast_common", "vec_cast"
)
splice_fns <- c(
  "data_frame", "df_list", "list_of", "vec_c", "vec_cast_common",
  "vec_cbind", "vec_expand_grid", "vec_interleave", "vec_pall",
  "vec_pany", "vec_ptype_common", "vec_ptype_show", "vec_rbind",
  "vec_recycle_common", "vec_size_common", "vec_type_common"
)

if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}

doc <- jsonlite::read_json(file.path(root, "stubs", "vctrs", "vctrs.json"))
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
  if (!name %in% curated) {
    # Inventory entries stay inference-only: plain names, no arity claims.
    stopifnot(all(vapply(sig$params, is.character, logical(1))))
    stopifnot(identical(sig$return, opaque))
  }
}

# Dynamic-dots helpers accept `!!!` splice injection on `...`.
for (name in splice_fns) {
  stopifnot(identical(doc$functions[[name]]$injection, list(`...` = "splice")))
}
# Ordinary `...` functions must not claim splice injection.
stopifnot(is.null(doc$functions$new_rcrd$injection))
stopifnot(is.null(doc$functions$new_vctr$injection))

# Curated return contracts stay intact.
stopifnot(identical(
  doc$functions$obj_is_list$return,
  list(mode = "logical", length = "1", na = FALSE)
))
stopifnot(identical(
  doc$functions$vec_size$return,
  list(mode = "integer", length = "1", na = FALSE)
))
stopifnot(identical(
  doc$functions$vec_slice$return,
  list(mode = "arg0", length = "unknown", na = TRUE)
))

# Live-R witnesses for splice injection on representative newly added entries.
stopifnot(identical(vctrs::vec_rbind(!!!list(data.frame(a = 1L), data.frame(a = 2L)))$a, 1:2))
stopifnot(identical(vctrs::vec_interleave(!!!list(1:2, 3:4)), c(1L, 3L, 2L, 4L)))
stopifnot(identical(vctrs::vec_pany(!!!list(c(TRUE, FALSE), c(FALSE, FALSE))), c(TRUE, FALSE)))

# #181: vctrs assertion provenance pilot.
for (fn in c("vec_assert", "vec_check_size")) {
  a <- doc$functions[[fn]]$assertion
  stopifnot(
    !is.null(a),
    identical(a$subject_param, "x"),
    identical(a$length_param, "size"),
    identical(a$provenance$kind, "vctrs_assert"),
    identical(unlist(a$provenance$fingerprint_params), c("arg", "call"))
  )
}
stopifnot(identical(doc$functions$vec_assert$assertion$ptype_param, "ptype"))

cat("vctrs 0.7.4 exports, formals, curated contracts, assertion pilots, and dynamic-dots splices verified.\n")
