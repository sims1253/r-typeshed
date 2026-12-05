#!/usr/bin/env Rscript

# Offline observed-type harness for stub review (sims1253/r-typeshed#115).
#
# Runs an installed package's examples (and optionally tests / custom R scripts)
# with lightweight tracing around exported functions, records observed return
# shapes (typeof, class, length, relative argN length, anyNA, is.null), and
# diffs them against the package's r-typeshed stub to emit structured JSON and
# human-readable review-candidate diffs.
#
# Tooling only: ry itself never runs R, and diffs are never auto-applied.
# Sourceable as a module via sys.source() / source() for tests and downstream
# consumers, or runnable directly as a CLI via Rscript --vanilla.

.trace_script_dir <- local({
  script_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(script_arg)) {
    dirname(normalizePath(sub("^--file=", "", script_arg[[1L]]), mustWork = FALSE))
  } else {
    "."
  }
})

.default_stub_root <- function() {
  candidate <- file.path(.trace_script_dir, "..", "stubs")
  if (dir.exists(candidate)) {
    return(normalizePath(candidate, mustWork = TRUE))
  }
  if (dir.exists("stubs")) {
    return(normalizePath("stubs", mustWork = TRUE))
  }
  candidate
}

# Base-family packages whose functions live in stubs/base/base.json.
.base_family_packages <- c("base", "stats", "utils", "graphics", "grDevices", "methods")

# Fundamental base functions that are part of the evaluator or tracing machinery
# and must never be traced to avoid recursion or corrupting trace().
.untraceable_base_functions <- c(
  "trace", "untrace", ".doTrace", "tracingState",
  "return", "on.exit", "returnValue", "environment", "sys.frame", "sys.call",
  "sys.nframe", "parent.frame", "match.call", "Recall", "UseMethod", "NextMethod",
  "function", "{", "(", "<-", "<<-", "=", "if", "for", "while", "repeat", "next", "break",
  "$", "$<-", "[[", "[[<-", "[", "[<-", "::", ":::", "@", "@<-", "~",
  "stop", "warning", "message", "tryCatch", "withCallingHandlers", "signalCondition",
  "eval", "evalq", "local", "quote", "bquote", "substitute", "missing",
  "identical", "typeof", "oldClass", "class", "length", "anyNA", "is.null",
  "is.atomic", "is.list", "is.function", "isTRUE", "exists", "get", "names",
  "invisible", "suppressWarnings", "suppressMessages"
)

.concrete_modes <- c(
  "character", "complex", "double", "function",
  "integer", "list", "logical", "null", "raw"
)

.nse_eval_modes <- c(
  "quoted_symbol", "quoted_expression", "captures_promise",
  "data_mask", "tidy_select"
)

# Check version equality using package_version (dot-vs-dash tolerant).
same_version <- function(a, b) {
  if (length(a) != 1L || length(b) != 1L || is.na(a) || is.na(b)) return(FALSE)
  parsed <- tryCatch(list(package_version(a), package_version(b)), error = function(e) NULL)
  if (is.null(parsed)) return(identical(as.character(a), as.character(b)))
  identical(parsed[[1L]], parsed[[2L]])
}

# Read the pinned upstream version for a package from upstream-versions.json,
# returning NULL if the file or entry is absent.
resolve_pinned_version <- function(pkg, stub_root = .default_stub_root()) {
  pins_path <- file.path(stub_root, "..", "upstream-versions.json")
  if (!file.exists(pins_path) || !requireNamespace("jsonlite", quietly = TRUE)) {
    return(NULL)
  }
  pins <- tryCatch(jsonlite::read_json(pins_path), error = function(e) NULL)
  if (!is.list(pins)) return(NULL)
  if (!is.null(pins[[pkg]])) return(as.character(pins[[pkg]])[[1L]])
  if (pkg %in% .base_family_packages && !is.null(pins[["base"]])) {
    return(as.character(pins[["base"]])[[1L]])
  }
  NULL
}

# Resolve the stub JSON path for a package name (case-insensitive directory
# match, with base-family packages falling back to stubs/base/base.json).
resolve_stub_path <- function(pkg, stub_root = .default_stub_root()) {
  if (!is.character(pkg) || length(pkg) != 1L || !nzchar(pkg)) {
    stop("package name must be a non-empty string", call. = FALSE)
  }
  exact <- file.path(stub_root, pkg, paste0(pkg, ".json"))
  if (file.exists(exact)) {
    return(normalizePath(exact, mustWork = TRUE))
  }
  if (dir.exists(stub_root)) {
    dirs <- list.dirs(stub_root, full.names = TRUE, recursive = FALSE)
    matches <- dirs[tolower(basename(dirs)) == tolower(pkg)]
    if (length(matches) == 1L) {
      jsons <- list.files(matches[[1L]], pattern = "[.]json$", full.names = TRUE)
      if (length(jsons) == 1L) {
        return(normalizePath(jsons[[1L]], mustWork = TRUE))
      }
    }
  }
  if (pkg %in% .base_family_packages) {
    base_stub <- file.path(stub_root, "base", "base.json")
    if (file.exists(base_stub)) {
      return(normalizePath(base_stub, mustWork = TRUE))
    }
  }
  NULL
}

# Map R typeof() string to r-typeshed's return mode vocabulary.
normalize_observed_mode <- function(type_str) {
  if (type_str %in% c("closure", "builtin", "special")) {
    return("function")
  }
  if (identical(type_str, "NULL")) {
    return("null")
  }
  type_str
}

# Extract the 0-based argument index from a symbolic relative length like "arg0".
# Returns integer index (>= 0) or NA_integer_ if not an argN length.
parse_arg_length_index <- function(length_spec) {
  if (!is.character(length_spec) || length(length_spec) != 1L) {
    return(NA_integer_)
  }
  if (!grepl("^arg[0-9]+$", length_spec)) {
    return(NA_integer_)
  }
  as.integer(sub("^arg", "", length_spec))
}

# Extract the ordered parameter names from a stub function signature.
stub_param_names <- function(sig) {
  if (is.null(sig) || is.null(sig$params) || !length(sig$params)) {
    return(character())
  }
  vapply(sig$params, function(p) {
    if (is.character(p)) p[[1L]] else as.character(p$name)[[1L]]
  }, character(1))
}

