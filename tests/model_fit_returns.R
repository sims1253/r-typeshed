#!/usr/bin/env Rscript
# Pin stats::lm, stats::aov, and stats::glm return contracts (#147).
# Each can vary both its S3 class vector and its list length depending on
# arguments, so the stub keeps mode = "list" and na = FALSE without claiming
# an exact closed class vector or fixed list length.
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[[1]])
root <- dirname(dirname(normalizePath(script)))
base <- jsonlite::read_json(file.path(root, "stubs/base/base.json"))$functions

expected <- list(mode = "list", length = "unknown", na = FALSE)
for (fn in c("lm", "aov", "glm")) {
  stopifnot(identical(base[[fn]]$return, expected))
}

# Live-R witnesses for varying classes and lengths.
lm_single <- lm(mpg ~ wt, data = mtcars)
lm_multi <- lm(cbind(mpg, disp) ~ wt, data = mtcars)
lm_x <- lm(mpg ~ wt, data = mtcars, x = TRUE)
lm_mf <- lm(mpg ~ wt, data = mtcars, method = "model.frame")
stopifnot(identical(typeof(lm_single), "list"), identical(class(lm_single), "lm"))
stopifnot(identical(typeof(lm_multi), "list"), identical(class(lm_multi), c("mlm", "lm")))
stopifnot(length(lm_x) != length(lm_single))
stopifnot(identical(typeof(lm_mf), "list"), identical(class(lm_mf), "data.frame"))

aov_single <- aov(mpg ~ wt, data = mtcars)
aov_multi <- aov(cbind(mpg, disp) ~ wt, data = mtcars)
aov_err <- aov(mpg ~ wt + Error(cyl), data = mtcars)
stopifnot(identical(typeof(aov_single), "list"), identical(class(aov_single), c("aov", "lm")))
stopifnot(identical(typeof(aov_multi), "list"), identical(class(aov_multi), c("maov", "aov", "mlm", "lm")))
stopifnot(identical(typeof(aov_err), "list"), identical(class(aov_err), c("aovlist", "listof")))
stopifnot(length(aov_err) != length(aov_single))

glm_single <- glm(am ~ wt, data = mtcars, family = binomial())
glm_x <- glm(am ~ wt, data = mtcars, family = binomial(), x = TRUE)
glm_mf <- glm(am ~ wt, data = mtcars, family = binomial(), method = "model.frame")
stopifnot(identical(typeof(glm_single), "list"), identical(class(glm_single), c("glm", "lm")))
stopifnot(length(glm_x) != length(glm_single))
stopifnot(identical(typeof(glm_mf), "list"), identical(class(glm_mf), "data.frame"))

cat("model fit return contracts verified.\n")
