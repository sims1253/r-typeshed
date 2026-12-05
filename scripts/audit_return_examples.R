#!/usr/bin/env Rscript
# Mechanical audit for pinned, R-executed return examples (examples/<pkg>.json).
#
# For each package file in examples/:
# 1. Validates the sidecar example schema (schema/examples.schema.json).
# 2. Evaluates each pinned example call in a fresh, isolated `Rscript --vanilla`
#    subprocess against the installed package version.
# 3. Checks BOTH:
#    - That the live R result matches the example's `expect`
#      (`typeof`, `class`, `length`, `anyNA`, `is_null`).
#    - That the stub's declared `return` (`mode`, `class`, `length` including
#      `scalar`/`argN`, `return_length`, `return_mode`, and `na`) is consistent
#      with the live R result for that call.
#
# Usage (from the repository root):
#   Rscript --vanilla scripts/audit_return_examples.R
#     [--stubs-dir <path>] [--examples-dir <path>]

if (!requireNamespace("jsonlite", quietly = TRUE)) {
  stop("audit_return_examples.R requires jsonlite", call. = FALSE)
}

ALLOWED_TOP_FIELDS <- c("schema_version", "package", "functions")
ALLOWED_EXAMPLE_FIELDS <- c("call", "expect", "note")
ALLOWED_EXPECT_FIELDS <- c("typeof", "class", "length", "anyNA", "is_null")
COERCION_LADDER <- c("logical", "integer", "double", "complex", "character")
BASE_SEARCH_PACKAGES <- c("base", "stats", "utils", "graphics", "grDevices", "methods")

find_repo_root <- function() {
  file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(file_arg)) {
    script <- normalizePath(sub("^--file=", "", file_arg[[1L]]), mustWork = TRUE)
    return(dirname(dirname(script)))
  }
  normalizePath(".", mustWork = TRUE)
}

typeof_to_stub_mode <- function(tp) {
  if (is.null(tp) || !is.character(tp) || length(tp) != 1L) return("opaque")
  switch(
    tp,
    "logical" = "logical",
    "integer" = "integer",
    "double" = "double",
    "complex" = "complex",
    "character" = "character",
    "raw" = "raw",
    "list" = "list",
    "NULL" = "null",
    "closure" = "function",
    "builtin" = "function",
    "special" = "function",
    "opaque"
  )
}

join_coercion_modes <- function(modes) {
  if (!length(modes)) return(NULL)
  ranks <- match(modes, COERCION_LADDER)
  if (any(is.na(ranks))) return(NULL)
  COERCION_LADDER[[max(ranks)]]
}

extract_param_names <- function(params) {
  if (!length(params)) return(character())
  vapply(params, function(p) {
    if (is.character(p) && length(p) == 1L) p else as.character(p$name)[[1L]]
  }, character(1))
}

callee_matches <- function(expr, pkg, fn_name) {
  if (!is.call(expr)) return(FALSE)
  head <- expr[[1L]]
  if (is.symbol(head)) {
    return(identical(as.character(head), fn_name))
  }
  if (is.call(head) && length(head) == 3L) {
    op <- as.character(head[[1L]])
    if (op %in% c("::", ":::")) {
      callee_pkg <- as.character(head[[2L]])
      callee_fn <- as.character(head[[3L]])
      if (identical(callee_fn, fn_name)) {
        if (identical(pkg, "base")) {
          if (!(callee_pkg %in% BASE_SEARCH_PACKAGES)) return(FALSE)
          ns <- asNamespace(callee_pkg)
          return(exists(callee_fn, envir = ns, inherits = FALSE) &&
                 is.function(get(callee_fn, envir = ns, inherits = FALSE)))
        }
        return(identical(callee_pkg, pkg))
      }
    }
  }
  FALSE
}

