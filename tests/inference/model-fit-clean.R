# #147: Multi-response lm() returns c("mlm", "lm") and aov() returns
# c("maov", "aov", "mlm", "lm") or c("aovlist", "listof"), so neither
# claims an exact closed class vector that triggers RY050.
r2x <- function(model, ...) UseMethod("r2x")
r2x.mlm <- function(model, ...) 1
r2x.aovlist <- function(model, ...) 2

f <- function() {
  m <- lm(cbind(qsec, drat) ~ wt + mpg, data = mtcars)
  a <- aov(mpg ~ wt + Error(cyl), data = mtcars)
  c(r2x(m), r2x(a))
}
