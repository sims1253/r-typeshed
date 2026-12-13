# #184: rlang::check_bool() narrows x to logical<len=1>, so x$a emits RY061.
f <- function(x) {
  rlang::check_bool(x)
  x$a
}
