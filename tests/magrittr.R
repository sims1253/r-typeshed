#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "magrittr"
version <- "2.0.5"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# The pipe forwards calls, the dot placeholder, and the tee branch.
stopifnot(identical(magrittr::`%>%`(1:2, sum), 3L))
library(magrittr)
stopifnot(identical(eval(quote(c(a = 1) %>% { . * 2 })), c(a = 2)))
stopifnot(identical(magrittr::`%T>%`(1:2, sum), 1:2))

cat("magrittr exports, formals, and pipe behavior verified.\n")