validate_example_doc <- function(doc, path) {
  errs <- character()
  if (!is.list(doc) || is.null(names(doc))) {
    return(sprintf("%s: top-level JSON must be an object", path))
  }
  unknown_top <- setdiff(names(doc), ALLOWED_TOP_FIELDS)
  if (length(unknown_top)) {
    errs <- c(errs, sprintf("%s: unknown top-level field(s): %s",
                            path, paste(unknown_top, collapse = ", ")))
  }
  if (!identical(doc$schema_version, "1")) {
    errs <- c(errs, sprintf("%s: schema_version must be \"1\"", path))
  }
  if (!is.character(doc$package) || length(doc$package) != 1L || !nzchar(doc$package)) {
    errs <- c(errs, sprintf("%s: package must be a non-empty string", path))
  }
  if (!is.list(doc$functions) || is.null(names(doc$functions))) {
    errs <- c(errs, sprintf("%s: functions must be an object", path))
    return(errs)
  }
  for (fn_name in names(doc$functions)) {
    entries <- doc$functions[[fn_name]]
    if (!is.list(entries) || !is.null(names(entries)) || !length(entries)) {
      errs <- c(errs, sprintf("%s (%s): function entry must be a non-empty array", path, fn_name))
      next
    }
    for (i in seq_along(entries)) {
      ex <- entries[[i]]
      loc <- sprintf("%s (%s[%d])", path, fn_name, i)
      if (!is.list(ex) || is.null(names(ex))) {
        errs <- c(errs, sprintf("%s: example must be an object", loc))
        next
      }
      ex_names <- names(ex)
      unknown_ex <- setdiff(ex_names, ALLOWED_EXAMPLE_FIELDS)
      if (length(unknown_ex)) {
        errs <- c(errs, sprintf("%s: unknown field(s): %s",
                                loc, paste(unknown_ex, collapse = ", ")))
      }
      if (!("call" %in% ex_names) || !is.character(ex$call) || length(ex$call) != 1L || !nzchar(ex$call)) {
        errs <- c(errs, sprintf("%s: call must be a non-empty string", loc))
      }
      if (("note" %in% ex_names) && (!is.character(ex$note) || length(ex$note) != 1L)) {
        errs <- c(errs, sprintf("%s: note must be a string", loc))
      }
      exp <- ex$expect
      if (!("expect" %in% ex_names) || !is.list(exp) || !length(exp) || is.null(names(exp))) {
        errs <- c(errs, sprintf("%s: expect must be a non-empty object", loc))
        next
      }
      exp_names <- names(exp)
      unknown_exp <- setdiff(exp_names, ALLOWED_EXPECT_FIELDS)
      if (length(unknown_exp)) {
        errs <- c(errs, sprintf("%s: unknown expect field(s): %s",
                                loc, paste(unknown_exp, collapse = ", ")))
      }
      if (("typeof" %in% exp_names) &&
          (!is.character(exp$typeof) || length(exp$typeof) != 1L || !nzchar(exp$typeof))) {
        errs <- c(errs, sprintf("%s: expect.typeof must be a non-empty string", loc))
      }
      if ("class" %in% exp_names) {
        valid_cls <- is.list(exp$class) && is.null(names(exp$class)) && length(exp$class) > 0L &&
          all(vapply(exp$class, function(el) {
            is.character(el) && length(el) == 1L && !is.na(el) && nzchar(el)
          }, logical(1)))
        if (!valid_cls) {
          errs <- c(errs, sprintf("%s: expect.class must be a non-empty array of strings", loc))
        }
      }
      if ("length" %in% exp_names) {
        if (!is.numeric(exp$length) || length(exp$length) != 1L || is.na(exp$length) ||
            exp$length < 0 || exp$length != floor(exp$length)) {
          errs <- c(errs, sprintf("%s: expect.length must be a non-negative integer", loc))
        }
      }
      if (("anyNA" %in% exp_names) &&
          (!is.logical(exp$anyNA) || length(exp$anyNA) != 1L || is.na(exp$anyNA))) {
        errs <- c(errs, sprintf("%s: expect.anyNA must be a boolean", loc))
      }
      if (("is_null" %in% exp_names) &&
          (!is.logical(exp$is_null) || length(exp$is_null) != 1L || is.na(exp$is_null))) {
        errs <- c(errs, sprintf("%s: expect.is_null must be a boolean", loc))
      }
    }
  }
  errs
}

find_stub_entry <- function(stubs_dir, pkg) {
  direct <- file.path(stubs_dir, pkg, paste0(pkg, ".json"))
  if (file.exists(direct)) {
    doc <- jsonlite::read_json(direct)
    if (identical(doc$package, pkg)) {
      return(list(path = direct, doc = doc))
    }
  }
  dirs <- list.dirs(stubs_dir, full.names = TRUE, recursive = FALSE)
  matched_dirs <- dirs[tolower(basename(dirs)) == tolower(pkg)]
  for (d in matched_dirs) {
    jsons <- sort(list.files(d, pattern = "[.]json$", full.names = TRUE))
    for (p in jsons) {
      doc <- jsonlite::read_json(p)
      if (identical(doc$package, pkg)) {
        return(list(path = p, doc = doc))
      }
    }
  }
  files <- sort(list.files(stubs_dir, pattern = "[.]json$", recursive = TRUE, full.names = TRUE))
  for (p in files) {
    doc <- jsonlite::read_json(p)
    if (identical(doc$package, pkg)) {
      return(list(path = p, doc = doc))
    }
  }
  NULL
}

