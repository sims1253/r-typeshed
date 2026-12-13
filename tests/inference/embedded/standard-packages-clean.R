# #183: standard_packages ownership rejects bogus cross-package qualified lookups
# (stats::toupper, base::rnorm, utils::sqrt) instead of resolving them as typed
# base functions, while valid exports/lazydata (datasets::mtcars) stay clean.
x <- stats::toupper("abc") + 1L
y <- base::rnorm(1)$z
z <- utils::sqrt(1)$z
d <- datasets::mtcars
