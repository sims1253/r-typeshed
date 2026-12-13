# #181: checkmate::assert_string() and vctrs::vec_assert() narrow x after return.
f <- function(x) {
  checkmate::assert_string(x)
  x + 1L
}
g <- function(x) {
  vctrs::vec_assert(x, ptype = character(), size = 1L)
  x + 1L
}