worker_script_source <- function() {
  paste(c(
    'args <- commandArgs(trailingOnly = TRUE)',
    'spec_path <- args[[1L]]',
    'out_path <- args[[2L]]',
    'spec <- jsonlite::read_json(spec_path, simplifyVector = FALSE)',
    'pkg <- spec$package',
    'if (!identical(pkg, "base")) {',
    '  suppressPackageStartupMessages(library(pkg, character.only = TRUE))',
    '}',
    'BASE_SEARCH_PACKAGES <- c("base", "stats", "utils", "graphics", "grDevices", "methods")',
    'resolve_fn <- function(pkg, name) {',
    '  if (identical(pkg, "base")) {',
    '    for (p in BASE_SEARCH_PACKAGES) {',
    '      ns <- asNamespace(p)',
    '      if (exists(name, envir = ns, inherits = FALSE)) {',
    '        v <- get(name, envir = ns, inherits = FALSE)',
    '        if (is.function(v)) return(v)',
    '      }',
    '    }',
    '    return(NULL)',
    '  }',
    '  tryCatch({',
    '    v <- getExportedValue(pkg, name)',
    '    if (is.function(v)) v else NULL',
    '  }, error = function(e) NULL)',
    '}',
    'safe_any_na <- function(x) {',
    '  if (is.null(x)) return(FALSE)',
    '  tryCatch(isTRUE(anyNA(x)), warning = function(w) NA, error = function(e) NA)',
    '}',
    'summarize_val <- function(v) {',
    '  tp <- typeof(v)',
    '  len <- as.numeric(length(v))',
    '  all_na <- if (is.atomic(v) && length(v) > 0L) {',
    '    tryCatch(all(is.na(v)), warning = function(w) FALSE, error = function(e) FALSE)',
    '  } else {',
    '    FALSE',
    '  }',
    '  scalar_num <- if (is.numeric(v) && length(v) == 1L && !is.na(v) && is.finite(v)) as.numeric(v) else NULL',
    '  list(',
    '    typeof = tp,',
    '    length = len,',
    '    is_null = is.null(v),',
    '    is_true = isTRUE(v),',
    '    all_na = all_na,',
    '    scalar_num = scalar_num',
    '  )',
    '}',
    'extract_args <- function(expr, fn, param_names) {',
    '  raw_args <- as.list(expr)[-1L]',
    '  if (!length(raw_args)) return(list(positional = list(), named = list(), dots = list()))',
    '  matched <- NULL',
    '  if (!is.null(fn)) {',
    '    def <- args(fn)',
    '    if (!is.null(def)) {',
    '      matched <- tryCatch(match.call(definition = def, call = expr, expand.dots = FALSE), error = function(e) NULL)',
    '    }',
    '  }',
    '  arg_env <- new.env(parent = globalenv())',
    '  eval_arg <- function(a) {',
    '    if (missing(a) || identical(a, quote(expr = ))) return(NULL)',
    '    err <- NULL',
    '    val <- NULL',
    '    capture.output({',
    '      val <- tryCatch(suppressMessages(suppressWarnings(eval(a, envir = arg_env))),',
    '                      error = function(e) { err <<- e; NULL })',
    '    })',
    '    if (!is.null(err)) return(NULL)',
    '    summarize_val(val)',
    '  }',
    '  positional <- lapply(raw_args, eval_arg)',
    '  named <- list()',
    '  dots <- list()',
    '  if (!is.null(matched)) {',
    '    m_list <- as.list(matched)[-1L]',
    '    m_names <- names(m_list)',
    '    for (i in seq_along(m_list)) {',
    '      nm <- if (!is.null(m_names)) m_names[[i]] else ""',
    '      if (identical(nm, "...")) {',
    '        d_exprs <- as.list(m_list[[i]])',
    '        dots <- lapply(d_exprs, eval_arg)',
    '      } else if (nzchar(nm)) {',
    '        named[[nm]] <- eval_arg(m_list[[i]])',
    '      }',
    '    }',
    '  } else if (length(param_names)) {',
    '    r_names <- names(raw_args)',
    '    pos_idx <- 1L',
    '    non_dots <- param_names[param_names != "..."]',
    '    for (i in seq_along(raw_args)) {',
    '      nm <- if (!is.null(r_names)) r_names[[i]] else ""',
    '      s <- positional[[i]]',
    '      if (nzchar(nm) && nm %in% non_dots) {',
    '        named[[nm]] <- s',
    '      } else if (pos_idx <= length(non_dots)) {',
    '        while (pos_idx <= length(non_dots) && (non_dots[[pos_idx]] %in% names(named))) {',
    '          pos_idx <- pos_idx + 1L',
    '        }',
    '        if (pos_idx <= length(non_dots)) {',
    '          named[[non_dots[[pos_idx]]]] <- s',
    '          pos_idx <- pos_idx + 1L',
    '        } else {',
    '          dots <- c(dots, list(s))',
    '        }',
    '      } else {',
    '        dots <- c(dots, list(s))',
    '      }',
    '    }',
    '  }',
    '  list(positional = positional, named = named, dots = dots)',
    '}',
    'results <- vector("list", length(spec$examples))',
    'for (i in seq_along(spec$examples)) {',
    '  item <- spec$examples[[i]]',
    '  expr <- parse(text = item$call)[[1L]]',
    '  eval_env <- new.env(parent = globalenv())',
    '  err <- NULL',
    '  res <- NULL',
    '  capture.output({',
    '    res <- tryCatch(suppressMessages(suppressWarnings(eval(expr, envir = eval_env))),',
    '                    error = function(e) { err <<- e; NULL })',
    '  })',
    '  if (!is.null(err)) {',
    '    results[[i]] <- list(id = item$id, ok = FALSE, error = conditionMessage(err))',
    '    next',
    '  }',
    '  arg_info <- NULL',
    '  if (isTRUE(item$need_args)) {',
    '    fn <- resolve_fn(pkg, item$fn_name)',
    '    pnames <- unlist(item$param_names, use.names = FALSE)',
    '    if (is.null(pnames)) pnames <- character()',
    '    arg_info <- extract_args(expr, fn, pnames)',
    '  }',
    '  results[[i]] <- list(',
    '    id = item$id,',
    '    ok = TRUE,',
    '    typeof = typeof(res),',
    '    class = as.list(as.character(class(res))),',
    '    length = as.numeric(length(res)),',
    '    anyNA = safe_any_na(res),',
    '    is_null = is.null(res),',
    '    args = arg_info',
    '  )',
    '}',
    'jsonlite::write_json(results, out_path, auto_unbox = TRUE, null = "null")'
  ), collapse = "\n")
}