# Return TRUE if `var_name` appears as an assignment target (<-, =, <<-) or
# for-loop variable anywhere in `expr`, so we skip exit-time argN measurement
# for functions that mutate their local parameter binding (e.g. base::rank).
.expr_assigns_var <- function(expr, var_name) {
  if (is.null(expr) || is.atomic(expr) || is.name(expr)) return(FALSE)
  if (is.call(expr)) {
    head_sym <- expr[[1L]]
    if (is.name(head_sym)) {
      op <- as.character(head_sym)
      if (op %in% c("<-", "=", "<<-") && length(expr) >= 2L) {
        lhs <- expr[[2L]]
        if (is.name(lhs) && identical(as.character(lhs), var_name)) return(TRUE)
        if (is.call(lhs)) {
          # Handle indexed/replacement assignments like x[i] <- ... or names(x) <- ...
          if (var_name %in% all.names(lhs)) return(TRUE)
        }
      } else if (identical(op, "for") && length(expr) >= 2L) {
        if (is.name(expr[[2L]]) && identical(as.character(expr[[2L]]), var_name)) return(TRUE)
      }
    }
    for (i in seq_along(expr)) {
      if (.expr_assigns_var(expr[[i]], var_name)) return(TRUE)
    }
    return(FALSE)
  }
  if (is.pairlist(expr) || is.list(expr) || is.expression(expr)) {
    for (i in seq_along(expr)) {
      if (.expr_assigns_var(expr[[i]], var_name)) return(TRUE)
    }
  }
  FALSE
}

# Schema effects that preserve the data frame's column count (length).
.length_preserving_schema_effects <- c("preserve", "rename", "relocate")

# Serialize a class character vector into a stable, non-empty lookup key.
.class_key <- function(cls) {
  if (length(cls) == 0L) "k:<none>" else paste0("k:", paste(cls, collapse = "\x1f"))
}

.format_class_vec <- function(cls) {
  if (length(cls) == 0L) "<classless>" else paste0("[", paste(cls, collapse = ", "), "]")
}

