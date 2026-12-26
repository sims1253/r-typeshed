#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "MASS"
version <- "7.3.66"
source(file.path(root, "tests", "helpers", "inventory.R"))
# MASS ships its datasets as lazy data (public through :: without appearing
# in getNamespaceExports) and is installed through the pinned CRAN path.
verify_package_inventory(root, pkg, version, include_lazydata = TRUE)

# The Moore-Penrose inverse of an identity matrix is itself; fractions keeps
# the numeric value while carrying the rational representation; the histogram
# helper stays an exported closure without drawing anything.
stopifnot(isTRUE(all.equal(MASS::ginv(diag(3)), diag(3))))
frac <- MASS::fractions(1/2)
stopifnot(identical(as.numeric(frac), 1/2),
          identical(attr(frac, "fracs"), "1/2"),
          identical(class(frac), c("fractions", "numeric")))
stopifnot(is.function(MASS::truehist))

cat("MASS exports, formals, lazy datasets, and numerics verified.\n")
