#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "knitr"
version <- "1.52"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version, include_lazydata = TRUE)

# The mixed API is the reason these exports are values, not functions:
# ten `new_defaults` objects -- the five opts_* option stores plus
# cache_engines, knit_code, knit_engines, knit_hooks, and knit_patterns
# -- are plain lists of get/set/delete/append/merge/restore/lock
# closures, closed over their store. knit_theme keeps the older
# two-member set/get shape, all_patterns is a plain pattern list, and
# rand_seed is the quoted seed expression itself. Recorded as opaque
# dataset values like the set6/scales R6 generators, they verify here
# as the live objects rather than callables.
defaults <- c("cache_engines", "knit_code", "knit_engines", "knit_hooks",
              "knit_patterns", "opts_chunk", "opts_current", "opts_hooks",
              "opts_knit", "opts_template")
members <- c("get", "set", "delete", "append", "merge", "restore", "lock")
for (name in defaults) {
  store <- getExportedValue(pkg, name)
  stopifnot(is.list(store), identical(names(store), members),
            all(vapply(store, is.function, logical(1))))
}
stopifnot(is.list(knitr::knit_theme),
          identical(names(knitr::knit_theme), c("set", "get")),
          is.function(knitr::knit_theme$set), is.function(knitr::knit_theme$get))
stopifnot(identical(names(knitr::all_patterns),
                    c("rnw", "brew", "tex", "html", "md", "rst",
                      "asciidoc", "textile", "typst")))
stopifnot(is.call(knitr::rand_seed))

# all_labels() captures its filters with match.call() and evaluates them
# against each chunk's options, so a bare option name such as `engine` or
# `echo` needs no binding in the caller; all_rcpp_labels() forwards its
# `...` to it. Inside a knit, `!echo` selects only the echo = FALSE chunk.
stopifnot(!exists("engine"), !exists("echo"))
labels_doc <- c("```{r first}", "1", "```",
                "```{r second, echo=FALSE}", "2", "```",
                "```{r probe}",
                "cat('labels:', knitr::all_labels(!echo), knitr::all_rcpp_labels(echo), '\\n')",
                "```")
labelled <- knitr::knit(text = labels_doc, quiet = TRUE)
stopifnot(grepl("## labels: second\n", labelled, fixed = TRUE))

cat("knitr exports, formals, opts/hooks objects, and knitting verified.\n")