# Create a tracing session that can instrument either an attached package
# namespace or an arbitrary R environment (for synthetic unit tests).
new_trace_session <- function(envir,
                              functions,
                              stub_doc = NULL,
                              max_calls_per_fn = 5000L,
                              pkg = NULL) {
  # Capture base primitives before installing any traces so the recorder is
  # immune to tracing base functions.
  p_typeof <- base::typeof
  p_oldClass <- base::oldClass
  p_class <- base::class
  p_length <- base::length
  p_anyNA <- base::anyNA
  p_is_null <- base::is.null
  p_is_atomic <- base::is.atomic
  p_is_list <- base::is.list
  p_identical <- base::identical
  p_isTRUE <- base::isTRUE
  p_exists <- base::exists
  p_get <- base::get
  p_tryCatch <- base::tryCatch
  p_suppressWarnings <- base::suppressWarnings
  p_eval <- base::eval
  p_as_name <- base::as.name
  p_call <- base::call
  p_paste <- base::paste
  has_rlang <- requireNamespace("rlang", quietly = TRUE)
  p_env_binding_are_lazy <- if (has_rlang) rlang::env_binding_are_lazy else NULL

  sentinel <- new.env(parent = emptyenv())
  state <- new.env(parent = emptyenv())
  state$active <- FALSE
  state$in_tracer <- FALSE
  state$installed <- character()
  state$untraced <- list()
  state$records <- new.env(parent = emptyenv())
  state$max_calls <- as.integer(max_calls_per_fn)
  state$envir <- envir
  state$pkg <- pkg
  state$stub_doc <- stub_doc

  # Precompute per-function argN tracking specs from the stub (for object
  # return$length == "argN" or bare return == "arg0", when return_length and
  # column-changing schema_effect do not override it, the parameter is not NSE,
  # the function body does not reassign the parameter locally, and rlang is
  # available to verify the binding is not an unforced promise).
  arg_specs <- new.env(parent = emptyenv())
  if (has_rlang && !is.null(stub_doc) && is.list(stub_doc$functions)) {
    for (fn_name in functions) {
      sig <- stub_doc$functions[[fn_name]]
      if (is.null(sig) || !is.null(sig$return_length)) next
      if (!is.null(sig$schema_effect) &&
          !(as.character(sig$schema_effect)[[1L]] %in% .length_preserving_schema_effects)) {
        next
      }
      ret <- sig[["return"]]
      len_spec <- if (identical(ret, "arg0")) {
        "arg0"
      } else if (is.list(ret) && !is.null(ret$length)) {
        ret$length
      } else {
        NULL
      }
      arg_idx <- parse_arg_length_index(len_spec)
      if (is.na(arg_idx)) next
      fn_obj <- if (p_exists(fn_name, envir = envir, inherits = FALSE)) {
        p_get(fn_name, envir = envir, inherits = FALSE)
      } else {
        NULL
      }
      if (!is.function(fn_obj) || !identical(typeof(fn_obj), "closure")) next
      live_fmls <- names(formals(fn_obj))
      pnames <- if (length(live_fmls)) live_fmls else stub_param_names(sig)
      pos <- arg_idx + 1L
      if (pos < 1L || pos > length(pnames)) next
      pname <- pnames[[pos]]
      if (identical(pname, "...")) next
      eval_mode <- if (is.list(sig$eval)) sig$eval[[pname]] else NULL
      if (!is.null(eval_mode) && eval_mode %in% .nse_eval_modes) next
      fn_body <- body(fn_obj)
      # Skip functions that reassign the formal locally (e.g. rank() filtering
      # NAs out of x), since exit-time inspection would see the mutated value.
      if (.expr_assigns_var(fn_body, pname)) next
      arg_specs[[fn_name]] <- list(arg_index = arg_idx, param_name = pname)
    }
  }

  get_or_init_record <- function(fn_name) {
    if (p_exists(fn_name, envir = state$records, inherits = FALSE)) {
      return(p_get(fn_name, envir = state$records, inherits = FALSE))
    }
    rec <- new.env(parent = emptyenv())
    rec$calls <- 0L
    rec$error_calls <- 0L
    rec$capped <- FALSE
    rec$typeofs <- character()
    rec$modes <- character()
    rec$old_classes <- list()
    rec$r_classes <- list()
    rec$class_pairs <- list()
    rec$min_length <- NA_integer_
    rec$max_length <- NA_integer_
    rec$lengths <- integer()
    rec$any_na_true <- FALSE
    rec$any_na_false <- FALSE
    rec$is_null_true <- FALSE
    rec$is_null_false <- FALSE
    spec <- if (p_exists(fn_name, envir = arg_specs, inherits = FALSE)) {
      p_get(fn_name, envir = arg_specs, inherits = FALSE)
    } else {
      NULL
    }
    rec$arg_length <- if (!is.null(spec)) {
      list(
        arg_index = spec$arg_index,
        param_name = spec$param_name,
        checked_calls = 0L,
        mismatch_calls = 0L,
        examples = list()
      )
    } else {
      NULL
    }
    state$records[[fn_name]] <- rec
    rec
  }

  record_exit <- function(fn_name, rv, call_env) {
    if (!state$active || state$in_tracer) {
      return(invisible(NULL))
    }
    state$in_tracer <- TRUE
    on.exit(state$in_tracer <- FALSE, add = TRUE)

    rec <- get_or_init_record(fn_name)
    if (p_identical(rv, sentinel)) {
      rec$error_calls <- rec$error_calls + 1L
      return(invisible(NULL))
    }
    if (!is.na(state$max_calls) && state$max_calls > 0L && rec$calls >= state$max_calls) {
      rec$capped <- TRUE
      return(invisible(NULL))
    }
    rec$calls <- rec$calls + 1L

    tp <- p_typeof(rv)
    md <- normalize_observed_mode(tp)
    if (!(tp %in% rec$typeofs)) rec$typeofs <- c(rec$typeofs, tp)
    if (!(md %in% rec$modes)) rec$modes <- c(rec$modes, md)

    is_n <- p_is_null(rv)
    if (is_n) rec$is_null_true <- TRUE else rec$is_null_false <- TRUE

    oc <- p_oldClass(rv)
    if (p_is_null(oc)) oc <- character()
    rc <- p_class(rv)
    if (p_is_null(rc)) rc <- character()

    oc_key <- .class_key(oc)
    if (p_is_null(rec$old_classes[[oc_key]])) {
      rec$old_classes[[oc_key]] <- oc
    }
    rc_key <- .class_key(rc)
    if (p_is_null(rec$r_classes[[rc_key]])) {
      rec$r_classes[[rc_key]] <- rc
    }
    pair_key <- p_paste(oc_key, rc_key, sep = "\x1e")
    if (p_is_null(rec$class_pairs[[pair_key]])) {
      rec$class_pairs[[pair_key]] <- list(old_class = oc, r_class = rc)
    }

    len <- p_tryCatch(as.integer(p_length(rv)), error = function(e) NA_integer_)
    if (!is.na(len)) {
      if (is.na(rec$min_length) || len < rec$min_length) rec$min_length <- len
      if (is.na(rec$max_length) || len > rec$max_length) rec$max_length <- len
      if (p_length(rec$lengths) < 20L && !(len %in% rec$lengths)) {
        rec$lengths <- sort(c(rec$lengths, len))
      }
    }

    # Missingness: inspect atomic vectors and lists safely; NULL has no NAs.
    if (is_n) {
      rec$any_na_false <- TRUE
    } else if (tp %in% c("logical", "integer", "double", "complex", "character", "raw", "list")) {
      na_flag <- p_tryCatch(
        p_suppressWarnings(p_isTRUE(p_anyNA(rv))),
        error = function(e) NA
      )
      if (p_identical(na_flag, TRUE)) {
        rec$any_na_true <- TRUE
      } else if (p_identical(na_flag, FALSE)) {
        rec$any_na_false <- TRUE
      }
    }

    # Optional relative argN length check: read only already-evaluated,
    # non-missing, non-reassigned formal bindings so R promise semantics are
    # never altered and unforced promises are never forced.
    if (!p_is_null(rec$arg_length) && !is.na(len) && is.environment(call_env)) {
      pname <- rec$arg_length$param_name
      if (p_exists(pname, envir = call_env, inherits = FALSE)) {
        is_miss <- p_tryCatch(
          p_eval(p_call("missing", p_as_name(pname)), envir = call_env),
          error = function(e) TRUE
        )
        is_lazy <- if (has_rlang && p_identical(is_miss, FALSE)) {
          p_tryCatch(p_isTRUE(unname(p_env_binding_are_lazy(call_env, pname))), error = function(e) TRUE)
        } else {
          FALSE
        }
        if (p_identical(is_miss, FALSE) && !is_lazy) {
          arg_val <- p_tryCatch(
            p_get(pname, envir = call_env, inherits = FALSE),
            error = function(e) sentinel
          )
          if (!p_identical(arg_val, sentinel) &&
              (p_is_null(arg_val) || p_is_atomic(arg_val) || p_is_list(arg_val))) {
            arg_len <- p_tryCatch(as.integer(p_length(arg_val)), error = function(e) NA_integer_)
            if (!is.na(arg_len)) {
              rec$arg_length$checked_calls <- rec$arg_length$checked_calls + 1L
              if (!p_identical(len, arg_len)) {
                rec$arg_length$mismatch_calls <- rec$arg_length$mismatch_calls + 1L
                if (p_length(rec$arg_length$examples) < 5L) {
                  rec$arg_length$examples[[p_length(rec$arg_length$examples) + 1L]] <- list(
                    arg_length = arg_len,
                    return_length = len
                  )
                }
              }
            }
          }
        }
      }
    }

    invisible(NULL)
  }

  install <- function() {
    for (fn_name in functions) {
      if (identical(pkg, "base") && fn_name %in% .untraceable_base_functions) {
        state$untraced[[fn_name]] <- "reserved base evaluator/tracer function"
        next
      }
      if (!exists(fn_name, envir = envir, inherits = FALSE)) {
        state$untraced[[fn_name]] <- "not found in target environment"
        next
      }
      fn_obj <- tryCatch(get(fn_name, envir = envir, inherits = FALSE), error = function(e) NULL)
      if (!is.function(fn_obj)) {
        state$untraced[[fn_name]] <- "not a function"
        next
      }
      if (identical(typeof(fn_obj), "special")) {
        state$untraced[[fn_name]] <- "special primitive cannot be traced safely"
        next
      }
      exit_hook <- bquote(.(record_exit)(.(fn_name), returnValue(.(sentinel)), environment()))
      err <- tryCatch({
        invisible(utils::capture.output(
          suppressMessages(
            base::trace(fn_name, exit = exit_hook, where = envir, print = FALSE)
          )
        ))
        NULL
      }, error = function(e) conditionMessage(e))
      if (is.null(err)) {
        state$installed <- c(state$installed, fn_name)
      } else {
        state$untraced[[fn_name]] <- err
      }
    }
    invisible(state$installed)
  }

  uninstall <- function() {
    state$active <- FALSE
    for (fn_name in rev(state$installed)) {
      tryCatch(
        invisible(utils::capture.output(
          suppressMessages(base::untrace(fn_name, where = envir))
        )),
        error = function(e) NULL
      )
    }
    state$installed <- character()
    invisible(NULL)
  }

  collect <- function() {
    out <- list()
    rec_names <- sort(ls(state$records, all.names = TRUE))
    for (fn_name in rec_names) {
      rec <- state$records[[fn_name]]
      out[[fn_name]] <- list(
        calls = rec$calls,
        error_calls = rec$error_calls,
        capped = rec$capped,
        typeofs = I(rec$typeofs),
        modes = I(rec$modes),
        old_classes = I(lapply(unname(rec$old_classes), I)),
        r_classes = I(lapply(unname(rec$r_classes), I)),
        class_pairs = unname(rec$class_pairs),
        min_length = if (is.na(rec$min_length)) NULL else rec$min_length,
        max_length = if (is.na(rec$max_length)) NULL else rec$max_length,
        lengths = I(rec$lengths),
        any_na_observed = rec$any_na_true,
        non_na_observed = rec$any_na_false,
        null_observed = rec$is_null_true,
        non_null_observed = rec$is_null_false,
        arg_length = if (!is.null(rec$arg_length)) {
          list(
            arg_index = rec$arg_length$arg_index,
            param_name = rec$arg_length$param_name,
            checked_calls = rec$arg_length$checked_calls,
            mismatch_calls = rec$arg_length$mismatch_calls,
            examples = I(rec$arg_length$examples)
          )
        } else {
          NULL
        }
      )
    }
    list(
      traced_functions = state$installed,
      untraced_functions = state$untraced,
      observations = out
    )
  }

  list(
    state = state,
    install = install,
    uninstall = uninstall,
    activate = function() { state$active <- TRUE },
    deactivate = function() { state$active <- FALSE },
    collect = collect
  )
}

