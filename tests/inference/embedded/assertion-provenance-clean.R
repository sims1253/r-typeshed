# #184: rlang::check_bool() narrows x to scalar logical via standalone_types_check provenance.
f <- function(x) {
  rlang::check_bool(x)
  if (x) 1L else 2L
}
