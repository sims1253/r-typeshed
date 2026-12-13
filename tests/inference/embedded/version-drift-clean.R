# #184: candidate-stub version-drift coverage (R.Version, match.arg, generics, dplyr/tidyr lazydata).
v <- R.Version()$major
m <- match.arg(c("a", "b"), c("a", "b", "c"), several.ok = TRUE)
g <- generics::intersect(1:3, 2:4, extra = TRUE)
d <- dplyr::starwars
t <- tidyr::billboard