# Evaluate parsed expressions from `path` in `envir`, activating tracing ONLY
# around the workload expressions themselves (never around runner setup,
# parsing, capture.output, or cleanup).
.eval_r_file_under_trace <- function(path, envir, activate = NULL, deactivate = NULL) {
  exprs <- parse(file = path, keep.source = FALSE)
  if (!length(exprs)) {
    return(invisible(NULL))
  }
  if (is.function(activate)) activate()
  if (is.function(deactivate)) on.exit(deactivate(), add = TRUE)
  eval(exprs, envir = envir)
  invisible(NULL)
}

# Run installed Rd examples for a package in globalenv() (standard
# utils::example(local = FALSE) semantics) with post-topic cleanup.
run_package_examples <- function(pkg, topics = NULL, activate = NULL, deactivate = NULL) {
  db <- tryCatch(tools::Rd_db(pkg), error = function(e) list())
  topic_names <- sort(names(db))
  if (!is.null(topics)) {
    topic_names <- intersect(topic_names, topics)
  }
  topics_run <- 0L
  topics_ok <- 0L
  topics_failed <- 0L
  errors <- list()

  work_dir <- tempfile("r-typeshed-ex-")
  dir.create(work_dir, recursive = TRUE)
  old_wd <- getwd()
  grDevices::pdf(file = NULL)
  on.exit({
    tryCatch(grDevices::dev.off(), error = function(e) NULL)
    setwd(old_wd)
    unlink(work_dir, recursive = TRUE)
  }, add = TRUE)
  setwd(work_dir)

  for (nm in topic_names) {
    ex_file <- tempfile(pattern = "ex-", fileext = ".R", tmpdir = work_dir)
    tools::Rd2ex(db[[nm]], out = ex_file, commentDontrun = TRUE, commentDonttest = TRUE)
    if (!file.exists(ex_file) || file.info(ex_file)$size == 0L) {
      unlink(ex_file)
      next
    }
    topics_run <- topics_run + 1L
    before_globals <- ls(globalenv(), all.names = TRUE)
    err <- tryCatch({
      invisible(utils::capture.output(
        invisible(utils::capture.output(
          suppressMessages(suppressWarnings(
            .eval_r_file_under_trace(
              ex_file,
              envir = globalenv(),
              activate = activate,
              deactivate = deactivate
            )
          )),
          type = "output"
        )),
        type = "message"
      ))
      NULL
    }, error = function(e) conditionMessage(e))
    added_globals <- setdiff(ls(globalenv(), all.names = TRUE), before_globals)
    if (length(added_globals)) {
      rm(list = added_globals, envir = globalenv())
    }
    unlink(ex_file)
    if (is.null(err)) {
      topics_ok <- topics_ok + 1L
    } else {
      topics_failed <- topics_failed + 1L
      errors[[nm]] <- err
    }
  }

  list(
    topics_total = length(topic_names),
    topics_run = topics_run,
    topics_ok = topics_ok,
    topics_failed = topics_failed,
    errors = errors
  )
}

# Run installed package tests (if any) from a temporary copy of the package's
# tests/ directory so test drivers (e.g. testthat.R) find sibling subdirectories.
run_package_tests <- function(pkg, test_dir = NULL, activate = NULL, deactivate = NULL) {
  if (is.null(test_dir)) {
    test_dir <- system.file("tests", package = pkg)
  }
  if (!nzchar(test_dir) || !dir.exists(test_dir)) {
    return(list(files_total = 0L, files_ok = 0L, files_failed = 0L, errors = list()))
  }
  entries <- list.files(test_dir, full.names = TRUE, all.files = FALSE)
  if (!length(entries)) {
    return(list(files_total = 0L, files_ok = 0L, files_failed = 0L, errors = list()))
  }

  work_dir <- tempfile("r-typeshed-tests-")
  dir.create(work_dir, recursive = TRUE)
  old_wd <- getwd()
  grDevices::pdf(file = NULL)
  on.exit({
    tryCatch(grDevices::dev.off(), error = function(e) NULL)
    setwd(old_wd)
    unlink(work_dir, recursive = TRUE)
  }, add = TRUE)

  file.copy(entries, work_dir, recursive = TRUE)
  files <- sort(list.files(work_dir, pattern = "[.][Rr]$", full.names = TRUE))
  setwd(work_dir)

  files_ok <- 0L
  files_failed <- 0L
  errors <- list()
  for (path in files) {
    run_env <- new.env(parent = globalenv())
    err <- tryCatch({
      invisible(utils::capture.output(
        invisible(utils::capture.output(
          suppressMessages(suppressWarnings(
            .eval_r_file_under_trace(
              path,
              envir = run_env,
              activate = activate,
              deactivate = deactivate
            )
          )),
          type = "output"
        )),
        type = "message"
      ))
      NULL
    }, error = function(e) conditionMessage(e))
    if (is.null(err)) {
      files_ok <- files_ok + 1L
    } else {
      files_failed <- files_failed + 1L
      errors[[basename(path)]] <- err
    }
  }

  list(
    files_total = length(files),
    files_ok = files_ok,
    files_failed = files_failed,
    errors = errors
  )
}

