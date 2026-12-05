# #148: Dropping "partial": true keeps RY010 active on unbound names
# when R6 is attached.
library(R6)
f <- function(x) {
  x + not_an_r6_export
}