needs_arg_inspection <- function(sig) {
  if (!is.null(sig$return_length) || !is.null(sig$return_mode)) return(TRUE)
  ret <- sig$return
  if (is.character(ret)) return(TRUE)
  if (!is.list(ret)) return(FALSE)
  mode <- ret$mode
  len <- ret$length
  if (is.character(mode) && mode %in% c("arg0", "arg2", "yes_or_no")) return(TRUE)
  if (is.character(len) && (grepl("^arg[0-9]+$", len) ||
      len %in% c("longest_arg", "longest_arg_or_zero", "n_args", "test"))) {
    return(TRUE)
  }
  FALSE
}

run_package_worker <- function(pkg, examples_spec) {
  rscript <- file.path(R.home("bin"), "Rscript")
  tmp_dir <- tempfile("return-examples-worker-")
  on.exit(unlink(tmp_dir, recursive = TRUE), add = TRUE)
  dir.create(tmp_dir, recursive = TRUE)
  worker_file <- file.path(tmp_dir, "worker.R")
  spec_file <- file.path(tmp_dir, "spec.json")
  out_file <- file.path(tmp_dir, "out.json")
  writeLines(worker_script_source(), worker_file)
  jsonlite::write_json(
    list(package = pkg, examples = examples_spec),
    spec_file,
    auto_unbox = TRUE,
    null = "null"
  )
  output <- suppressWarnings(system2(
    rscript,
    c("--vanilla", shQuote(worker_file), shQuote(spec_file), shQuote(out_file)),
    stdout = TRUE,
    stderr = TRUE
  ))
  status <- attr(output, "status")
  if (!is.null(status) && !identical(as.integer(status), 0L)) {
    return(list(
      ok = FALSE,
      error = sprintf("isolated Rscript worker failed for %s (exit %d): %s",
                      pkg, as.integer(status), paste(output, collapse = " | "))
    ))
  }
  if (!file.exists(out_file)) {
    return(list(ok = FALSE, error = sprintf("isolated Rscript worker produced no output for %s", pkg)))
  }
  list(ok = TRUE, results = jsonlite::read_json(out_file, simplifyVector = FALSE))
}

lookup_arg_by_index <- function(args_info, param_names, idx_zero) {
  if (is.null(args_info)) return(NULL)
  idx <- idx_zero + 1L
  if (idx <= length(param_names)) {
    nm <- param_names[[idx]]
    if (!identical(nm, "...") && !is.null(args_info$named[[nm]])) {
      return(args_info$named[[nm]])
    }
  }
  if (idx <= length(args_info$positional)) {
    return(args_info$positional[[idx]])
  }
  NULL
}

collect_param_args <- function(args_info, param_list) {
  out <- list()
  if (is.null(args_info)) return(out)
  for (p in param_list) {
    if (identical(p, "...")) {
      if (length(args_info$dots)) {
        out <- c(out, args_info$dots)
      }
    } else if (!is.null(args_info$named[[p]])) {
      out <- c(out, list(args_info$named[[p]]))
    }
  }
  Filter(Negate(is.null), out)
}

check_expect <- function(label, call_str, exp, obs) {
  errs <- character()
  if (!is.null(exp$typeof) && !identical(obs$typeof, exp$typeof)) {
    errs <- c(errs, sprintf(
      "%s example `%s`: expected typeof '%s', got '%s'",
      label, call_str, exp$typeof, obs$typeof
    ))
  }
  if (!is.null(exp$class)) {
    exp_cls <- as.character(unlist(exp$class, use.names = FALSE))
    obs_cls <- as.character(unlist(obs$class, use.names = FALSE))
    if (!identical(obs_cls, exp_cls)) {
      errs <- c(errs, sprintf(
        "%s example `%s`: expected class [%s], got [%s]",
        label, call_str, paste(exp_cls, collapse = ", "), paste(obs_cls, collapse = ", ")
      ))
    }
  }
  if (!is.null(exp$length)) {
    if (!identical(as.numeric(obs$length), as.numeric(exp$length))) {
      errs <- c(errs, sprintf(
        "%s example `%s`: expected length %g, got %g",
        label, call_str, as.numeric(exp$length), as.numeric(obs$length)
      ))
    }
  }
  if (!is.null(exp$anyNA)) {
    if (!identical(obs$anyNA, exp$anyNA)) {
      errs <- c(errs, sprintf(
        "%s example `%s`: expected anyNA %s, got %s",
        label, call_str, tolower(as.character(exp$anyNA)), tolower(as.character(obs$anyNA))
      ))
    }
  }
  if (!is.null(exp$is_null)) {
    if (!identical(obs$is_null, exp$is_null)) {
      errs <- c(errs, sprintf(
        "%s example `%s`: expected is_null %s, got %s",
        label, call_str, tolower(as.character(exp$is_null)), tolower(as.character(obs$is_null))
      ))
    }
  }
  errs
}