# Run arbitrary R scripts in isolated environments.
run_custom_scripts <- function(scripts, activate = NULL, deactivate = NULL) {
  if (!length(scripts)) {
    return(list(files_total = 0L, files_ok = 0L, files_failed = 0L, errors = list()))
  }
  resolved <- normalizePath(scripts, mustWork = TRUE)
  files_ok <- 0L
  files_failed <- 0L
  errors <- list()

  work_dir <- tempfile("r-typeshed-scr-")
  dir.create(work_dir, recursive = TRUE)
  old_wd <- getwd()
  grDevices::pdf(file = NULL)
  on.exit({
    tryCatch(grDevices::dev.off(), error = function(e) NULL)
    setwd(old_wd)
    unlink(work_dir, recursive = TRUE)
  }, add = TRUE)
  setwd(work_dir)

  for (path in resolved) {
    run_env <- new.env(parent = globalenv())
    err <- tryCatch({
      invisible(utils::capture.output(
        invisible(utils::capture.output(
          suppressMessages(suppressWarnings(
            .eval_r_file_under_trace(
              path,
              envir = run_env,
              activate = activate,
              deactivate = deactivate
            )
          )),
          type = "output"
        )),
        type = "message"
      ))
      NULL
    }, error = function(e) conditionMessage(e))
    if (is.null(err)) {
      files_ok <- files_ok + 1L
    } else {
      files_failed <- files_failed + 1L
      errors[[basename(path)]] <- err
    }
  }

  list(
    files_total = length(resolved),
    files_ok = files_ok,
    files_failed = files_failed,
    errors = errors
  )
}

# Compare one function's aggregated observations against its stub signature.
# Returns a list of finding objects (empty list if clean).
diff_function_observation <- function(fn_name, obs, sig) {
  if (is.null(sig) || is.null(obs) || obs$calls == 0L) {
    return(list())
  }
  ret <- sig[["return"]]
  findings <- list()
  add_finding <- function(kind, declared, observed, message) {
    findings[[length(findings) + 1L]] <<- list(
      kind = kind,
      declared = declared,
      observed = observed,
      message = message
    )
  }

  # Bare string return: "arg0" carries an arg0 relative-length claim unless
  # overridden by return_length or a column-changing schema_effect;
  # "concat_of_args" is symbolic.
  if (!is.list(ret)) {
    has_len_changing_schema <- !is.null(sig$schema_effect) &&
      !(as.character(sig$schema_effect)[[1L]] %in% .length_preserving_schema_effects)
    if (identical(ret, "arg0") && is.null(sig$return_length) && !has_len_changing_schema) {
      al <- obs$arg_length
      if (!is.null(al) && al$mismatch_calls > 0L) {
        ex_strs <- vapply(al$examples, function(ex) {
          sprintf("%s=%d -> return=%d", al$param_name, ex$arg_length, ex$return_length)
        }, character(1))
        add_finding(
          kind = "relative_length_mismatch",
          declared = "arg0",
          observed = list(
            param_name = al$param_name,
            checked_calls = al$checked_calls,
            mismatch_calls = al$mismatch_calls,
            examples = al$examples
          ),
          message = sprintf(
            "stub claims return 'arg0' (param '%s') but %d/%d call(s) differed in length (e.g. %s)",
            al$param_name, al$mismatch_calls, al$checked_calls,
            paste(ex_strs, collapse = "; ")
          )
        )
      }
    }
    return(findings)
  }

  # 1. Mode / NULL check (skip when return_mode overrides return$mode).
  if (is.null(sig$return_mode) && !is.null(ret$mode)) {
    decl_mode <- as.character(ret$mode)[[1L]]
    if (decl_mode %in% .concrete_modes) {
      bad_modes <- setdiff(obs$modes, decl_mode)
      if (length(bad_modes)) {
        null_note <- if ("null" %in% bad_modes && !identical(decl_mode, "null")) {
          " (includes NULL)"
        } else if (identical(decl_mode, "null")) {
          " (non-NULL observed)"
        } else {
          ""
        }
        add_finding(
          kind = "mode_mismatch",
          declared = decl_mode,
          observed = obs$modes,
          message = sprintf(
            "stub claims mode '%s' but observed mode(s) [%s]%s",
            decl_mode, paste(bad_modes, collapse = ", "), null_note
          )
        )
      }
    } else if (identical(decl_mode, "union") && !is.null(ret$members) && length(ret$members)) {
      allowed <- unlist(ret$members, use.names = FALSE)
      bad_modes <- setdiff(obs$modes, allowed)
      if (length(bad_modes)) {
        add_finding(
          kind = "mode_mismatch",
          declared = allowed,
          observed = obs$modes,
          message = sprintf(
            "stub claims union mode [%s] but observed mode(s) [%s]",
            paste(allowed, collapse = ", "), paste(bad_modes, collapse = ", ")
          )
        )
      }
    }
  }

  # 2. Length check (skip when return_length rule overrides return$length).
  if (is.null(sig$return_length) && !is.null(ret$length)) {
    decl_len <- as.character(ret$length)[[1L]]
    if (identical(decl_len, "scalar") || grepl("^[0-9]+$", decl_len)) {
      expected_len <- if (identical(decl_len, "scalar")) 1L else as.integer(decl_len)
      if (!is.null(obs$min_length) && !is.null(obs$max_length) &&
          (obs$min_length != expected_len || obs$max_length != expected_len)) {
        bad_lens <- obs$lengths[obs$lengths != expected_len]
        label <- if (expected_len == 1L) "scalar (length 1)" else paste0("length ", expected_len)
        add_finding(
          kind = "length_mismatch",
          declared = decl_len,
          observed = list(min = obs$min_length, max = obs$max_length, sample = obs$lengths),
          message = sprintf(
            "stub claims %s but observed length(s) [%s] (range %d..%d)",
            label, paste(bad_lens, collapse = ", "), obs$min_length, obs$max_length
          )
        )
      }
    } else if (!is.na(parse_arg_length_index(decl_len))) {
      al <- obs$arg_length
      if (!is.null(al) && al$mismatch_calls > 0L) {
        ex_strs <- vapply(al$examples, function(ex) {
          sprintf("%s=%d -> return=%d", al$param_name, ex$arg_length, ex$return_length)
        }, character(1))
        add_finding(
          kind = "relative_length_mismatch",
          declared = decl_len,
          observed = list(
            param_name = al$param_name,
            checked_calls = al$checked_calls,
            mismatch_calls = al$mismatch_calls,
            examples = al$examples
          ),
          message = sprintf(
            "stub claims length '%s' (param '%s') but %d/%d call(s) differed (e.g. %s)",
            decl_len, al$param_name, al$mismatch_calls, al$checked_calls,
            paste(ex_strs, collapse = "; ")
          )
        )
      }
    }
  }

  # 3. Class check (only when the stub explicitly includes a "class" field).
  if ("class" %in% names(ret)) {
    decl_cls <- if (is.null(ret$class)) character() else unlist(ret$class, use.names = FALSE)
    if (length(decl_cls) == 0L) {
      # Stub explicitly claims classless (class: [] or class: null).
      classed <- Filter(function(cls) length(cls) > 0L, obs$old_classes)
      if (length(classed)) {
        shown <- vapply(classed, .format_class_vec, character(1))
        add_finding(
          kind = "class_mismatch",
          declared = list(),
          observed = classed,
          message = sprintf(
            "stub claims classless but observed class(es) %s",
            paste(shown, collapse = ", ")
          )
        )
      }
    } else {
      # Stub claims a specific class vector. Compare against explicit oldClass()
      # when present, or R's class() when unclassed (so e.g. ["matrix","array"]
      # matches matrices while ["Date"] flags plain numeric vectors).
      pairs <- obs$class_pairs
      if (is.null(pairs)) {
        pairs <- lapply(obs$old_classes, function(oc) list(old_class = oc, r_class = oc))
      }
      bad_classes <- list()
      for (p in pairs) {
        effective <- if (length(p$old_class) > 0L) p$old_class else p$r_class
        if (!identical(as.character(effective), as.character(decl_cls))) {
          bad_classes[[length(bad_classes) + 1L]] <- effective
        }
      }
      if (length(bad_classes)) {
        shown <- vapply(bad_classes, .format_class_vec, character(1))
        add_finding(
          kind = "class_mismatch",
          declared = as.list(decl_cls),
          observed = bad_classes,
          message = sprintf(
            "stub claims class %s but observed %s",
            .format_class_vec(decl_cls), paste(shown, collapse = ", ")
          )
        )
      }
    }
  }

  # 4. NA check (only when stub explicitly claims na: false).
  if ("na" %in% names(ret) && identical(ret$na, FALSE)) {
    if (isTRUE(obs$any_na_observed)) {
      add_finding(
        kind = "na_mismatch",
        declared = FALSE,
        observed = TRUE,
        message = "stub claims na: false but NA was observed"
      )
    }
  }

  findings
}

