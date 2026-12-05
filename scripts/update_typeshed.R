#!/usr/bin/env Rscript

valid_package <- function(package) {
  length(package) == 1L && !is.na(package) && grepl("^[A-Za-z][A-Za-z0-9.]*$", package) && !endsWith(package, ".")
}

base_package_versions <- function() {
  installed <- installed.packages(lib.loc = .Library, fields = "Priority")
  bundled <- installed[!is.na(installed[, "Priority"]) & installed[, "Priority"] == "base", , drop = FALSE]
  as.list(setNames(bundled[, "Version"], bundled[, "Package"]))
}

upstream_versions <- function(packages) {
  index_for <- function(repository) tryCatch(
    available.packages(repos = repository, type = "source"),
    error = function(error) { warning(conditionMessage(error)); NULL }
  )
  cran <- index_for("https://cloud.r-project.org")
  stan <- if ("cmdstanr" %in% packages) index_for("https://stan-dev.r-universe.dev") else NULL
  bundled <- base_package_versions()
  versions <- lapply(packages, function(package) {
    if (package %in% names(bundled)) return(bundled[[package]])
    index <- if (package == "cmdstanr") stan else cran
    if (!(package %in% rownames(index))) {
      warning(sprintf("Skipping %s: unavailable in its upstream repository", package))
      return(NULL)
    }
    unname(index[package, "Version"])
  })
  setNames(versions, packages)[!vapply(versions, is.null, logical(1))]
}

# upstream-versions.json carries a mix of spellings: inventories record the
# dot-normalized as.character(packageVersion()) form at curation time
# (RColorBrewer 1.1.3), while the scheduled update step commits CRAN's
# canonical string from the plan matrix, which spells some versions with
# dashes (survival 3.8-11, zoo 1.9-0). Comparisons therefore go through
# package_version so a spelling difference never registers as a change;
# values that do not parse as versions fall back to exact string comparison,
# and NA or a missing side is never the same version.
same_version <- function(a, b) {
  if (length(a) != 1L || length(b) != 1L || is.na(a) || is.na(b)) return(FALSE)
  parsed <- tryCatch(list(package_version(a), package_version(b)), error = function(error) NULL)
  if (is.null(parsed)) return(identical(a, b))
  identical(parsed[[1]], parsed[[2]])
}

changed_packages <- function(previous, current) {
  names(current)[!vapply(names(current), function(package) same_version(previous[[package]], current[[package]]), logical(1))]
}

stub_last_updated <- function(package, root) {
  path <- stub_path(package, root)
  if (!file.exists(path)) return(0)
  rel <- substring(path, nchar(root) + 2L)
  out <- tryCatch(
    suppressWarnings(system2("git", c("-C", shQuote(root), "log", "-1", "--format=%ct", "--", shQuote(rel)), stdout = TRUE, stderr = FALSE)),
    error = function(error) character()
  )
  if (!length(out) || !is.null(attr(out, "status"))) return(0)
  ts <- suppressWarnings(as.numeric(trimws(out[[1]])))
  if (is.na(ts)) 0 else ts
}

open_draft_packages <- function(prs, packages) {
  heads <- vapply(prs, function(pr) if (is.character(pr$headRefName) && length(pr$headRefName) == 1L) pr$headRefName else "", character(1))
  if (!length(heads)) return(character())
  packages[vapply(packages, function(package) any(startsWith(heads, paste0("automation/typeshed-", package, "-"))), logical(1))]
}

select_plan_packages <- function(candidates, last_updated = NULL, exclude = character(), max_packages = NULL) {
  remaining <- setdiff(candidates, exclude)
  if (!length(remaining)) return(character())
  timestamps <- vapply(remaining, function(package) {
    ts <- if (!is.null(last_updated) && package %in% names(last_updated)) last_updated[[package]] else 0
    if (length(ts) != 1L || is.na(ts)) 0 else as.numeric(ts)
  }, numeric(1))
  ordered <- remaining[order(timestamps, remaining, method = "radix")]
  if (!is.null(max_packages)) {
    if (length(max_packages) != 1L || is.na(max_packages) || max_packages < 1L) stop("max-packages must be a positive integer")
    ordered <- head(ordered, as.integer(max_packages))
  }
  ordered
}

