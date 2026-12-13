# #181: checkmate and vctrs assertion provenance pilots respect control guards.
f <- function(x, coll) {
  checkmate::assert_string(x, add = coll)
  x + 1L
}
g <- function(coll) {
  checkmate::assert_string(1L, add = coll)
}
h <- function() {
  checkmate::assert_string(NULL, null.ok = TRUE)
}
k <- function(x) {
  vctrs::vec_assert(x, ptype = integer(), size = 1L)
  x + 1L
}
