# carrier clean fixture: crate() returns a callable `crate` closure for
# function, formula, and named-function inputs, and is_crate() is a logical
# scalar usable in a condition.
library(carrier)
na_rm <- TRUE
fn <- crate(function(x) stats::var(x, na.rm = na_rm), na_rm = na_rm)
lambda <- crate(~ stats::var(.x))
wrapped <- crate(toupper)
v <- fn(1:10)
if (is_crate(fn) && !is_crate(toupper)) {
  lambda(c(1, 2, 3))
}
