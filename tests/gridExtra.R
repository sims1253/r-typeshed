#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "gridExtra"
version <- "2.3.1"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# Every export is a function in 2.3.1; the layout helpers return gtables
# and the grob constructors return grobs, all offline (nothing is drawn).
g <- gridExtra::tableGrob(data.frame(a = 1:2))
stopifnot(inherits(g, "gtable"), inherits(g, "grob"))
stopifnot(identical(dim(g), c(3L, 2L)))  # header + 2 rows, rowhead + 1 col
a <- gridExtra::arrangeGrob(grid::rectGrob())
stopifnot(inherits(a, "gtable"), identical(dim(a), c(1L, 1L)))
stopifnot(inherits(gridExtra::ngonGrob(0.5, 0.5, 5L), "grob"))
# polygon_regular closes the polygon: the first vertex repeats as the last
# row, so an n-gon has n + 1 vertices on the unit circle.
p <- gridExtra::polygon_regular(5L)
stopifnot(identical(dim(p), c(6L, 2L)), all(abs(p) <= 1))

cat("gridExtra exports, formals, and gtable/grob behavior verified.\n")
