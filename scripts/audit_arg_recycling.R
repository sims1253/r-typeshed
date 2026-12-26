#!/usr/bin/env Rscript
# Mechanical audit for `length: "argN"` return contracts.
#
# Iterates over every stub function declaring `return.length` of the form
# `argN` (0-based), constructs a scalar baseline call with `length(argN) == 1`,
# and probes each non-`argN` formal (including `...` when present) with
# length-2/3 vectors in live R. Any function whose output length grows beyond
# `length(argN)` violates `argN` length semantics (the class of bug seen in
# round/signif/log/startsWith/endsWith, substring, file.exists, and
# purrr::list_modify) and fails the audit.
#
# Usage (from the repository root):
#   Rscript --vanilla scripts/audit_arg_recycling.R [--stubs-dir <path>]

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("audit_arg_recycling.R requires jsonlite", call. = FALSE)
}

source(local({
  sourced <- NULL
  for (i in rev(seq_len(sys.nframe()))) {
    fn <- sys.function(i)
    if (identical(fn, base::source)) {
      sourced <- sys.frame(i)$ofile
      if (!is.null(sourced)) break
    }
    if (identical(fn, base::sys.source)) {
      sourced <- sys.frame(i)$file
      if (!is.null(sourced)) break
    }
  }
  if (is.null(sourced)) {
    file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
    if (length(file_arg)) sourced <- sub("^--file=", "", file_arg[[1L]])
  }
  if (!is.null(sourced) && nzchar(sourced) && file.exists(sourced)) {
    file.path(dirname(normalizePath(sourced, mustWork = TRUE)), "common.R")
  } else if (file.exists("common.R")) {
    normalizePath("common.R", mustWork = TRUE)
  } else {
    file.path(normalizePath(".", mustWork = TRUE), "scripts", "common.R")
  }
}), local = TRUE)

find_base_function <- function(name) {
  for (pkg in BASE_SEARCH_PACKAGES) {
    ns <- asNamespace(pkg)
    if (exists(name, envir = ns, inherits = FALSE)) {
      value <- get(name, envir = ns, inherits = FALSE)
      if (is.function(value)) return(value)
    }
  }
  NULL
}

resolve_stub_function <- function(pkg, name) {
  if (identical(pkg, "base")) {
    return(find_base_function(name))
  }
  tryCatch({
    value <- getExportedValue(pkg, name)
    if (is.function(value)) value else NULL
  }, error = function(e) NULL)
}

safe_call <- function(fn, args_list) {
  res <- NULL
  err <- NULL
  capture.output({
    res <- tryCatch(
      suppressMessages(suppressWarnings(do.call(fn, args_list))),
      error = function(e) {
        err <<- e
        NULL
      }
    )
  })
  if (!is.null(err)) {
    return(structure(list(error = err), class = "recycling_probe_error"))
  }
  res
}

is_probe_error <- function(x) inherits(x, "recycling_probe_error")

BASE_ARG_POOL <- list(
  1.5,
  "abcdef",
  1L,
  list(a = 1L),
  matrix(1, nrow = 1L, ncol = 1L),
  TRUE
)

REQUIRED_ARG_POOL <- list(
  "a",
  1L,
  0.5,
  identity,
  function(x) TRUE,
  function(x) 1L,
  function(x) "a",
  function(x, y) x,
  list(1L)
)

PROBE_VECTORS <- list(
  list(name = "integer", value = 1:3),
  list(name = "double", value = c(0.2, 0.5, 0.8)),
  list(name = "character", value = c("a", "b", "c")),
  list(name = "logical", value = c(TRUE, FALSE, TRUE)),
  list(name = "integer", value = 1:2),
  list(name = "character", value = c("a", "b")),
  list(name = "logical", value = c(TRUE, FALSE))
)

DOTS_PROBES <- list(
  list(name = "unnamed integer", args = list(1:3), unnamed = TRUE),
  list(name = "unnamed character", args = list(c("a", "b", "c")), unnamed = TRUE),
  list(name = "named integer", args = list(.__probe__ = 1:3), unnamed = FALSE)
)

build_dots_baseline <- function(fm, baseline) {
  fnames <- names(fm)
  dots_pos <- match("...", fnames)
  if (is.na(dots_pos) || dots_pos <= 1L) return(baseline)
  before_dots <- fnames[seq_len(dots_pos - 1L)]
  missing_before <- setdiff(before_dots, names(baseline))
  if (!length(missing_before)) return(baseline)
  # Fill omitted positional slots before `...` with missing-argument tokens so
  # unnamed probes reach `...` without overwriting NULL defaults or missing().
  c(baseline, rep(list(quote(expr = )), length(missing_before)))
}

