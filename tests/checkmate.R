#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "checkmate"
version <- "2.3.4"
source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(root, pkg, version)

# The check_* family is non-signaling: TRUE on success, a mismatch
# message (character) on failure.
stopifnot(identical(checkmate::check_int(1L), TRUE))
stopifnot(is.character(checkmate::check_int("a")))
stopifnot(is.character(checkmate::check_numeric(iris, "x")))

# #181: checkmate assertion provenance pilot.
pilot_asserts <- c(
  "assert_string", "assert_flag", "assert_int", "assert_count", "assert_number",
  "assert_character", "assert_logical", "assert_numeric", "assert_integer",
  "assert_double", "assert_list", "assert_data_frame", "assert_function",
  "assert_choice"
)
for (fn in pilot_asserts) {
  a <- doc$functions[[fn]]$assertion
  stopifnot(
    !is.null(a),
    identical(a$subject_param, "x"),
    identical(a$collect_param, "add"),
    identical(a$provenance$kind, "checkmate_assert"),
    identical(unlist(a$provenance$fingerprint_params), "add")
  )
}

cat("checkmate exports, formals, assertion pilots, and check_* behavior verified.\n")