check_return_mode_rule <- function(label, call_str, rule, obs_mode, args_info) {
  if (is.null(rule) || is.null(args_info)) return(character())
  kind <- rule$kind
  if (identical(kind, "input_mode")) {
    params <- as.character(unlist(rule$params, use.names = FALSE))
    data_args <- collect_param_args(args_info, params)
    if (!length(data_args)) return(character())
    data_modes <- vapply(data_args, function(a) typeof_to_stub_mode(a$typeof), character(1))
    joined <- join_coercion_modes(data_modes)
    if (is.null(joined) || is.null(rule$modes[[joined]])) return(character())
    allowed <- as.character(unlist(rule$modes[[joined]], use.names = FALSE))
    total_len <- sum(vapply(data_args, function(a) as.numeric(a$length), numeric(1)))
    drop_controls <- if (!is.null(rule$drop_controls)) {
      as.character(unlist(rule$drop_controls, use.names = FALSE))
    } else {
      "na.rm"
    }
    drop_active <- any(vapply(drop_controls, function(ctrl) {
      a <- args_info$named[[ctrl]]
      !is.null(a) && isTRUE(a$is_true)
    }, logical(1)))
    if (!is.null(rule$empty) && (total_len == 0 || drop_active)) {
      allowed <- unique(c(allowed, as.character(rule$empty)))
    }
    if (!(obs_mode %in% allowed)) {
      return(sprintf(
        "%s return_mode (input_mode) expects [%s] for `%s`, but R returned '%s'",
        label, paste(allowed, collapse = " | "), call_str, obs_mode
      ))
    }
    return(character())
  }
  if (identical(kind, "test_template")) {
    test_arg <- args_info$named[[rule$test]]
    val_args <- collect_param_args(args_info, as.character(unlist(rule$values, use.names = FALSE)))
    if (is.null(test_arg)) return(character())
    if (as.numeric(test_arg$length) == 0 || isTRUE(test_arg$all_na)) {
      if (!identical(obs_mode, "logical")) {
        return(sprintf(
          "%s return_mode (test_template) expects 'logical' for empty/all-NA test in `%s`, but R returned '%s'",
          label, call_str, obs_mode
        ))
      }
      return(character())
    }
    if (length(val_args)) {
      val_modes <- vapply(val_args, function(a) typeof_to_stub_mode(a$typeof), character(1))
      expected <- join_coercion_modes(val_modes)
      if (!is.null(expected) && !identical(obs_mode, expected)) {
        return(sprintf(
          "%s return_mode (test_template) expects '%s' for `%s`, but R returned '%s'",
          label, expected, call_str, obs_mode
        ))
      }
    }
  }
  character()
}

check_return_length_rule <- function(label, call_str, rule, obs_len, args_info) {
  if (is.null(rule) || is.null(args_info)) return(character())
  kind <- rule$kind
  if (identical(kind, "zero_if_any_param_zero")) {
    params <- as.character(unlist(rule$params, use.names = FALSE))
    vals <- collect_param_args(args_info, params)
    if (length(vals) && any(vapply(vals, function(a) as.numeric(a$length) == 0, logical(1)))) {
      if (obs_len != 0) {
        return(sprintf(
          "%s return_length (zero_if_any_param_zero) expects 0 for `%s`, but R returned length %g",
          label, call_str, obs_len
        ))
      }
    }
    return(character())
  }
  if (identical(kind, "zero_if_all_params_zero")) {
    params <- as.character(unlist(rule$params, use.names = FALSE))
    vals <- collect_param_args(args_info, params)
    if (length(vals) == length(params) &&
        all(vapply(vals, function(a) as.numeric(a$length) == 0, logical(1)))) {
      if (obs_len != 0) {
        return(sprintf(
          "%s return_length (zero_if_all_params_zero) expects 0 for `%s`, but R returned length %g",
          label, call_str, obs_len
        ))
      }
    }
    return(character())
  }
  if (identical(kind, "same_emptiness")) {
    arg <- args_info$named[[rule$param]]
    if (!is.null(arg)) {
      arg_empty <- as.numeric(arg$length) == 0
      res_empty <- obs_len == 0
      if (!identical(arg_empty, res_empty)) {
        return(sprintf(
          "%s return_length (same_emptiness on '%s') violated by `%s` (arg length %g, result length %g)",
          label, rule$param, call_str, as.numeric(arg$length), obs_len
        ))
      }
    }
    return(character())
  }
  if (identical(kind, "param_value")) {
    arg <- args_info$named[[rule$param]]
    expected_len <- if (!is.null(arg) && !is.null(arg$scalar_num) && arg$scalar_num >= 0) {
      trunc(arg$scalar_num)
    } else if (is.null(arg) && !is.null(rule$default_length)) {
      as.numeric(rule$default_length)
    } else {
      NULL
    }
    if (!is.null(expected_len) && obs_len != expected_len) {
      return(sprintf(
        "%s return_length (param_value on '%s') expects %g for `%s`, but R returned length %g",
        label, rule$param, expected_len, call_str, obs_len
      ))
    }
    return(character())
  }
  if (identical(kind, "recycled_values")) {
    if (!is.null(rule$collapse)) {
      c_arg <- args_info$named[[rule$collapse$param]]
      if (!is.null(c_arg) && !isTRUE(c_arg$is_null)) {
        expected_len <- as.numeric(rule$collapse$length)
        if (!is.na(expected_len) && obs_len != expected_len) {
          return(sprintf(
            "%s return_length (recycled_values collapse) expects %g for `%s`, but R returned length %g",
            label, expected_len, call_str, obs_len
          ))
        }
        return(character())
      }
    }
    val_params <- as.character(unlist(rule$value_params, use.names = FALSE))
    vals <- collect_param_args(args_info, val_params)
    if (!length(vals)) return(character())
    lens <- vapply(vals, function(a) as.numeric(a$length), numeric(1))
    recycle0_active <- FALSE
    if (!is.null(rule$recycle0)) {
      r_arg <- args_info$named[[rule$recycle0$param]]
      if (!is.null(r_arg) && isTRUE(r_arg$is_true)) {
        recycle0_active <- TRUE
      }
    }
    expected_len <- if ((identical(rule$any_value_zero, "zero") || recycle0_active) && any(lens == 0)) {
      0
    } else if (identical(rule$all_values_zero, "zero") && all(lens == 0)) {
      0
    } else {
      max(lens)
    }
    if (obs_len != expected_len) {
      return(sprintf(
        "%s return_length (recycled_values) expects %g for `%s`, but R returned length %g",
        label, expected_len, call_str, obs_len
      ))
    }
  }
  character()
}

