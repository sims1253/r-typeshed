#!/usr/bin/env Rscript
# Compare the bundled inventory with the installed CRAN namespace.
args <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- dirname(dirname(normalizePath(sub("^--file=", "", args[[1]]))))
pkg <- "RColorBrewer"
version <- "1.1.3"
source(file.path(root, "tests", "helpers", "inventory.R"))
verify_package_inventory(root, pkg, version)

# Palette extraction returns fixed-length hex color vectors and the
# catalog data frame covers the three palette families.
blues <- RColorBrewer::brewer.pal(4, "Blues")
stopifnot(is.character(blues), length(blues) == 4L,
          all(grepl("^#[0-9A-F]{6}$", blues)))
info <- RColorBrewer::brewer.pal.info
stopifnot(is.data.frame(info),
          all(c("Blues", "BrBG", "Set1", "Spectral", "YlOrRd") %in% rownames(info)),
          setequal(unique(info$category), c("div", "qual", "seq")))
stopifnot(identical(RColorBrewer::brewer.pal(9, "Blues")[9L], "#08306B"))

cat("RColorBrewer exports, formals, and palette behavior verified.\n")