find_baseline_call <- function(fn, target_formal, req_formals) {
  if (length(req_formals) > 3L) return(NULL)

  search_req <- function(current_args, remaining) {
    if (!length(remaining)) {
      res <- safe_call(fn, current_args)
      if (!is_probe_error(res) && length(res) == 1L) return(current_args)
      return(NULL)
    }
    formal <- remaining[[1L]]
    rest <- remaining[-1L]
    for (val in REQUIRED_ARG_POOL) {
      next_args <- current_args
      next_args[[formal]] <- val
      found <- search_req(next_args, rest)
      if (!is.null(found)) return(found)
    }
    NULL
  }

  for (tv in BASE_ARG_POOL) {
    found <- search_req(setNames(list(tv), target_formal), req_formals)
    if (!is.null(found)) return(found)
  }
  NULL
}

probe_function_recycling <- function(label, fn, len_spec, target_formal) {
  fm <- formals(args(fn))
  fnames <- names(fm)
  if (is.null(fnames) || !(target_formal %in% fnames)) {
    return(list(status = "unmapped", violations = character(),
                probed_formals = 0L, uncovered_formals = character()))
  }
  has_dots <- "..." %in% fnames
  other_formals <- setdiff(fnames, c(target_formal, "..."))
  if (!length(other_formals) && !has_dots) {
    return(list(status = "unary", violations = character(),
                probed_formals = 0L, uncovered_formals = character()))
  }

  req_formals <- other_formals[vapply(
    other_formals,
    function(nm) identical(fm[[nm]], quote(expr = )),
    logical(1)
  )]

  baseline <- find_baseline_call(fn, target_formal, req_formals)
  if (is.null(baseline)) {
    all_other <- c(other_formals, if (has_dots) "...")
    return(list(status = "no_baseline", violations = character(),
                probed_formals = 0L,
                uncovered_formals = paste0(label, "::", all_other)))
  }

  violations <- character()
  probed_formals <- 0L
  uncovered_formals <- character()

  for (param in other_formals) {
    succeeded <- FALSE
    for (probe in PROBE_VECTORS) {
      call_args <- baseline
      call_args[[param]] <- probe$value
      res <- safe_call(fn, call_args)
      if (!is_probe_error(res)) {
        succeeded <- TRUE
        if (length(res) > 1L) {
          violations <- c(violations, sprintf(
            "%s declares length: %s (%s), but probing %s with length-%d %s returned length %d",
            label, len_spec, target_formal, param,
            length(probe$value), probe$name, length(res)
          ))
          break
        }
      }
    }
    if (succeeded) {
      probed_formals <- probed_formals + 1L
    } else {
      uncovered_formals <- c(uncovered_formals, paste0(label, "::", param))
    }
  }

  if (has_dots) {
    dots_ok <- FALSE
    unnamed_baseline <- build_dots_baseline(fm, baseline)
    for (probe in DOTS_PROBES) {
      if (isTRUE(probe$unnamed)) {
        call_args <- c(unnamed_baseline, probe$args)
      } else {
        if (".__probe__" %in% fnames) next
        call_args <- c(baseline, probe$args)
      }
      res <- safe_call(fn, call_args)
      if (!is_probe_error(res)) {
        dots_ok <- TRUE
        if (length(res) > 1L) {
          violations <- c(violations, sprintf(
            "%s declares length: %s (%s), but probing ... with %s returned length %d",
            label, len_spec, target_formal, probe$name, length(res)
          ))
          break
        }
      }
    }
    if (dots_ok) {
      probed_formals <- probed_formals + 1L
    } else {
      uncovered_formals <- c(uncovered_formals, paste0(label, "::..."))
    }
  }

  status <- if (length(violations)) {
    "violation"
  } else if (probed_formals > 0L) {
    "probed"
  } else {
    "uncovered"
  }
  list(
    status = status,
    violations = violations,
    probed_formals = probed_formals,
    uncovered_formals = uncovered_formals
  )
}

