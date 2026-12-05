# #147: Dropping exact class/length still preserves mode = "list" on lm(),
# so numeric arithmetic on a fitted model still reports RY040.
m <- lm(mpg ~ wt, data = mtcars)
m + 1L
