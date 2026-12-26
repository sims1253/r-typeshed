#!/usr/bin/env Rscript
# Compare the bundled inventories with the archived CRAN namespaces.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
versions <- c(set6 = "0.2.4", dictionar6 = "0.1.3")
source(file.path(root, "tests", "helpers", "inventory.R"))
for (pkg in names(versions)) {
  verify_package_inventory(root, pkg, versions[[pkg]])
}

# R6 generators are exported objects; their $new members construct instances.
stopifnot(is.environment(set6::Set), is.function(set6::Set$new))
stopifnot(inherits(set6::Set$new(1L), "Set"))
stopifnot(is.environment(dictionar6::Dictionary), is.function(dictionar6::Dictionary$new))
stopifnot(inherits(dictionar6::dct(x = list(a = 1L)), "Dictionary"))
error <- tryCatch(getExportedValue("set6", "Reaals"), error = identity)
stopifnot(inherits(error, "error"))

cat("set6 and dictionar6 exports, formals, and R6 objects verified.\n")
