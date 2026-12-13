# #184: valid expression inside local() stays clean under embedded semantics.
x <- local(1L) + 1L