check_stub_return <- function(label, call_str, sig, obs) {
  errs <- character()
  ret <- sig$return
  obs_mode <- typeof_to_stub_mode(obs$typeof)
  obs_len <- as.numeric(obs$length)
  obs_cls <- as.character(unlist(obs$class, use.names = FALSE))
  pnames <- extract_param_names(sig$params)
  args_info <- obs$args

  # 1. Bare string return: "arg0" or "concat_of_args"
  if (is.character(ret) && length(ret) == 1L) {
    if (identical(ret, "arg0")) {
      arg0 <- lookup_arg_by_index(args_info, pnames, 0L)
      if (!is.null(arg0) && is.null(sig$return_mode)) {
        exp_mode <- typeof_to_stub_mode(arg0$typeof)
        if (!identical(obs_mode, exp_mode)) {
          errs <- c(errs, sprintf(
            "%s declares return 'arg0' (mode '%s'), but `%s` returned '%s'",
            label, exp_mode, call_str, obs_mode
          ))
        }
      }
      if (!is.null(sig$return_length)) {
        errs <- c(errs, check_return_length_rule(label, call_str, sig$return_length, obs_len, args_info))
      } else if (!is.null(arg0) && obs_len != as.numeric(arg0$length)) {
        errs <- c(errs, sprintf(
          "%s declares return 'arg0' (length %g), but `%s` returned length %g",
          label, as.numeric(arg0$length), call_str, obs_len
        ))
      }
    } else if (identical(ret, "concat_of_args")) {
      valid_args <- if (!is.null(args_info) && length(args_info$positional)) {
        Filter(Negate(is.null), args_info$positional)
      } else {
        list()
      }
      all_pos_valid <- !is.null(args_info) && length(args_info$positional) > 0L &&
        length(valid_args) == length(args_info$positional)
      if (all_pos_valid && is.null(sig$return_mode)) {
        arg_modes <- vapply(valid_args, function(a) typeof_to_stub_mode(a$typeof), character(1))
        non_null_modes <- arg_modes[arg_modes != "null"]
        exp_mode <- if (!length(non_null_modes)) {
          "null"
        } else if ("list" %in% non_null_modes) {
          "list"
        } else if (all(non_null_modes == "raw")) {
          "raw"
        } else {
          join_coercion_modes(non_null_modes)
        }
        if (!is.null(exp_mode) && !identical(obs_mode, exp_mode)) {
          errs <- c(errs, sprintf(
            "%s declares return 'concat_of_args' (mode '%s'), but `%s` returned '%s'",
            label, exp_mode, call_str, obs_mode
          ))
        }
      }
      if (!is.null(sig$return_length)) {
        errs <- c(errs, check_return_length_rule(label, call_str, sig$return_length, obs_len, args_info))
      } else if (all_pos_valid) {
        expected_len <- sum(vapply(valid_args, function(a) as.numeric(a$length), numeric(1)))
        if (obs_len != expected_len) {
          errs <- c(errs, sprintf(
            "%s declares return 'concat_of_args' (length %g), but `%s` returned length %g",
            label, expected_len, call_str, obs_len
          ))
        }
      }
    }
    if (!is.null(sig$return_mode)) {
      errs <- c(errs, check_return_mode_rule(label, call_str, sig$return_mode, obs_mode, args_info))
    }
    return(errs)
  }

  if (!is.list(ret)) return(errs)

  # 2. Mode check
  decl_mode <- ret$mode
  if (is.character(decl_mode) && length(decl_mode) == 1L) {
    if (identical(decl_mode, "opaque")) {
      # Checked by return_mode below if present.
    } else if (identical(decl_mode, "union")) {
      members <- as.character(unlist(ret$members, use.names = FALSE))
      if (length(members) && !(obs_mode %in% members)) {
        errs <- c(errs, sprintf(
          "%s declares return mode union [%s], but `%s` returned '%s'",
          label, paste(members, collapse = " | "), call_str, obs_mode
        ))
      }
    } else if (grepl("^arg[0-9]+$", decl_mode)) {
      idx <- as.integer(sub("^arg", "", decl_mode))
      arg_i <- lookup_arg_by_index(args_info, pnames, idx)
      if (!is.null(arg_i)) {
        exp_mode <- typeof_to_stub_mode(arg_i$typeof)
        if (!identical(obs_mode, exp_mode)) {
          errs <- c(errs, sprintf(
            "%s declares return mode '%s' ('%s'), but `%s` returned '%s'",
            label, decl_mode, exp_mode, call_str, obs_mode
          ))
        }
      }
    } else if (identical(decl_mode, "yes_or_no")) {
      # Checked by return_mode (test_template) when present.
    } else {
      if (!identical(obs_mode, decl_mode)) {
        errs <- c(errs, sprintf(
          "%s declares return mode '%s', but `%s` returned '%s'",
          label, decl_mode, call_str, obs_mode
        ))
      }
    }
  }
  if (!is.null(sig$return_mode)) {
    errs <- c(errs, check_return_mode_rule(label, call_str, sig$return_mode, obs_mode, args_info))
  }

  # 3. Class check (exact S3 class vector when declared on stub return)
  if (!is.null(ret$class)) {
    decl_cls <- as.character(unlist(ret$class, use.names = FALSE))
    if (length(decl_cls) && !identical(obs_cls, decl_cls)) {
      errs <- c(errs, sprintf(
        "%s declares return class [%s], but `%s` returned class [%s]",
        label, paste(decl_cls, collapse = ", "), call_str, paste(obs_cls, collapse = ", ")
      ))
    }
  }

  # 4. Length check (return_length rule supersedes return$length when present)
  if (!is.null(sig$return_length)) {
    errs <- c(errs, check_return_length_rule(label, call_str, sig$return_length, obs_len, args_info))
  } else if (is.character(ret$length) && length(ret$length) == 1L) {
    decl_len <- ret$length
    if (identical(decl_len, "unknown")) {
      # Always consistent.
    } else if (identical(decl_len, "scalar")) {
      if (obs_len != 1) {
        errs <- c(errs, sprintf(
          "%s declares return length 'scalar' (1), but `%s` returned length %g",
          label, call_str, obs_len
        ))
      }
    } else if (grepl("^[0-9]+$", decl_len)) {
      expected_len <- as.numeric(decl_len)
      if (obs_len != expected_len) {
        errs <- c(errs, sprintf(
          "%s declares return length '%s', but `%s` returned length %g",
          label, decl_len, call_str, obs_len
        ))
      }
    } else if (grepl("^arg[0-9]+$", decl_len)) {
      idx <- as.integer(sub("^arg", "", decl_len))
      arg_i <- lookup_arg_by_index(args_info, pnames, idx)
      if (!is.null(arg_i)) {
        expected_len <- as.numeric(arg_i$length)
        if (obs_len != expected_len) {
          errs <- c(errs, sprintf(
            "%s declares return length '%s' (%g), but `%s` returned length %g",
            label, decl_len, expected_len, call_str, obs_len
          ))
        }
      }
    } else if (decl_len %in% c("longest_arg", "longest_arg_or_zero")) {
      if (!is.null(args_info) && length(args_info$positional)) {
        valid_args <- Filter(Negate(is.null), args_info$positional)
        if (length(valid_args) == length(args_info$positional)) {
          lens <- vapply(valid_args, function(a) as.numeric(a$length), numeric(1))
          expected_len <- if (identical(decl_len, "longest_arg_or_zero") && any(lens == 0)) {
            0
          } else if (length(lens)) {
            max(lens)
          } else {
            0
          }
          if (obs_len != expected_len) {
            errs <- c(errs, sprintf(
              "%s declares return length '%s' (%g), but `%s` returned length %g",
              label, decl_len, expected_len, call_str, obs_len
            ))
          }
        }
      }
    } else if (identical(decl_len, "n_args")) {
      if (!is.null(args_info)) {
        expected_len <- as.numeric(length(args_info$positional))
        if (obs_len != expected_len) {
          errs <- c(errs, sprintf(
            "%s declares return length 'n_args' (%g), but `%s` returned length %g",
            label, expected_len, call_str, obs_len
          ))
        }
      }
    } else if (identical(decl_len, "test")) {
      test_arg <- if (!is.null(args_info$named$test)) args_info$named$test else lookup_arg_by_index(args_info, pnames, 0L)
      if (!is.null(test_arg) && obs_len != as.numeric(test_arg$length)) {
        errs <- c(errs, sprintf(
          "%s declares return length 'test' (%g), but `%s` returned length %g",
          label, as.numeric(test_arg$length), call_str, obs_len
        ))
      }
    }
  }

  # 5. NA check: na: false is a strict non-NA guarantee.
  if (identical(ret$na, FALSE) && isTRUE(obs$anyNA)) {
    errs <- c(errs, sprintf(
      "%s declares return na: false, but `%s` returned NA",
      label, call_str
    ))
  }

  errs
}

