#!/usr/bin/env Rscript
# Compare every callable export, including formals following ... .
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "shiny"
version <- "1.15.0"
if (Sys.getenv("RT_TYPESHED_DRIFT") == "") {
  stopifnot(identical(as.character(packageVersion(pkg)), version))
}
functions <- jsonlite::read_json(file.path(root, "stubs/shiny/shiny.json"))$functions
exports <- getNamespaceExports(pkg)
callable <- Filter(function(n) is.function(getExportedValue(pkg, n)), exports)
stopifnot(setequal(names(functions), callable))
for (n in callable) {
  params <- functions[[n]]$params
  actual <- lapply(params, function(p) if (is.list(p)) p$name else p)
  expected <- as.list(names(formals(getExportedValue(pkg, n))))
  if (!identical(actual, expected)) stop("Formal mismatch for shiny::", n)
}

# Capturing an expression still requires the caller to supply it.
quoted <- list(
  testServer = "expr", reactive = "x", observe = "x",
  observeEvent = c("eventExpr", "handlerExpr"),
  eventReactive = c("eventExpr", "valueExpr"),
  renderText = "expr", renderPrint = "expr", renderUI = "expr",
  renderPlot = "expr", renderTable = "expr", renderDataTable = "expr",
  renderImage = "expr", renderCachedPlot = c("expr", "cacheKeyExpr")
)
for (n in names(quoted)) {
  sig <- functions[[n]]
  required <- Filter(function(p) is.list(p) && isTRUE(p$required), sig$params)
  stopifnot(identical(vapply(required, function(p) p$name, ""), quoted[[n]]))
  for (p in quoted[[n]]) stopifnot(identical(sig$eval[[p]], "quoted_expression"))
}
stopifnot(
  identical(functions$renderImage$params[[4]],
            list(name = "deleteFile", required = FALSE, default = FALSE)),
  identical(functions$bindEvent$eval[["..."]], "quoted_expression"),
  identical(functions$bindCache$eval[["..."]], "quoted_expression"),
  identical(functions$reactiveValues$injection[["..."]], "splice"),
  is.function(shiny::renderImage(stop("forced image"))),
  is.function(shiny::renderCachedPlot(stop("forced plot"), stop("forced key"))),
  is.function(shiny::reactive(stop("forced reactive")))
)
values <- shiny::reactiveValues(!!!list(answer = 42L))
stopifnot(identical(shiny::isolate(values$answer), 42L))
cat("Shiny callable exports, formals, expression capture and splicing verified.\n")