# Diff all collected observations against a stub document and build the
# structured report.
diff_observations_against_stub <- function(collected,
                                           stub_doc,
                                           package = NULL,
                                           package_version = NULL,
                                           pinned_version = NULL,
                                           stub_path = NULL,
                                           workload = list()) {
  observations <- collected$observations
  stub_funs <- if (!is.null(stub_doc) && is.list(stub_doc$functions)) stub_doc$functions else list()

  candidates <- list()
  checked_functions <- 0L
  clean_functions <- 0L
  total_findings <- 0L
  total_calls <- 0L
  error_calls <- 0L

  for (fn_name in sort(names(observations))) {
    obs <- observations[[fn_name]]
    total_calls <- total_calls + obs$calls
    error_calls <- error_calls + obs$error_calls
    if (obs$calls == 0L) next
    sig <- stub_funs[[fn_name]]
    if (is.null(sig)) next
    checked_functions <- checked_functions + 1L
    findings <- diff_function_observation(fn_name, obs, sig)
    if (length(findings)) {
      total_findings <- total_findings + length(findings)
      candidates[[fn_name]] <- list(
        "function" = fn_name,
        calls = obs$calls,
        error_calls = obs$error_calls,
        declared_return = sig[["return"]],
        observed = list(
          typeofs = obs$typeofs,
          modes = obs$modes,
          old_classes = obs$old_classes,
          min_length = obs$min_length,
          max_length = obs$max_length,
          lengths = obs$lengths,
          any_na_observed = obs$any_na_observed,
          null_observed = obs$null_observed
        ),
        findings = I(findings)
      )
    } else {
      clean_functions <- clean_functions + 1L
    }
  }

  # Strip internal class_pairs helper before emitting clean JSON observations.
  public_obs <- lapply(observations, function(obs) {
    obs$class_pairs <- NULL
    obs
  })

  version_matches_pin <- if (!is.null(pinned_version) && !is.null(package_version)) {
    same_version(package_version, pinned_version)
  } else {
    NULL
  }

  list(
    schema_version = 1L,
    tool = "r-typeshed/trace_observed_types",
    r_version = paste(R.version$major, R.version$minor, sep = "."),
    package = package,
    package_version = package_version,
    pinned_version = pinned_version,
    version_matches_pin = version_matches_pin,
    stub_path = stub_path,
    stub_version = if (!is.null(stub_doc)) stub_doc$version else NULL,
    workload = workload,
    summary = list(
      traced_functions = length(collected$traced_functions),
      untraced_functions = length(collected$untraced_functions),
      observed_functions = sum(vapply(observations, function(o) o$calls > 0L, logical(1))),
      total_calls = total_calls,
      error_calls = error_calls,
      checked_functions = checked_functions,
      clean_functions = clean_functions,
      suspect_functions = length(candidates),
      total_findings = total_findings
    ),
    candidates = candidates,
    observations = public_obs
  )
}

# Trace functions inside an arbitrary environment (ideal for synthetic tests)
# and diff against a stub document.
trace_environment <- function(envir,
                              stub_doc,
                              workload_fn,
                              functions = NULL,
                              package = "<synthetic>",
                              package_version = "0.0.0",
                              max_calls_per_fn = 5000L) {
  if (is.null(functions)) {
    functions <- sort(ls(envir, all.names = FALSE))
  }
  session <- new_trace_session(
    envir = envir,
    functions = functions,
    stub_doc = stub_doc,
    max_calls_per_fn = max_calls_per_fn,
    pkg = package
  )
  session$install()
  on.exit(session$uninstall(), add = TRUE)
  session$activate()
  workload_err <- tryCatch({
    workload_fn(envir)
    NULL
  }, error = function(e) conditionMessage(e))
  session$deactivate()
  collected <- session$collect()
  diff_observations_against_stub(
    collected = collected,
    stub_doc = stub_doc,
    package = package,
    package_version = package_version,
    workload = list(synthetic = list(error = workload_err))
  )
}

