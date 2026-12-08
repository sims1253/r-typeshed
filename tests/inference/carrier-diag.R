library(carrier)
# crate() returns a function, so arithmetic on it is RY040; .fn is required.
fn <- crate(function(x) x + 1)
y <- fn + 1
z <- crate()
