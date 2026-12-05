# #148: R6 is a complete export inventory (not partial), so is.R6 and
# is.R6Class resolve as logical scalars when attached.
library(R6)
f <- function(x) {
  if (is.R6(x) || is.R6Class(x)) 1L else 0L
}