parse_plan_args <- function(args) {
  package <- ""
  open_prs <- NULL
  max_packages <- NULL
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (arg == "--open-prs") {
      if (i == length(args)) stop("--open-prs requires a file path")
      open_prs <- args[[i + 1L]]
      i <- i + 2L
    } else if (arg == "--max-packages") {
      if (i == length(args)) stop("--max-packages requires a positive integer")
      raw <- args[[i + 1L]]
      if (nzchar(raw)) {
        if (!grepl("^[1-9][0-9]*$", raw)) stop("max-packages must be a positive integer")
        max_packages <- as.integer(raw)
      }
      i <- i + 2L
    } else if (startsWith(arg, "--")) {
      stop(sprintf("Unknown option: %s", arg))
    } else if (!nzchar(package)) {
      package <- arg
      i <- i + 1L
    } else {
      stop(sprintf("Unexpected argument: %s", arg))
    }
  }
  list(package = package, open_prs = open_prs, max_packages = max_packages)
}

merge_draft <- function(curated, draft) {
  added <- setdiff(names(draft$functions), names(curated$functions))
  if (!length(added)) return(curated)
  curated$functions <- c(curated$functions, draft$functions[added])
  curated$functions <- curated$functions[sort(names(curated$functions), method = "radix")]
  curated
}

parameter_names <- function(signature) {
  vapply(signature$params, function(param) if (is.character(param)) param else param$name, character(1))
}

signature_changes <- function(curated, draft) {
  shared <- intersect(names(curated$functions), names(draft$functions))
  shared[!vapply(shared, function(name) {
    old <- curated$functions[[name]]
    new <- draft$functions[[name]]
    if (!identical(parameter_names(old), parameter_names(new))) return(FALSE)
    all(vapply(seq_along(old$params), function(i) {
      param <- old$params[[i]]
      if (is.character(param) || is.null(param$required)) return(TRUE)
      actual <- new$params[[i]]
      required <- is.list(actual) && isTRUE(actual$required)
      identical(param$required, required)
    }, logical(1)))
  }, logical(1))]
}

bump_version <- function(version) {
  if (!grepl("^[0-9]+[.][0-9]+[.][0-9]+$", version)) return(version)
  parts <- as.integer(strsplit(version, ".", fixed = TRUE)[[1]])
  parts[[3]] <- parts[[3]] + 1L
  paste(parts, collapse = ".")
}

write_json <- function(value, path) {
  writeLines(jsonlite::toJSON(value, pretty = TRUE, auto_unbox = TRUE, null = "null"), path, useBytes = TRUE)
}

stub_path <- function(package, root) {
  paths <- list.files(file.path(root, "stubs"), pattern = "[.]json$", recursive = TRUE, full.names = TRUE)
  matches <- paths[basename(paths) == paste0(package, ".json")]
  if (length(matches) > 1L) stop(sprintf("Multiple stubs for %s", package))
  if (length(matches)) matches[[1]] else file.path(root, "stubs", package, paste0(package, ".json"))
}