audit_stubs_dir <- function(stubs_dir) {
  files <- sort(list.files(stubs_dir, pattern = "[.]json$", recursive = TRUE, full.names = TRUE))
  violations <- character()
  skipped_pkgs <- character()
  probed <- 0L
  probed_formals <- 0L
  unary <- 0L
  unprobed <- character()
  uncovered_formals <- character()

  for (path in files) {
    doc <- jsonlite::read_json(path)
    pkg <- doc$package
    if (!is.character(pkg) || length(pkg) != 1L || !nzchar(pkg)) next
    if (!identical(pkg, "base") && !requireNamespace(pkg, quietly = TRUE)) {
      skipped_pkgs <- c(skipped_pkgs, pkg)
      next
    }
    fns <- doc$functions
    if (!length(fns)) next
    for (fn_name in names(fns)) {
      sig <- fns[[fn_name]]
      len <- if (is.list(sig$return)) sig$return$length else NULL
      if (!is.character(len) || length(len) != 1L || !grepl("^arg[0-9]+$", len)) next

      fn <- resolve_stub_function(pkg, fn_name)
      if (is.null(fn)) next

      arg_idx <- as.integer(sub("^arg", "", len)) + 1L
      pnames <- vapply(sig$params, function(p) if (is.character(p)) p else p$name, character(1))
      fnames <- names(formals(args(fn)))
      target_formal <- if (arg_idx <= length(pnames) && pnames[[arg_idx]] %in% fnames) {
        pnames[[arg_idx]]
      } else if (arg_idx <= length(fnames)) {
        fnames[[arg_idx]]
      } else {
        violations <- c(violations, sprintf(
          "%s::%s declares length: %s, which is out of bounds for its %d live formals",
          pkg, fn_name, len, length(fnames)
        ))
        next
      }

      label <- paste0(pkg, "::", fn_name)
      result <- probe_function_recycling(label, fn, len, target_formal)
      probed_formals <- probed_formals + result$probed_formals
      uncovered_formals <- c(uncovered_formals, result$uncovered_formals)

      if (identical(result$status, "unary")) {
        unary <- unary + 1L
      } else if (identical(result$status, "probed")) {
        probed <- probed + 1L
      } else if (identical(result$status, "violation")) {
        probed <- probed + 1L
        violations <- c(violations, result$violations)
      } else {
        unprobed <- c(unprobed, sprintf("%s (%s)", label, result$status))
      }
    }
  }

  list(
    probed = probed,
    probed_formals = probed_formals,
    unary = unary,
    unprobed = unprobed,
    uncovered_formals = uncovered_formals,
    skipped_pkgs = unique(skipped_pkgs),
    violations = violations
  )
}

parse_audit_args <- function(args, root = find_repo_root()) {
  stubs_dir <- file.path(root, "stubs")
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (identical(arg, "--stubs-dir")) {
      if (i == length(args)) stop("--stubs-dir requires a path", call. = FALSE)
      stubs_dir <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--stubs-dir=")) {
      stubs_dir <- sub("^--stubs-dir=", "", arg)
      i <- i + 1L
    } else if (arg %in% c("-h", "--help")) {
      cat("Usage: Rscript --vanilla scripts/audit_arg_recycling.R [--stubs-dir <path>]\n")
      quit(save = "no", status = 0L)
    } else {
      stop(sprintf("Unknown argument: %s", arg), call. = FALSE)
    }
  }
  normalizePath(stubs_dir, mustWork = TRUE)
}

if (sys.nframe() == 0L) {
  stubs_dir <- parse_audit_args(commandArgs(trailingOnly = TRUE))
  report <- audit_stubs_dir(stubs_dir)
  for (pkg in report$skipped_pkgs) {
    cat(sprintf("SKIP: package %s is not installed\n", pkg))
  }
  if (length(report$unprobed)) {
    cat(sprintf("NOTE: %d entries had no successful vector probe: %s\n",
                length(report$unprobed), paste(report$unprobed, collapse = ", ")))
  }
  if (length(report$uncovered_formals)) {
    cat(sprintf("NOTE: %d formals had no successful vector probe\n",
                length(report$uncovered_formals)))
  }
  if (length(report$violations)) {
    cat("Argument-recycling violations detected:\n")
    cat(paste0("  - ", report$violations), sep = "\n")
    quit(save = "no", status = 1L)
  }
  cat(sprintf(
    "Verified %d length: argN entries (%d multi-formal across %d probed formals, %d unary) with 0 recycling violations.\n",
    report$probed + report$unary, report$probed, report$probed_formals, report$unary
  ))
}
