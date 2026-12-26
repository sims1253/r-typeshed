#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "readr"
version <- "2.2.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# R6 generators are exported objects; their $new members construct instances.
stopifnot(is.environment(readr::ChunkCallback), is.function(readr::ChunkCallback$new))
callback <- readr::SideEffectChunkCallback$new(function(x, pos) NULL)
stopifnot(inherits(callback, "SideEffectChunkCallback"), inherits(callback, "ChunkCallback"))

# Scalar and in-memory parsers return the expected typed values.
stopifnot(identical(readr::parse_number("$1,234.5"), 1234.5))
stopifnot(identical(readr::parse_logical("TRUE"), TRUE))
stopifnot(identical(readr::parse_datetime("2020-01-02"), as.POSIXct("2020-01-02", tz = "UTC")))
frame <- readr::read_csv(I("a,b\n1,2\n3,4"), col_types = "ii", lazy = FALSE)
stopifnot(identical(names(frame), c("a", "b")))
stopifnot(identical(frame$a, c(1L, 3L)), identical(frame$b, c(2L, 4L)))

cat("readr exports, formals, and parser behavior verified.\n")
