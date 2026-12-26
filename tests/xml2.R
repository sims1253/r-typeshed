#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "xml2"
version <- "1.6.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

stopifnot(is(xml2::`.__C__xml_document`, "classRepresentation"))

cat("xml2 exports, formals, and class representation verified.\n")
