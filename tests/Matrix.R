#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "Matrix"
version <- "1.7.8"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version, include_lazydata = TRUE)

# Matrix ships LazyData: no -- upstream's LazyDataNote: "not possible, since
# we use data/*.R and our S4 classes" -- so CAex/KNex/USCounties/wrld_1deg
# are data()-only and the lazydata fallback contributes nothing here. Pin the
# current behavior: the four load through data() as non-functions but error
# under getExportedValue.
lazydata <- ls(asNamespace(pkg)$.__NAMESPACE__.$lazydata, all.names = TRUE)
stopifnot(identical(lazydata, character()))
datasets <- c("CAex", "KNex", "USCounties", "wrld_1deg")
for (name in datasets) {
  error <- tryCatch(getExportedValue(pkg, name), error = identity)
  stopifnot(inherits(error, "error"))
}
env <- new.env(parent = globalenv())
data(list = datasets, package = pkg, envir = env)
for (name in datasets) {
  stopifnot(!is.function(get(name, envir = env)))
}

# Constructors pick the documented S4 classes and the exported generics
# dispatch on them: dense and sparse Matrix(), Diagonal() read back through
# the diag generic, crossprod() returning a symmetric matrix.
m <- Matrix::Matrix(1:4, nrow = 2)
stopifnot(identical(dim(m), c(2L, 2L)), inherits(m, "dgeMatrix"))
sm <- Matrix::Matrix(1:4, nrow = 2, sparse = TRUE)
stopifnot(inherits(sm, "dgCMatrix"), identical(Matrix::colSums(sm), c(3, 7)))
d <- Matrix::Diagonal(x = c(1, 2))
stopifnot(identical(dim(d), c(2L, 2L)), inherits(d, "ddiMatrix"),
          identical(Matrix::diag(d), c(1, 2)), identical(sum(Matrix::diag(d)), 3))
cp <- Matrix::crossprod(m)
stopifnot(identical(dim(cp), c(2L, 2L)), isTRUE(Matrix::isSymmetric(cp)),
          identical(as.matrix(cp), matrix(c(5, 11, 11, 25), nrow = 2)))

cat("Matrix exports, formals, and matrix construction verified.\n")
