# #180: complete export/lazydata inventories for dplyr, purrr, tidyr, recipes,
# and generics, including set-op re-exports with `...` and lazydata datasets.
x1 <- dplyr::intersect(1:3, 2:4, extra = TRUE)
x2 <- dplyr::union(1:3, 2:4, extra = TRUE)
x3 <- dplyr::setdiff(1:3, 2:4, extra = TRUE)
x4 <- dplyr::setequal(1:3, 2:4, extra = TRUE)
x5 <- dplyr::symdiff(1:3, 2:4, extra = TRUE)
x6 <- dplyr::if_else(c(TRUE, FALSE), 1L, 2L, ptype = integer())
x7 <- generics::intersect(1:3, 2:4, extra = TRUE)
x8 <- generics::union(1:3, 2:4, extra = TRUE)
x9 <- dplyr::starwars
x10 <- tidyr::billboard