prepare_package <- function(package, root, report, expected_version = NULL) {
  if (!requireNamespace(package, quietly = TRUE)) stop(sprintf("%s is not installed", package))
  version <- as.character(packageVersion(package))
  if (!is.null(expected_version) && !same_version(version, expected_version)) stop(sprintf("Expected %s %s, installed %s", package, expected_version, version))
  stub_path <- stub_path(package, root)
  previous <- if (file.exists(stub_path)) jsonlite::read_json(stub_path) else NULL
  lines <- c(sprintf("Prepare typeshed for `%s` %s.", package, version), "", "This is a generated draft. Review return types, evaluation modes, and semantic metadata before merging.", "")
  run <- function(script, args = character(), output = "") {
    status <- system2(file.path(R.home("bin"), "Rscript"), c("--vanilla", shQuote(script), shQuote(args)), stdout = output)
    if (status != 0L) stop(sprintf("%s failed (%d)", basename(script), status))
  }
  if (package == "base") {
    original_text <- readLines(stub_path, warn = FALSE)
    run(file.path(root, "scripts", "gen_standard_globals.R"), stub_path)
    updated <- jsonlite::read_json(stub_path)
    if (identical(updated, previous)) {
      writeLines(original_text, stub_path, useBytes = TRUE)
    } else {
      updated$version <- bump_version(previous$version)
      write_json(updated, stub_path)
    }
    lines <- c(lines, "Refreshed the generated base inventory; existing types are preserved.")
  } else {
    # Generate in a disposable tree so NSE derivation cannot reorder curated
    # parameters or invalidate position-based semantic metadata.
    work <- tempfile("typeshed-draft-")
    on.exit(unlink(work, recursive = TRUE), add = TRUE)
    dir.create(file.path(work, "scripts"), recursive = TRUE)
    file.copy(list.files(file.path(root, "scripts"), full.names = TRUE), file.path(work, "scripts"))
    draft_path <- file.path(work, "stubs", package, paste0(package, ".json"))
    dir.create(dirname(draft_path), recursive = TRUE)
    run(file.path(work, "scripts", "gen_typeshed.R"), package, draft_path)
    run(file.path(work, "scripts", "gen_nse_metadata.R"), package)
    draft <- jsonlite::read_json(draft_path)
    if (!length(draft$functions)) stop("No exported functions found; value-only packages need manual curation")
    if (is.null(previous)) {
      draft$version <- "0.0.1"
      updated <- draft
      lines <- c(lines, sprintf("Added %d draft functions. Unknown returns are deliberately opaque and may contain NA.", length(draft$functions)))
    } else {
      added <- setdiff(names(draft$functions), names(previous$functions))
      changed <- signature_changes(previous, draft)
      removed <- setdiff(names(previous$functions), names(draft$functions))
      updated <- merge_draft(previous, draft)
      lines <- c(lines, sprintf("Added %d missing exported functions. Existing entries and metadata are preserved.", length(added)), "", "Signatures requiring review (not overwritten):")
      for (name in changed) lines <- c(lines, sprintf("- `%s`: (%s) → (%s); review required/default flags too", name, paste(parameter_names(previous$functions[[name]]), collapse = ", "), paste(parameter_names(draft$functions[[name]]), collapse = ", ")))
      if (!length(changed)) lines <- c(lines, "- No formal-name or declared-requiredness changes detected.")
      if (length(removed)) lines <- c(lines, "", "Curated entries absent from the exported-function inventory (retained):", paste0("- `", removed, "`"))
    }
    # A package release without a stub change should not reformat the file.
    if (is.null(previous) || !identical(updated$functions, previous$functions)) {
      if (!is.null(previous)) updated$version <- bump_version(previous$version)
      dir.create(dirname(stub_path), recursive = TRUE, showWarnings = FALSE)
      write_json(updated, stub_path)
    }
  }
  versions_path <- file.path(root, "upstream-versions.json")
  versions <- if (file.exists(versions_path)) jsonlite::read_json(versions_path) else list()
  versions[[package]] <- version
  write_json(versions[sort(names(versions), method = "radix")], versions_path)
  lines <- c(lines, "", "Before merging:", "- Review the signature changes above and curate new entries.", "- Review the schema validation and R audit results below.", "- Approve any waiting CI workflows on this draft PR, then mark it ready for review.")
  writeLines(lines, report, useBytes = TRUE)
}

main <- function(args) {
  if (!length(args) || !(args[[1]] %in% c("plan", "prepare"))) stop("Usage: update_typeshed.R plan [package] [--open-prs <file>] [--max-packages <n>] | prepare <package> <version> <report.md>")
  script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)[[1]])
  root <- dirname(dirname(normalizePath(script)))
  if (!requireNamespace("jsonlite", quietly = TRUE)) stop("jsonlite is required")
  if (args[[1]] == "prepare") {
    package <- if (length(args) >= 2L) args[[2]] else ""
    if (!nzchar(package) || length(args) != 4L) stop("prepare requires a package, version, and report path")
    if (!valid_package(package)) stop("Invalid R package name")
    prepare_package(package, root, args[[4]], args[[3]])
  } else {
    plan_args <- parse_plan_args(args[-1])
    package <- plan_args$package
    if (nzchar(package) && !valid_package(package)) stop("Invalid R package name")
    previous <- jsonlite::read_json(file.path(root, "upstream-versions.json"))
    packages <- if (nzchar(package)) package else names(previous)
    current <- upstream_versions(packages)
    if (nzchar(package) && is.null(current[[package]])) stop("Requested package is unavailable")
    candidates <- if (nzchar(package)) package else changed_packages(previous, current)
    exclude <- if (!is.null(plan_args$open_prs)) open_draft_packages(jsonlite::read_json(plan_args$open_prs), candidates) else character()
    last_updated <- setNames(vapply(candidates, stub_last_updated, numeric(1), root = root), candidates)
    selected <- select_plan_packages(candidates, last_updated = last_updated, exclude = exclude, max_packages = plan_args$max_packages)
    deferred <- length(setdiff(candidates, exclude)) - length(selected)
    if (length(exclude) || deferred > 0L) {
      message(sprintf("Plan summary: %d candidate(s), %d skipped (open draft PR), %d selected, %d deferred by batch cap.", length(candidates), length(exclude), length(selected), deferred))
    }
    bundled <- names(base_package_versions())
    matrix <- lapply(selected, function(package) list(package = package, version = current[[package]], bundled = package %in% bundled, stub = substring(stub_path(package, root), nchar(root) + 2L)))
    cat(jsonlite::toJSON(unname(matrix), auto_unbox = TRUE), "\n")
  }
}

if (sys.nframe() == 0L) main(commandArgs(trailingOnly = TRUE))
