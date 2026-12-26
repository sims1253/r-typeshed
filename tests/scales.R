#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "scales"
version <- "1.4.0"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# R6 generators are exported objects; their $new members construct instances.
stopifnot(is.environment(scales::DiscreteRange), is.function(scales::DiscreteRange$new))
stopifnot(inherits(scales::Range$new(), "Range"))
stopifnot(inherits(scales::DiscreteRange$new(), c("DiscreteRange", "Range")))

cat("scales exports, formals, and R6 range generators verified.\n")