# End-to-end package tracing and stub diffing.
trace_package <- function(pkg,
                          stub_path = NULL,
                          functions = NULL,
                          examples = TRUE,
                          tests = FALSE,
                          scripts = character(),
                          max_calls_per_fn = 5000L,
                          stub_root = .default_stub_root()) {
  if (!requireNamespace("jsonlite", quietly = TRUE)) {
    stop("trace_observed_types.R requires jsonlite", call. = FALSE)
  }
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop(sprintf("package '%s' is not installed", pkg), call. = FALSE)
  }
  if (is.null(stub_path)) {
    stub_path <- resolve_stub_path(pkg, stub_root = stub_root)
  } else {
    stub_path <- normalizePath(stub_path, mustWork = TRUE)
  }
  stub_doc <- if (!is.null(stub_path)) jsonlite::read_json(stub_path) else NULL

  # Attach package so tracing package:<pkg> instruments both qualified pkg::fn()
  # and unqualified fn() calls (including re-exports).
  pkg_env_name <- paste0("package:", pkg)
  if (!(pkg_env_name %in% search())) {
    suppressPackageStartupMessages(library(pkg, character.only = TRUE))
  }
  target_env <- as.environment(pkg_env_name)

  exported <- sort(getNamespaceExports(pkg))
  if (is.null(functions)) {
    if (!is.null(stub_doc) && is.list(stub_doc$functions)) {
      functions <- intersect(exported, names(stub_doc$functions))
    } else {
      functions <- exported
    }
  } else {
    functions <- unique(as.character(functions))
  }

  # Normalize script paths before any workload changes working directory.
  if (length(scripts)) {
    scripts <- normalizePath(scripts, mustWork = TRUE)
  }

  session <- new_trace_session(
    envir = target_env,
    functions = functions,
    stub_doc = stub_doc,
    max_calls_per_fn = max_calls_per_fn,
    pkg = pkg
  )
  session$install()
  on.exit(session$uninstall(), add = TRUE)

  workload <- list()
  if (isTRUE(examples)) {
    workload$examples <- run_package_examples(
      pkg,
      activate = session$activate,
      deactivate = session$deactivate
    )
  }
  if (isTRUE(tests)) {
    workload$tests <- run_package_tests(
      pkg,
      activate = session$activate,
      deactivate = session$deactivate
    )
  }
  if (length(scripts)) {
    workload$scripts <- run_custom_scripts(
      scripts,
      activate = session$activate,
      deactivate = session$deactivate
    )
  }

  collected <- session$collect()
  pkg_ver <- as.character(utils::packageVersion(pkg))
  pinned_ver <- resolve_pinned_version(pkg, stub_root = stub_root)

  diff_observations_against_stub(
    collected = collected,
    stub_doc = stub_doc,
    package = pkg,
    package_version = pkg_ver,
    pinned_version = pinned_ver,
    stub_path = stub_path,
    workload = workload
  )
}

# Format a structured report as a human-readable review-candidate diff.
format_report_text <- function(report) {
  s <- report$summary
  lines <- c(
    sprintf(
      "Observed-type review report: %s %s (R %s)",
      report$package %||% "<unknown>",
      report$package_version %||% "?",
      report$r_version %||% "?"
    ),
    sprintf(
      "Stub: %s (version %s)",
      report$stub_path %||% "<none>",
      report$stub_version %||% "?"
    ),
    sprintf(
      "Summary: %d traced, %d observed (%d calls, %d errors), %d checked, %d clean, %d suspect (%d findings)",
      s$traced_functions, s$observed_functions, s$total_calls, s$error_calls,
      s$checked_functions, s$clean_functions, s$suspect_functions, s$total_findings
    )
  )
  if (!is.null(report$pinned_version) && identical(report$version_matches_pin, FALSE)) {
    lines <- c(lines, sprintf(
      "Warning: installed %s %s differs from pinned version %s in upstream-versions.json",
      report$package %||% "<unknown>",
      report$package_version %||% "?",
      report$pinned_version
    ))
  }
  if (!is.null(report$workload$examples)) {
    ex <- report$workload$examples
    lines <- c(lines, sprintf(
      "Workload (examples): %d/%d topics run (%d ok, %d failed)",
      ex$topics_run, ex$topics_total, ex$topics_ok, ex$topics_failed
    ))
  }
  if (!is.null(report$workload$tests)) {
    ts <- report$workload$tests
    lines <- c(lines, sprintf(
      "Workload (tests): %d files (%d ok, %d failed)",
      ts$files_total, ts$files_ok, ts$files_failed
    ))
  }
  if (!is.null(report$workload$scripts)) {
    sc <- report$workload$scripts
    lines <- c(lines, sprintf(
      "Workload (scripts): %d files (%d ok, %d failed)",
      sc$files_total, sc$files_ok, sc$files_failed
    ))
  }

  if (!length(report$candidates)) {
    lines <- c(lines, "", "No suspect stub return contracts found.")
    return(paste(lines, collapse = "\n"))
  }

  lines <- c(
    lines,
    "",
    "Suspect stub returns (review candidates only -- never auto-applied):"
  )
  for (fn_name in sort(names(report$candidates))) {
    cand <- report$candidates[[fn_name]]
    decl_json <- if (requireNamespace("jsonlite", quietly = TRUE)) {
      as.character(jsonlite::toJSON(cand$declared_return, auto_unbox = TRUE))
    } else {
      paste(capture.output(dput(cand$declared_return)), collapse = " ")
    }
    obs <- cand$observed
    cls_str <- if (length(obs$old_classes)) {
      paste(vapply(obs$old_classes, .format_class_vec, character(1)), collapse = ", ")
    } else {
      "<classless>"
    }
    lines <- c(
      lines,
      sprintf("  %s (%d calls):", fn_name, cand$calls),
      sprintf("    declared: %s", decl_json),
      sprintf(
        "    observed: mode=[%s] length=%s..%s class=%s anyNA=%s null=%s",
        paste(obs$modes, collapse = ", "),
        obs$min_length %||% "?",
        obs$max_length %||% "?",
        cls_str,
        tolower(as.character(isTRUE(obs$any_na_observed))),
        tolower(as.character(isTRUE(obs$null_observed)))
      )
    )
    for (f in cand$findings) {
      lines <- c(lines, sprintf("    - [%s] %s", f$kind, f$message))
    }
  }
  paste(lines, collapse = "\n")
}

