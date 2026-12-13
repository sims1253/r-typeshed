# #181: base::match.arg() accepts choices and several.ok and returns a
# character vector of unknown length (not unconditionally length 1).
a <- match.arg("a", c("a", "b"))
b <- match.arg(c("a", "b"), c("a", "b", "c"), several.ok = TRUE)
