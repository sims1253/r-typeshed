#!/usr/bin/env Rscript
# Compare the bundled inventory and attach list with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "tidyverse"
version <- "2.0.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
doc <- verify_package_inventory(root, pkg, version)

# `library(tidyverse)` attaches exactly the core packages, in this order.
stopifnot(identical(unlist(doc$attaches), getFromNamespace("core", pkg)))

cat("tidyverse exports, formals, and attached core packages verified.\n")