audit_return_examples <- function(stubs_dir, examples_dir) {
  if (!dir.exists(examples_dir)) {
    return(list(
      packages = 0L,
      functions = 0L,
      examples = 0L,
      skipped_pkgs = character(),
      violations = sprintf("Examples directory does not exist: %s", examples_dir)
    ))
  }
  example_files <- sort(list.files(examples_dir, pattern = "[.]json$", full.names = TRUE))

  violations <- character()
  skipped_pkgs <- character()
  verified_pkgs <- 0L
  verified_fns <- 0L
  verified_examples <- 0L

  for (ex_path in example_files) {
    ex_doc <- tryCatch(
      jsonlite::read_json(ex_path, simplifyVector = FALSE),
      error = function(e) {
        violations <<- c(violations, sprintf("%s: failed to parse JSON: %s", ex_path, conditionMessage(e)))
        NULL
      }
    )
    if (is.null(ex_doc)) next

    schema_errs <- validate_example_doc(ex_doc, ex_path)
    if (length(schema_errs)) {
      violations <- c(violations, schema_errs)
      next
    }

    pkg <- ex_doc$package
    stub_entry <- find_stub_entry(stubs_dir, pkg)
    if (is.null(stub_entry)) {
      violations <- c(violations, sprintf("%s: no matching stub file found for package '%s'", ex_path, pkg))
      next
    }
    if (!identical(pkg, "base") && !requireNamespace(pkg, quietly = TRUE)) {
      skipped_pkgs <- c(skipped_pkgs, pkg)
      next
    }

    stub_fns <- stub_entry$doc$functions
    worker_items <- list()
    meta_items <- list()
    fn_set <- character()

    for (fn_name in names(ex_doc$functions)) {
      sig <- stub_fns[[fn_name]]
      if (is.null(sig)) {
        violations <- c(violations, sprintf(
          "%s: function %s::%s is not declared in %s",
          ex_path, pkg, fn_name, stub_entry$path
        ))
        next
      }
      entries <- ex_doc$functions[[fn_name]]
      pnames <- extract_param_names(sig$params)
      need_args <- needs_arg_inspection(sig)
      fn_set <- c(fn_set, fn_name)

      for (i in seq_along(entries)) {
        ex <- entries[[i]]
        parsed <- tryCatch(parse(text = ex$call), error = function(e) e)
        if (inherits(parsed, "error") || length(parsed) != 1L) {
          violations <- c(violations, sprintf(
            "%s::%s[%d]: invalid call expression `%s`",
            pkg, fn_name, i, ex$call
          ))
          next
        }
        if (!callee_matches(parsed[[1L]], pkg, fn_name)) {
          violations <- c(violations, sprintf(
            "%s::%s[%d]: call `%s` does not invoke %s",
            pkg, fn_name, i, ex$call, fn_name
          ))
          next
        }
        id <- sprintf("%s::%s[%d]", pkg, fn_name, i)
        worker_items <- c(worker_items, list(list(
          id = id,
          fn_name = fn_name,
          call = ex$call,
          need_args = need_args,
          param_names = as.list(pnames)
        )))
        meta_items[[id]] <- list(
          label = paste0(pkg, "::", fn_name),
          call = ex$call,
          expect = ex$expect,
          sig = sig
        )
      }
    }

    if (!length(worker_items)) next

    run_res <- run_package_worker(pkg, worker_items)
    if (!isTRUE(run_res$ok)) {
      violations <- c(violations, run_res$error)
      next
    }

    verified_pkgs <- verified_pkgs + 1L
    verified_fns <- verified_fns + length(unique(fn_set))

    for (obs in run_res$results) {
      meta <- meta_items[[obs$id]]
      if (!isTRUE(obs$ok)) {
        violations <- c(violations, sprintf(
          "%s example `%s` errored in R: %s",
          meta$label, meta$call, obs$error
        ))
        next
      }
      verified_examples <- verified_examples + 1L
      violations <- c(violations, check_expect(meta$label, meta$call, meta$expect, obs))
      violations <- c(violations, check_stub_return(meta$label, meta$call, meta$sig, obs))
    }
  }

  list(
    packages = verified_pkgs,
    functions = verified_fns,
    examples = verified_examples,
    skipped_pkgs = unique(skipped_pkgs),
    violations = violations
  )
}