`%||%` <- function(a, b) if (is.null(a)) b else a

print_usage <- function() {
  cat(paste(
    "Usage: Rscript --vanilla scripts/trace_observed_types.R <package> [options]",
    "",
    "Offline observed-type harness: trace package examples/tests/scripts and",
    "diff observed return types against r-typeshed stubs (review candidates only).",
    "",
    "Options:",
    "  --examples              Run installed Rd examples (default if no workload given)",
    "  --no-examples           Skip installed Rd examples",
    "  --tests                 Run installed package tests (if present)",
    "  --script <path>         Run a custom R script under tracing (repeatable)",
    "  --stub <path>           Path to stub JSON (auto-discovered from stubs/ by default)",
    "  --functions <a,b,...>   Comma-separated list of function names to trace",
    "  --json                  Emit structured JSON report to stdout",
    "  --json-out <path>       Write structured JSON report to <path>",
    "  --max-calls <N>         Cap recorded calls per function (default: 5000)",
    "  --fail-on-suspect       Exit with status 1 if any suspect candidates are found",
    "  --help, -h              Show this help message",
    sep = "\n"
  ), "\n")
}

parse_cli_args <- function(argv) {
  opts <- list(
    pkg = NULL,
    examples = NULL,
    tests = FALSE,
    scripts = character(),
    stub = NULL,
    functions = NULL,
    json = FALSE,
    json_out = NULL,
    max_calls = 5000L,
    fail_on_suspect = FALSE,
    help = FALSE
  )
  i <- 1L
  n <- length(argv)
  while (i <= n) {
    arg <- argv[[i]]
    if (arg %in% c("--help", "-h")) {
      opts$help <- TRUE
      return(opts)
    } else if (identical(arg, "--examples")) {
      opts$examples <- TRUE
    } else if (identical(arg, "--no-examples")) {
      opts$examples <- FALSE
    } else if (identical(arg, "--tests")) {
      opts$tests <- TRUE
    } else if (identical(arg, "--json")) {
      opts$json <- TRUE
    } else if (identical(arg, "--fail-on-suspect")) {
      opts$fail_on_suspect <- TRUE
    } else if (identical(arg, "--script")) {
      if (i == n) stop("--script requires a path", call. = FALSE)
      i <- i + 1L
      opts$scripts <- c(opts$scripts, argv[[i]])
    } else if (identical(arg, "--stub")) {
      if (i == n) stop("--stub requires a path", call. = FALSE)
      i <- i + 1L
      opts$stub <- argv[[i]]
    } else if (identical(arg, "--functions")) {
      if (i == n) stop("--functions requires a comma-separated list", call. = FALSE)
      i <- i + 1L
      opts$functions <- trimws(strsplit(argv[[i]], ",", fixed = TRUE)[[1L]])
      opts$functions <- opts$functions[nzchar(opts$functions)]
    } else if (identical(arg, "--json-out")) {
      if (i == n) stop("--json-out requires a path", call. = FALSE)
      i <- i + 1L
      opts$json_out <- argv[[i]]
    } else if (identical(arg, "--max-calls")) {
      if (i == n) stop("--max-calls requires an integer", call. = FALSE)
      i <- i + 1L
      val <- suppressWarnings(as.integer(argv[[i]]))
      if (is.na(val) || val < 1L) stop("--max-calls must be a positive integer", call. = FALSE)
      opts$max_calls <- val
    } else if (startsWith(arg, "-")) {
      stop(sprintf("unknown option: %s", arg), call. = FALSE)
    } else if (is.null(opts$pkg)) {
      opts$pkg <- arg
    } else {
      stop(sprintf("unexpected positional argument: %s", arg), call. = FALSE)
    }
    i <- i + 1L
  }
  # Default to --examples when no workload flag was explicitly supplied.
  if (is.null(opts$examples)) {
    opts$examples <- !isTRUE(opts$tests) && !length(opts$scripts)
  }
  opts
}

main <- function(argv) {
  opts <- parse_cli_args(argv)
  if (isTRUE(opts$help) || is.null(opts$pkg)) {
    print_usage()
    if (!isTRUE(opts$help)) quit(status = 1L)
    return(invisible(NULL))
  }
  report <- trace_package(
    pkg = opts$pkg,
    stub_path = opts$stub,
    functions = opts$functions,
    examples = opts$examples,
    tests = opts$tests,
    scripts = opts$scripts,
    max_calls_per_fn = opts$max_calls
  )
  if (!is.null(opts$json_out)) {
    out_resolved <- normalizePath(opts$json_out, mustWork = FALSE)
    stub_resolved <- if (!is.null(report$stub_path)) {
      normalizePath(report$stub_path, mustWork = FALSE)
    } else {
      NULL
    }
    if (!is.null(stub_resolved) && identical(out_resolved, stub_resolved)) {
      stop("--json-out must not overwrite the input stub file", call. = FALSE)
    }
    canonical_stubs <- normalizePath(.default_stub_root(), mustWork = FALSE)
    sep <- .Platform$file.sep
    if (identical(out_resolved, canonical_stubs) ||
        startsWith(out_resolved, paste0(canonical_stubs, sep))) {
      stop("--json-out must not write inside the stubs/ directory", call. = FALSE)
    }
    out_dir <- dirname(out_resolved)
    tmp_out <- tempfile(pattern = ".observed-report-", tmpdir = out_dir, fileext = ".json")
    on.exit(if (file.exists(tmp_out)) unlink(tmp_out), add = TRUE)
    jsonlite::write_json(report, tmp_out, auto_unbox = TRUE, pretty = TRUE, null = "null")
    if (!file.rename(tmp_out, out_resolved)) {
      stop(sprintf("failed to move report into %s", out_resolved), call. = FALSE)
    }
  }
  if (isTRUE(opts$json)) {
    cat(jsonlite::toJSON(report, auto_unbox = TRUE, pretty = TRUE, null = "null"), "\n")
  } else {
    cat(format_report_text(report), "\n")
  }
  if (isTRUE(opts$fail_on_suspect) && report$summary$suspect_functions > 0L) {
    quit(status = 1L)
  }
  invisible(report)
}

if (sys.nframe() == 0L) {
  main(commandArgs(trailingOnly = TRUE))
}