parse_audit_args <- function(args, root = find_repo_root()) {
  opts <- list(
    stubs_dir = file.path(root, "stubs"),
    examples_dir = file.path(root, "examples")
  )
  i <- 1L
  while (i <= length(args)) {
    arg <- args[[i]]
    if (identical(arg, "--stubs-dir")) {
      if (i == length(args)) stop("--stubs-dir requires a path", call. = FALSE)
      opts$stubs_dir <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--stubs-dir=")) {
      opts$stubs_dir <- sub("^--stubs-dir=", "", arg)
      i <- i + 1L
    } else if (identical(arg, "--examples-dir")) {
      if (i == length(args)) stop("--examples-dir requires a path", call. = FALSE)
      opts$examples_dir <- args[[i + 1L]]
      i <- i + 2L
    } else if (startsWith(arg, "--examples-dir=")) {
      opts$examples_dir <- sub("^--examples-dir=", "", arg)
      i <- i + 1L
    } else if (arg %in% c("-h", "--help")) {
      cat("Usage: Rscript --vanilla scripts/audit_return_examples.R [--stubs-dir <path>] [--examples-dir <path>]\n")
      quit(save = "no", status = 0L)
    } else {
      stop(sprintf("Unknown argument: %s", arg), call. = FALSE)
    }
  }
  opts$stubs_dir <- normalizePath(opts$stubs_dir, mustWork = TRUE)
  opts$examples_dir <- normalizePath(opts$examples_dir, mustWork = FALSE)
  opts
}

if (sys.nframe() == 0L) {
  opts <- parse_audit_args(commandArgs(trailingOnly = TRUE))
  report <- audit_return_examples(opts$stubs_dir, opts$examples_dir)
  for (pkg in report$skipped_pkgs) {
    cat(sprintf("SKIP: package %s is not installed\n", pkg))
  }
  if (length(report$violations)) {
    cat("Pinned return-example violations detected:\n")
    cat(paste0("  - ", report$violations), sep = "\n")
    quit(save = "no", status = 1L)
  }
  cat(sprintf(
    "Verified %d pinned return examples across %d functions in %d package(s) with 0 violations.\n",
    report$examples, report$functions, report$packages
  ))
}
