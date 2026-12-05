#!/usr/bin/env Rscript

# Generate NSE (non-standard evaluation) metadata candidates from GNU R
# runtime promise witnesses combined with closure AST inspection.
#
# Writes a structured JSON candidate report with provenance to stdout or a
# review file (--output). Never writes into stubs/ directly.

NSE_SENTINEL_SYMBOL <- ".r_typeshed_nse_sentinel"
NSE_ERROR_TAG <- "r-typeshed-nse-sentinel-forced"
STANDARD_PACKAGES <- c("base", "stats", "utils", "graphics", "grDevices", "methods")

LABEL_FUNCTIONS <- c(
  "deparse", "deparse1", "format", "paste", "paste0", "sprintf",
  "gettextf", "sQuote", "dQuote", "stop", "warning", "message",
  "cat", "print", "strwrap", "simpleError", "simpleWarning", "simpleMessage"
)

EVAL_FUNCTIONS <- c("eval", "evalq", "eval.parent", "local")

DOTS_CAPTURE_FUNCTIONS <- c(
  "enquos", "quos", "exprs", "ensyms", "alist", "expression"
)

SIDE_EFFECT_BLOCKLIST <- c(
  # Session, process, debugger, and runtime control
  "q", "quit", "browser", "debug", "debugonce", "undebug", "trace", "untrace",
  "recover", "system", "system2", "shell", "shell.exec", "Sys.sleep",
  "Sys.setenv", "Sys.unsetenv", "Sys.setlocale", "Sys.chmod", "Sys.umask",
  "Sys.setFileTime", "options", "setwd", "sink", "closeAllConnections", "gc",
  "gctorture", "gctorture2", "mem.maxVSize", "mem.maxNSize", "memory.limit",
  "reg.finalizer", "on.exit", "sys.on.exit", "setTimeLimit",
  "setSessionTimeLimit", "addTaskCallback", "removeTaskCallback",
  "taskCallbackManager",
  # File system, IO, connections, and serialization
  "unlink", "file.remove", "file.create", "file.copy", "file.rename",
  "file.symlink", "file.link", "file.append", "dir.create", "write",
  "writeLines", "writeBin", "writeChar", "write.table", "write.csv",
  "write.csv2", "write.dcf", "save", "saveRDS", "save.image", "dump", "dput",
  "cat", "print", "readline", "scan", "readLines", "readChar", "readBin",
  "readRDS", "read.table", "read.csv", "read.csv2", "read.delim", "read.dcf",
  "source", "sys.source", "load", "parse", "capture.output", "file", "url",
  "pipe", "fifo", "socketConnection", "serverSocket", "socketAccept", "gzfile",
  "bzfile", "xzfile", "unz", "download.file", "browseURL", "close", "open",
  "flush", "seek", "truncate", "pushBack", "showConnections",
  # Search path, namespace, and binding mutation
  "attach", "detach", "library", "require", "requireNamespace", "loadNamespace",
  "unloadNamespace", "attachNamespace", "rm", "remove", "assign",
  "unlockBinding", "lockBinding", "lockEnvironment", "makeActiveBinding",
  "bindingIsLocked", "setHook", "packageStartupMessage",
  # Control-flow, assignment, and internal special primitives
  "if", "for", "while", "repeat", "break", "next", "function", "return",
  "<-", "<<-", "=", "$", "$<-", "@", "@<-", "[", "[<-", "[[", "[[<-",
  "{", "(", "~", "::", ":::", ".Internal", ".Primitive", ".Call", ".External",
  ".External2", ".Fortran", ".C", "UseMethod", "NextMethod", "standardGeneric",
  # Interactive, editors, pagers, package management, and graphics devices
  "install.packages", "remove.packages", "update.packages", "edit",
  "edit.data.frame", "edit.default", "edit.matrix", "edit.vignette",
  "file.edit", "fix", "page", "vi", "pico", "xedit", "emacs", "dataentry",
  "de", "de.ncols", "de.restore", "de.setup", "menu", "select.list",
  "file.choose", "askYesNo", "View", "help", "help.start", "help.search",
  "example", "demo", "vignette", "bug.report", "pdf", "png", "jpeg", "bmp",
  "tiff", "svg", "postscript", "cairo_pdf", "cairo_ps", "X11", "quartz",
  "windows", "dev.new", "dev.off", "dev.set", "dev.cur", "dev.copy",
  "graphics.off", "par", "plot", "plot.new", "plot.window", "hist", "boxplot",
  "barplot", "pairs", "image", "contour", "persp", "curve", "abline", "lines",
  "points", "text", "mtext", "title", "legend", "axis", "box", "grid", "rug",
  "segments", "arrows", "polygon", "rect", "symbols", "stars", "mosaicplot",
  "assocplot", "coplot", "interaction.plot", "qqnorm", "qqplot", "qqline",
  "matplot", "matlines", "matpoints", "stripchart", "stem", "sunflowerplot",
  "smoothScatter", "fourfoldplot", "cdplot", "spineplot", "dotchart", "pie",
  "biplot", "screeplot", "termplot", "ts.plot", "lag.plot", "monthplot",
  "spectrum", "acf", "pacf", "ccf", "cpgram", "identify", "locator",
  "set.seed", "RNGkind", "RNGversion", "suppressWarnings", "suppressMessages",
  "suppressPackageStartupMessages", "tryCatch", "withCallingHandlers",
  "withRestarts", "invokeRestart", "signalCondition", "stop", "warning",
  "message", "gettext", "ngettext", "bindtextdomain"
)

`%||%` <- function(x, y) if (is.null(x)) y else x

is_side_effect_blocked <- function(fn_name) {
  (fn_name %in% SIDE_EFFECT_BLOCKLIST) ||
    grepl("^(edit|fix|View|file\\.edit|page)(\\.|$)", fn_name)
}

call_head_name <- function(expr) {
  if (!is.call(expr) || length(expr) == 0L) return("")
  head <- expr[[1L]]
  if (is.symbol(head)) return(as.character(head))
  if (is.call(head) && length(head) == 3L &&
      is.symbol(head[[1L]]) &&
      as.character(head[[1L]]) %in% c("::", ":::")) {
    return(as.character(head[[3L]]))
  }
  ""
}

expr_contains_symbol <- function(node, sym_name) {
  if (missing(node) || is.null(node)) return(FALSE)
  if (is.symbol(node)) return(identical(as.character(node), sym_name))
  if (is.call(node) || is.pairlist(node) || is.expression(node) || is.list(node)) {
    for (i in seq_along(node)) {
      elem <- node[[i]]
      if (!missing(elem) && expr_contains_symbol(elem, sym_name)) return(TRUE)
    }
  }
  FALSE
}

extract_string_literals <- function(node) {
  if (missing(node) || is.null(node)) return(character())
  if (is.character(node)) return(node)
  if (is.call(node) && identical(call_head_name(node), "c")) {
    out <- character()
    for (i in seq_along(node)[-1L]) {
      out <- c(out, extract_string_literals(node[[i]]))
    }
    return(out)
  }
  character()
}

get_fn_formals <- function(fn) {
  if (!is.function(fn)) return(NULL)
  f <- formals(fn)
  if (is.null(f) && is.primitive(fn)) {
    a <- args(fn)
    if (is.function(a)) f <- formals(a)
  }
  f
}

# ---------------------------------------------------------------------------
# Layer 1: Static AST Inspection
# ---------------------------------------------------------------------------

analyze_body_nse <- function(fn, params = names(get_fn_formals(fn))) {
  if (is.null(params)) params <- character()
  empty_formal <- function() {
    list(
      ast_substitute = FALSE,
      ast_substitute_non_label = FALSE,
      ast_substitute_label_only = FALSE,
      ast_substitute_in_eval = FALSE,
      ast_direct_eval = FALSE,
      ast_unconditional_eval = FALSE,
      ast_conditional_only = FALSE,
      ast_missing_check = FALSE,
      ast_match_call_targeted = FALSE,
      ast_dots_forwarded = FALSE,
      ast_dots_captured = FALSE
    )
  }
  per_formal <- setNames(lapply(params, function(...) empty_formal()), params)
  result <- list(
    is_primitive = is.primitive(fn),
    ast_match_call = FALSE,
    ast_match_call_eval = FALSE,
    ast_match_call_label_only = FALSE,
    ast_match_call_delegates = list(),
    ast_sys_call = FALSE,
    ast_sys_call_capture_all = FALSE,
    s3_generic = NULL,
    formals = per_formal
  )
  if (is.primitive(fn) || is.null(body(fn))) return(result)

  mc_vars <- character()
  sub_vars <- list()
  mc_any_non_label <- FALSE
  mc_any_eval <- FALSE

  extract_quoted_target <- function(rhs) {
    if (!is.call(rhs) || !identical(call_head_name(rhs), "quote") || length(rhs) != 2L) {
      return(NULL)
    }
    inner <- rhs[[2L]]
    if (is.symbol(inner)) {
      return(list(pkg = NULL, fn = as.character(inner)))
    }
    if (is.call(inner) && length(inner) == 3L && is.symbol(inner[[1L]]) &&
        as.character(inner[[1L]]) %in% c("::", ":::") &&
        is.symbol(inner[[2L]]) && is.symbol(inner[[3L]])) {
      return(list(pkg = as.character(inner[[2L]]), fn = as.character(inner[[3L]])))
    }
    NULL
  }

  walk <- function(node, in_label = FALSE, in_cond = FALSE, in_eval = FALSE,
                   in_quote = FALSE, in_sub = FALSE) {
    if (missing(node) || is.null(node)) return(invisible())

    if (is.symbol(node)) {
      nm <- as.character(node)
      if (!in_quote && !in_sub && nm %in% params) {
        result$formals[[nm]]$ast_direct_eval <<- TRUE
        if (!in_cond) result$formals[[nm]]$ast_unconditional_eval <<- TRUE
      }
      return(invisible())
    }

    if (!is.call(node)) {
      if (is.pairlist(node) || is.expression(node) || is.list(node)) {
        for (i in seq_along(node)) {
          elem <- node[[i]]
          if (!missing(elem)) walk(elem, in_label, in_cond, in_eval, in_quote, in_sub)
        }
      }
      return(invisible())
    }

    head <- call_head_name(node)

    # Do not descend into nested function definitions: substitute(), missing(),
    # match.call(), and sys.call() inside an inner closure inspect that inner
    # closure's frame, not the enclosing function's formals.
    if (identical(head, "function")) return(invisible())

    # UseMethod("generic") marks an S3 generic.
    if (identical(head, "UseMethod") && length(node) >= 2L && is.character(node[[2L]])) {
      result$s3_generic <<- node[[2L]][[1L]]
    }

    # Track variable assignments from match.call() or substitute(),
    # mc[[1L]] <- quote(pkg::fn) call delegations, and skip mc$field <- NULL
    # deletions (which drop normal arguments before forwarding to model.frame).
    if (head %in% c("<-", "=", "<<-") && length(node) == 3L) {
      lhs_node <- node[[2L]]
      rhs_node <- node[[3L]]
      if (is.call(lhs_node) && call_head_name(lhs_node) %in% c("$", "[[")) {
        # Detect mc[[1L]] <- quote(stats::lm)
        if (identical(call_head_name(lhs_node), "[[") && length(lhs_node) >= 3L &&
            is.symbol(lhs_node[[2L]]) && as.character(lhs_node[[2L]]) %in% mc_vars &&
            is.numeric(lhs_node[[3L]]) && identical(as.integer(lhs_node[[3L]]), 1L)) {
          tgt <- extract_quoted_target(rhs_node)
          if (!is.null(tgt) && !identical(tgt$fn, "model.frame")) {
            result$ast_match_call_delegates[[length(result$ast_match_call_delegates) + 1L]] <<- tgt
          }
        }
        # Skip mc$field <- NULL and chained mc$a <- mc$b <- NULL
        rhs_tail <- rhs_node
        while (is.call(rhs_tail) && call_head_name(rhs_tail) %in% c("<-", "=") &&
               length(rhs_tail) == 3L) {
          rhs_tail <- rhs_tail[[3L]]
        }
        if (is.null(rhs_tail)) return(invisible())
      }
      if (is.symbol(lhs_node)) {
        lhs <- as.character(lhs_node)
        if (is.call(rhs_node)) {
          rhs_head <- call_head_name(rhs_node)
          if (identical(rhs_head, "match.call")) {
            mc_vars <<- unique(c(mc_vars, lhs))
          } else if (rhs_head %in% c("<-", "=") && length(rhs_node) == 3L &&
                     is.call(rhs_node[[3L]]) &&
                     identical(call_head_name(rhs_node[[3L]]), "match.call")) {
            mc_vars <<- unique(c(mc_vars, lhs, as.character(rhs_node[[2L]])))
          } else if (identical(rhs_head, "substitute") && length(rhs_node) >= 2L) {
            hit <- params[vapply(params, function(p) expr_contains_symbol(rhs_node[[2L]], p), logical(1))]
            if (length(hit)) sub_vars[[lhs]] <<- unique(c(sub_vars[[lhs]], hit))
          }
        }
      }
    }

    # missing(p) / maybe_missing(p)
    if (head %in% c("missing", "maybe_missing") && length(node) >= 2L && is.symbol(node[[2L]])) {
      p <- as.character(node[[2L]])
      if (p %in% params) result$formals[[p]]$ast_missing_check <<- TRUE
      return(invisible())
    }

    # quote(expr) / Quote(expr)
    if (head %in% c("quote", "Quote")) {
      return(invisible())
    }

    # substitute(expr, env)
    if (identical(head, "substitute") && length(node) >= 2L) {
      expr_arg <- node[[2L]]
      has_custom_env <- length(node) >= 3L &&
        !(is.call(node[[3L]]) && identical(call_head_name(node[[3L]]), "environment"))
      if (!has_custom_env) {
        for (p in params) {
          if (expr_contains_symbol(expr_arg, p)) {
            result$formals[[p]]$ast_substitute <<- TRUE
            if (!in_label) result$formals[[p]]$ast_substitute_non_label <<- TRUE
            if (in_eval) result$formals[[p]]$ast_substitute_in_eval <<- TRUE
            if (identical(p, "...")) result$formals[["..."]]$ast_dots_captured <<- TRUE
          }
        }
      }
      if (length(node) >= 3L) {
        walk(node[[3L]], in_label, in_cond, in_eval, in_quote, in_sub)
      }
      return(invisible())
    }

    # match.call(...)
    if (identical(head, "match.call")) {
      result$ast_match_call <<- TRUE
      if (!in_label) mc_any_non_label <<- TRUE
      return(invisible())
    }

    # sys.call(...)
    if (identical(head, "sys.call")) {
      result$ast_sys_call <<- TRUE
      return(invisible())
    }

    # as.list(sys.call())[-1L] pattern (as in base::alist)
    if (identical(head, "[") && length(node) >= 2L && is.call(node[[2L]]) &&
        identical(call_head_name(node[[2L]]), "as.list") &&
        length(node[[2L]]) >= 2L && is.call(node[[2L]][[2L]]) &&
        identical(call_head_name(node[[2L]][[2L]]), "sys.call")) {
      result$ast_sys_call <<- TRUE
      result$ast_sys_call_capture_all <<- TRUE
      if ("..." %in% params) result$formals[["..."]]$ast_dots_captured <<- TRUE
    }

    # Detect match.call() targeting: mc$param, mc[["param"]], match.call()$...
    if (head %in% c("$", "[[") && length(node) >= 3L) {
      obj <- node[[2L]]
      is_mc_obj <- (is.symbol(obj) && as.character(obj) %in% mc_vars) ||
        (is.call(obj) && identical(call_head_name(obj), "match.call"))
      if (is_mc_obj) {
        field <- if (is.symbol(node[[3L]])) as.character(node[[3L]])
                 else if (is.character(node[[3L]]) && length(node[[3L]]) == 1L) node[[3L]]
                 else ""
        if (nzchar(field) && field %in% params) {
          result$formals[[field]]$ast_match_call_targeted <<- TRUE
          if (identical(field, "...")) result$formals[["..."]]$ast_dots_captured <<- TRUE
        }
      }
    }

    # Detect match(c("formula", "subset", ...), names(mc), ...)
    if (identical(head, "match") && length(node) >= 3L) {
      target_expr <- node[[3L]]
      is_mc_names <- is.call(target_expr) && identical(call_head_name(target_expr), "names") &&
        length(target_expr) >= 2L && is.symbol(target_expr[[2L]]) &&
        as.character(target_expr[[2L]]) %in% mc_vars
      if (is_mc_names) {
        lits <- extract_string_literals(node[[2L]])
        for (p in intersect(lits, params)) {
          result$formals[[p]]$ast_match_call_targeted <<- TRUE
        }
      }
    }

    # Detect eval(mc, ...) or eval(sub_var, ...)
    if (head %in% EVAL_FUNCTIONS && length(node) >= 2L) {
      arg1 <- node[[2L]]
      if (is.symbol(arg1)) {
        v <- as.character(arg1)
        if (v %in% mc_vars) mc_any_eval <<- TRUE
        if (v %in% names(sub_vars)) {
          for (p in sub_vars[[v]]) result$formals[[p]]$ast_substitute_in_eval <<- TRUE
        }
      }
    }

    # Detect dots capture helpers (rlang::enquos(...), quos(...), exprs(...), etc.)
    if (head %in% DOTS_CAPTURE_FUNCTIONS && "..." %in% params) {
      for (i in seq_along(node)[-1L]) {
        if (is.symbol(node[[i]]) && identical(as.character(node[[i]]), "...")) {
          result$formals[["..."]]$ast_dots_captured <<- TRUE
        }
      }
    }

    # Detect ... forwarding in ordinary calls
    if ("..." %in% params && !(head %in% c("substitute", "quote", "match.call", "sys.call", DOTS_CAPTURE_FUNCTIONS))) {
      for (i in seq_along(node)[-1L]) {
        elem <- node[[i]]
        if (!missing(elem) && is.symbol(elem) && identical(as.character(elem), "...")) {
          result$formals[["..."]]$ast_dots_forwarded <<- TRUE
        }
      }
    }

    next_label <- in_label || (head %in% LABEL_FUNCTIONS)
    next_eval <- in_eval || (head %in% EVAL_FUNCTIONS)

    # Special conditional control-flow handling
    if (identical(head, "if") && length(node) >= 3L) {
      walk(node[[2L]], next_label, in_cond, next_eval, in_quote, in_sub)
      walk(node[[3L]], next_label, TRUE, next_eval, in_quote, in_sub)
      if (length(node) >= 4L) walk(node[[4L]], next_label, TRUE, next_eval, in_quote, in_sub)
      return(invisible())
    }
    if (identical(head, "switch") && length(node) >= 2L) {
      walk(node[[2L]], next_label, in_cond, next_eval, in_quote, in_sub)
      if (length(node) >= 3L) {
        for (i in seq.int(3L, length(node))) {
          elem <- node[[i]]
          if (!missing(elem)) walk(elem, next_label, TRUE, next_eval, in_quote, in_sub)
        }
      }
      return(invisible())
    }
    if (head %in% c("&&", "||") && length(node) == 3L) {
      walk(node[[2L]], next_label, in_cond, next_eval, in_quote, in_sub)
      walk(node[[3L]], next_label, TRUE, next_eval, in_quote, in_sub)
      return(invisible())
    }

    if (is.call(node[[1L]])) {
      walk(node[[1L]], next_label, in_cond, next_eval, in_quote, in_sub)
    }
    for (i in seq_along(node)[-1L]) {
      elem <- node[[i]]
      if (!missing(elem)) {
        arg_name <- names(node)[[i]] %||% ""
        arg_label <- next_label || (identical(arg_name, "call") && is.call(elem) &&
                                    identical(call_head_name(elem), "match.call"))
        walk(elem, arg_label, in_cond, next_eval, in_quote, in_sub)
      }
    }
  }

  walk(body(fn))

  result$ast_match_call_eval <- mc_any_eval
  result$ast_match_call_label_only <- result$ast_match_call && !mc_any_eval && !mc_any_non_label

  for (p in params) {
    info <- result$formals[[p]]
    info$ast_substitute_label_only <- info$ast_substitute && !info$ast_substitute_non_label
    info$ast_conditional_only <- info$ast_direct_eval && !info$ast_unconditional_eval
    result$formals[[p]] <- info
  }
  result
}

# ---------------------------------------------------------------------------
# Layer 2: S3 Method Discovery
# ---------------------------------------------------------------------------

discover_s3_methods <- function(generic_name, package, max_methods = 8L) {
  ns_list <- unique(c(package, if (identical(package, "base")) STANDARD_PACKAGES))
  found <- list()
  priority_classes <- c("data.frame", "formula", "default", "list", "matrix")

  add_method <- function(cls, fn, src_pkg) {
    key <- paste0(generic_name, ".", cls)
    if (is.null(found[[key]]) && is.function(fn)) {
      found[[key]] <<- list(name = key, class = cls, fn = fn, source_package = src_pkg)
    }
  }

  for (pkg in ns_list) {
    if (!requireNamespace(pkg, quietly = TRUE)) next
    ns <- asNamespace(pkg)
    for (cls in priority_classes) {
      m <- tryCatch(utils::getS3method(generic_name, cls, optional = TRUE, envir = ns),
                    error = function(e) NULL)
      if (is.function(m)) add_method(cls, m, pkg)
    }
    tbl <- tryCatch(get(".__S3MethodsTable__.", envir = ns, inherits = FALSE),
                    error = function(e) NULL)
    if (is.environment(tbl)) {
      prefix <- paste0(generic_name, ".")
      mnames <- ls(tbl, all.names = TRUE)
      mnames <- mnames[startsWith(mnames, prefix)]
      for (mn in sort(mnames)) {
        if (length(found) >= max_methods) break
        cls <- substring(mn, nchar(prefix) + 1L)
        m <- tryCatch(get(mn, envir = tbl, inherits = FALSE), error = function(e) NULL)
        if (is.function(m)) add_method(cls, m, pkg)
      }
    }
    prefix <- paste0(generic_name, ".")
    ns_names <- ls(ns, all.names = TRUE)
    ns_names <- ns_names[startsWith(ns_names, prefix)]
    for (mn in sort(ns_names)) {
      if (length(found) >= max_methods) break
      cls <- substring(mn, nchar(prefix) + 1L)
      m <- tryCatch(get(mn, envir = ns, inherits = FALSE), error = function(e) NULL)
      if (is.function(m)) add_method(cls, m, pkg)
    }
  }

  found
}

# ---------------------------------------------------------------------------
# Layer 3: Runtime Promise & Sentinel Witnesses
# ---------------------------------------------------------------------------

safe_eval_probe <- function(expr, envir, timeout_sec = 0.5) {
  null_con <- file(nullfile(), open = "wt")
  sink(null_con, type = "output")
  sink(null_con, type = "message")
  on.exit({
    try(sink(type = "message"), silent = TRUE)
    try(sink(type = "output"), silent = TRUE)
    try(close(null_con), silent = TRUE)
    setTimeLimit(cpu = Inf, elapsed = Inf, transient = FALSE)
  }, add = TRUE)
  setTimeLimit(cpu = timeout_sec, elapsed = timeout_sec, transient = TRUE)
  tryCatch(
    suppressWarnings(suppressMessages(list(
      ok = TRUE,
      value = eval(expr, envir = envir),
      error = NULL
    ))),
    error = function(e) {
      msg <- paste(conditionMessage(e), collapse = "\n")
      list(ok = FALSE, value = NULL, error = msg)
    }
  )
}

dummy_value_for_formal <- function(formal_name, fn_name, all_formals, scratch_env,
                                   data_variant = c("logical", "numeric"),
                                   formula_str = "y ~ x",
                                   include_sentinel_col = TRUE) {
  data_variant <- match.arg(data_variant)
  sentinel_col <- if (identical(data_variant, "logical")) rep(TRUE, 4L) else rep(1, 4L)
  df <- data.frame(
    x = c(0, 0, 1, 1),
    y = c(1, 2, 5, 6),
    stringsAsFactors = FALSE
  )
  if (isTRUE(include_sentinel_col)) {
    df[[NSE_SENTINEL_SYMBOL]] <- sentinel_col
  }

  if (formal_name %in% c("data", "_data", ".data")) return(df)
  if (identical(formal_name, "formula")) return(stats::as.formula(formula_str))
  if (identical(formal_name, "frame")) {
    return(stats::model.frame(y ~ x, data = df))
  }
  if (formal_name %in% c("envir", "assign.env", "eval.env", "env", "where")) {
    return(scratch_env)
  }
  if (identical(formal_name, "test")) return(TRUE)
  if (identical(formal_name, "x")) {
    if (identical(fn_name, "delayedAssign") ||
        any(c("assign.env", "eval.env") %in% all_formals)) {
      return(".r_typeshed_tmp_binding")
    }
    if (any(c("subset", "select") %in% all_formals) ||
        identical(fn_name, "subset") || startsWith(fn_name, "subset.")) {
      return(df)
    }
  }
  1
}

OPTIONAL_NO_DEFAULT_FORMALS <- c(
  "subset", "weights", "offset", "na.action", "contrasts",
  "start", "etastart", "mustart", "env"
)

build_probe_call <- function(fn, fn_name, formals_list, target, target_expr,
                             scratch_env, include_data = FALSE,
                             data_variant = "logical", overrides = list(),
                             optional_formals = character(),
                             formula_str = "y ~ x",
                             include_sentinel_col = TRUE,
                             named_dot = NULL) {
  param_names <- names(formals_list) %||% character()
  call_args <- list()

  for (p in param_names) {
    if (identical(p, target)) next
    if (identical(p, "...")) next
    if (p %in% names(overrides)) {
      call_args[[p]] <- overrides[[p]]
      next
    }
    has_default <- !identical(formals_list[[p]], quote(expr = ))
    is_missing_opt <- !(p %in% c("formula", "data", "_data", ".data", "frame", "x")) &&
      ((p %in% optional_formals) || (p %in% OPTIONAL_NO_DEFAULT_FORMALS))
    if (p %in% c("assign.env", "eval.env")) {
      call_args[[p]] <- scratch_env
    } else if (include_data && p %in% c("data", "_data", ".data")) {
      call_args[[p]] <- dummy_value_for_formal(
        p, fn_name, param_names, scratch_env, data_variant = data_variant,
        formula_str = formula_str, include_sentinel_col = include_sentinel_col
      )
    } else if (!has_default && !is_missing_opt) {
      call_args[[p]] <- dummy_value_for_formal(
        p, fn_name, param_names, scratch_env, data_variant = data_variant,
        formula_str = formula_str, include_sentinel_col = include_sentinel_col
      )
    }
  }

  if (!is.null(target_expr)) {
    if (identical(target, "...")) {
      other_formals <- setdiff(param_names, "...")
      use_named <- if (!is.null(named_dot)) {
        isTRUE(named_dot)
      } else {
        length(other_formals) > 0L &&
          !(is.symbol(target_expr) && identical(as.character(target_expr), "..."))
      }
      if (use_named) {
        call_args[[".r_typeshed_dot"]] <- target_expr
      } else {
        call_args <- c(call_args, list(target_expr))
      }
    } else {
      if (is.primitive(fn) && length(call_args) == 0L) {
        call_args <- list(target_expr)
      } else {
        call_args[[target]] <- target_expr
      }
    }
  }

  as.call(c(list(fn), call_args))
}

result_contains_symbol <- function(obj, sym_name, depth = 0L) {
  if (depth > 8L || is.null(obj)) return(FALSE)
  if (inherits(obj, "quosure")) obj <- unclass(obj)
  if (is.symbol(obj)) return(identical(as.character(obj), sym_name))
  if (is.call(obj) || is.expression(obj) || is.pairlist(obj)) {
    for (i in seq_along(obj)) {
      elem <- obj[[i]]
      if (!missing(elem) && result_contains_symbol(elem, sym_name, depth + 1L)) {
        return(TRUE)
      }
    }
    return(FALSE)
  }
  if (is.list(obj) && !is.data.frame(obj)) {
    for (i in seq_along(obj)) {
      elem <- obj[[i]]
      if (!missing(elem) && result_contains_symbol(elem, sym_name, depth + 1L)) {
        return(TRUE)
      }
    }
    return(FALSE)
  }
  FALSE
}

probe_forwarding_mode <- function(fn, fn_name, formals_list, target) {
  scratch_env <- new.env(parent = baseenv())
  fwd_sym <- ".r_typeshed_fwd_arg"
  expr_a <- ".r_typeshed_fwd_a"
  expr_b <- ".r_typeshed_fwd_b"
  caller_expr <- call("+", as.name(expr_a), as.name(expr_b))

  if (identical(target, "...")) {
    wrapper <- function(...) {
      cl <- build_probe_call(fn, fn_name, formals_list, "...", as.name("..."), scratch_env)
      eval(cl)
    }
    probe_call <- call("wrapper", caller_expr)
  } else {
    wrapper <- function(.r_typeshed_fwd_arg) {
      cl <- build_probe_call(fn, fn_name, formals_list, target, as.name(fwd_sym), scratch_env)
      eval(cl)
    }
    probe_call <- call("wrapper", caller_expr)
  }

  env <- new.env(parent = baseenv())
  env$wrapper <- wrapper
  res <- safe_eval_probe(probe_call, env)
  if (isTRUE(res$ok)) {
    val <- res$value
    if (identical(target, "...")) {
      if (result_contains_symbol(val, "...")) return("call_site_literal")
      if (result_contains_symbol(val, expr_a) || result_contains_symbol(val, expr_b)) {
        return("caller_promise")
      }
    } else {
      if (result_contains_symbol(val, fwd_sym)) return("call_site_literal")
      if (result_contains_symbol(val, expr_a) || result_contains_symbol(val, expr_b)) {
        return("caller_promise")
      }
    }
    if (length(ls(scratch_env, all.names = TRUE)) > 0L) {
      scratch2 <- new.env(parent = baseenv())
      wrapper2 <- function(.r_typeshed_fwd_arg) {
        cl <- build_probe_call(fn, fn_name, formals_list, target, as.name(fwd_sym), scratch2)
        eval(cl)
        nms <- ls(scratch2, all.names = TRUE)
        if (length(nms) > 0L) get(nms[[1L]], envir = scratch2, inherits = FALSE) else NULL
      }
      env2 <- new.env(parent = baseenv())
      env2$wrapper2 <- wrapper2
      res2 <- safe_eval_probe(quote(wrapper2(1 + 1)), env2)
      if (isTRUE(res2$ok) && identical(res2$value, 2)) {
        return("caller_promise")
      }
    }
  }
  NA_character_
}

probe_formal_runtime <- function(fn, fn_name, formals_list, target,
                                 ast_formal = NULL, optional_formals = character()) {
  evidence <- list(
    delayed_assign_forced = NA,
    error_sentinel_forced = NA,
    error_sentinel_succeeded = NA,
    data_mask_unforced = FALSE,
    forwarding_mode = NA_character_,
    missing_argument_ok = NA,
    conditional_forcing = FALSE,
    runtime_status = "probed"
  )

  if (is_side_effect_blocked(fn_name)) {
    evidence$runtime_status <- "skipped_side_effect"
    return(evidence)
  }

  param_names <- names(formals_list) %||% character()

  # --- Witness 1: delayedAssign active-promise forcing probe ---
  scratch_env <- new.env(parent = baseenv())
  probe_env <- new.env(parent = baseenv())
  da_state <- new.env(parent = emptyenv())
  da_state$forced <- FALSE
  delayedAssign(
    NSE_SENTINEL_SYMBOL,
    { da_state$forced <- TRUE; 1 },
    eval.env = environment(),
    assign.env = probe_env
  )
  call_da <- build_probe_call(
    fn, fn_name, formals_list, target, as.name(NSE_SENTINEL_SYMBOL),
    scratch_env, optional_formals = optional_formals
  )
  safe_eval_probe(call_da, probe_env)
  evidence$delayed_assign_forced <- isTRUE(da_state$forced)

  # --- Witness 2: stopping sentinel (both delayedAssign symbol and stop() call) ---
  scratch_env2 <- new.env(parent = baseenv())
  probe_env2 <- new.env(parent = baseenv())
  stop_state <- new.env(parent = emptyenv())
  stop_state$forced <- FALSE
  delayedAssign(
    NSE_SENTINEL_SYMBOL,
    { stop_state$forced <- TRUE; stop(NSE_ERROR_TAG, call. = FALSE) },
    eval.env = environment(),
    assign.env = probe_env2
  )
  call_stop_sym <- build_probe_call(
    fn, fn_name, formals_list, target, as.name(NSE_SENTINEL_SYMBOL),
    scratch_env2, optional_formals = optional_formals
  )
  res_stop_sym <- safe_eval_probe(call_stop_sym, probe_env2)

  sym_errored_with_tag <- !isTRUE(res_stop_sym$ok) &&
    identical(res_stop_sym$error, NSE_ERROR_TAG)
  sym_succeeded_unforced <- isTRUE(res_stop_sym$ok) && !isTRUE(stop_state$forced)

  scratch_env3 <- new.env(parent = baseenv())
  probe_env3 <- new.env(parent = baseenv())
  stop_expr <- call("stop", NSE_ERROR_TAG, call. = FALSE)
  call_stop_expr <- build_probe_call(
    fn, fn_name, formals_list, target, stop_expr,
    scratch_env3, optional_formals = optional_formals
  )
  res_stop_expr <- safe_eval_probe(call_stop_expr, probe_env3)
  expr_errored_with_tag <- !isTRUE(res_stop_expr$ok) &&
    identical(res_stop_expr$error, NSE_ERROR_TAG)
  expr_succeeded_unforced <- isTRUE(res_stop_expr$ok)

  evidence$error_sentinel_forced <- isTRUE(stop_state$forced) || sym_errored_with_tag || expr_errored_with_tag
  evidence$error_sentinel_succeeded <- sym_succeeded_unforced || expr_succeeded_unforced

  # --- Witness 3: differential data-mask probe ---
  has_data_formal <- any(c("data", "_data", ".data") %in% param_names) ||
    (identical(fn_name, "subset") || startsWith(fn_name, "subset.") ||
     identical(fn_name, "with") || startsWith(fn_name, "with.") ||
     identical(fn_name, "within") || startsWith(fn_name, "within.") ||
     identical(fn_name, "transform") || startsWith(fn_name, "transform."))

  if (has_data_formal && !(target %in% c("data", "_data", ".data", "x"))) {
    probe_profiles <- list(list(formula_str = "y ~ x", overrides = list()))
    if ("formula" %in% param_names && !identical(target, "formula")) {
      probe_profiles[[length(probe_profiles) + 1L]] <- list(
        formula_str = "~ x + y", overrides = list()
      )
      if ("start" %in% param_names) {
        probe_profiles[[length(probe_profiles) + 1L]] <- list(
          formula_str = "y ~ a * x", overrides = list(start = list(a = 1))
        )
      }
    }
    # For `...` on `.data`-first functions (e.g. dplyr::filter / dplyr::mutate),
    # try both named (.r_typeshed_dot = sentinel) and unnamed (sentinel) dots.
    # Only allow unnamed dots when no optional non-dot formal precedes `...`
    # that could steal a positional argument (like lm's `subset`).
    can_try_unnamed_dot <- identical(target, "...") && {
      dots_idx <- match("...", param_names)
      pre_dots <- if (!is.na(dots_idx) && dots_idx > 1L) param_names[seq_len(dots_idx - 1L)] else character()
      all(pre_dots %in% c(".data", "_data", "data"))
    }
    dot_modes <- if (can_try_unnamed_dot) c(TRUE, FALSE) else TRUE

    found_mask <- FALSE
    for (prof in probe_profiles) {
      for (variant in c("logical", "numeric")) {
        for (use_named_dot in dot_modes) {
          scratch_dm <- new.env(parent = baseenv())
          probe_dm <- new.env(parent = baseenv())
          dm_state <- new.env(parent = emptyenv())
          dm_state$forced <- FALSE
          delayedAssign(
            NSE_SENTINEL_SYMBOL,
            { dm_state$forced <- TRUE; stop(NSE_ERROR_TAG, call. = FALSE) },
            eval.env = environment(),
            assign.env = probe_dm
          )
          call_dm <- build_probe_call(
            fn, fn_name, formals_list, target, as.name(NSE_SENTINEL_SYMBOL),
            scratch_dm, include_data = TRUE, data_variant = variant,
            overrides = prof$overrides, optional_formals = optional_formals,
            formula_str = prof$formula_str, include_sentinel_col = TRUE,
            named_dot = use_named_dot
          )
          res_dm <- safe_eval_probe(call_dm, probe_dm)
          if (isTRUE(res_dm$ok) && !isTRUE(dm_state$forced)) {
            # Differential control: repeat without the sentinel column in data.
            scratch_ctrl <- new.env(parent = baseenv())
            probe_ctrl <- new.env(parent = baseenv())
            ctrl_state <- new.env(parent = emptyenv())
            ctrl_state$forced <- FALSE
            delayedAssign(
              NSE_SENTINEL_SYMBOL,
              { ctrl_state$forced <- TRUE; stop(NSE_ERROR_TAG, call. = FALSE) },
              eval.env = environment(),
              assign.env = probe_ctrl
            )
            call_ctrl <- build_probe_call(
              fn, fn_name, formals_list, target, as.name(NSE_SENTINEL_SYMBOL),
              scratch_ctrl, include_data = TRUE, data_variant = variant,
              overrides = prof$overrides, optional_formals = optional_formals,
              formula_str = prof$formula_str, include_sentinel_col = FALSE,
              named_dot = use_named_dot
            )
            res_ctrl <- safe_eval_probe(call_ctrl, probe_ctrl)
            if (isTRUE(ctrl_state$forced) || !isTRUE(res_ctrl$ok)) {
              evidence$data_mask_unforced <- TRUE
              found_mask <- TRUE
              break
            }
          }
        }
        if (found_mask) break
      }
      if (found_mask) break
    }
  }

  # --- Witness 4: forwarding wrapper (quoted_expression vs captures_promise) ---
  if (!isTRUE(evidence$delayed_assign_forced) && !isTRUE(evidence$error_sentinel_forced)) {
    evidence$forwarding_mode <- probe_forwarding_mode(fn, fn_name, formals_list, target)
  }

  # --- Witness 5: missing-argument probe ---
  # Positive evidence requires the omitted call to succeed; missing() in AST is
  # recorded separately as ast_missing_check so required-arg guards like
  # `if (missing(x)) stop(...)` are not falsely marked missing_argument_ok.
  if (!identical(target, "...")) {
    scratch_miss <- new.env(parent = baseenv())
    probe_miss <- new.env(parent = baseenv())
    call_miss <- build_probe_call(
      fn, fn_name, formals_list, target, NULL, scratch_miss,
      include_data = has_data_formal, optional_formals = optional_formals
    )
    res_miss <- safe_eval_probe(call_miss, probe_miss)
    evidence$missing_argument_ok <- isTRUE(res_miss$ok)
  }

  # --- Witness 6: conditional-forcing probe ---
  control_candidates <- intersect(c("test", "cond", "condition"), param_names)
  control_candidates <- setdiff(control_candidates, target)
  if (!length(control_candidates) && isTRUE(ast_formal$ast_conditional_only)) {
    for (p in setdiff(param_names, c(target, "..."))) {
      if (!identical(formals_list[[p]], quote(expr = ))) {
        d <- formals_list[[p]]
        if (is.logical(d) && length(d) == 1L && !is.na(d)) {
          control_candidates <- c(control_candidates, p)
        }
      }
    }
  }
  if (length(control_candidates) > 0L) {
    ctrl <- control_candidates[[1L]]
    forced_outcomes <- logical()
    for (ctrl_val in c(TRUE, FALSE)) {
      scratch_c <- new.env(parent = baseenv())
      probe_c <- new.env(parent = baseenv())
      c_state <- new.env(parent = emptyenv())
      c_state$forced <- FALSE
      delayedAssign(
        NSE_SENTINEL_SYMBOL,
        { c_state$forced <- TRUE; 1 },
        eval.env = environment(),
        assign.env = probe_c
      )
      call_c <- build_probe_call(
        fn, fn_name, formals_list, target, as.name(NSE_SENTINEL_SYMBOL),
        scratch_c, overrides = setNames(list(ctrl_val), ctrl),
        optional_formals = optional_formals
      )
      safe_eval_probe(call_c, probe_c)
      forced_outcomes <- c(forced_outcomes, isTRUE(c_state$forced))
    }
    if (any(forced_outcomes) && !all(forced_outcomes)) {
      evidence$conditional_forcing <- TRUE
      evidence$delayed_assign_forced <- TRUE
    }
  }

  evidence
}

# ---------------------------------------------------------------------------
# Layer 4: Classification Engine
# ---------------------------------------------------------------------------

classify_formal <- function(formal_name, ast_fn, ast_formal, runtime,
                            s3_method_classes = NULL) {
  ev <- list(
    delayed_assign_forced = runtime$delayed_assign_forced,
    error_sentinel_forced = runtime$error_sentinel_forced,
    error_sentinel_succeeded = runtime$error_sentinel_succeeded,
    data_mask_unforced = isTRUE(runtime$data_mask_unforced),
    forwarding_mode = runtime$forwarding_mode,
    ast_substitute = isTRUE(ast_formal$ast_substitute),
    ast_substitute_label_only = isTRUE(ast_formal$ast_substitute_label_only),
    ast_match_call = isTRUE(ast_fn$ast_match_call),
    ast_match_call_targeted = isTRUE(ast_formal$ast_match_call_targeted),
    ast_sys_call = isTRUE(ast_fn$ast_sys_call),
    ast_missing_check = isTRUE(ast_formal$ast_missing_check),
    missing_argument_ok = runtime$missing_argument_ok,
    conditional_forcing = isTRUE(runtime$conditional_forcing) || isTRUE(ast_formal$ast_conditional_only),
    dots_forwarding = isTRUE(ast_formal$ast_dots_forwarded),
    s3_method_evidence = if (length(s3_method_classes)) as.list(names(s3_method_classes)) else list(),
    delegate_evidence = list(),
    runtime_status = runtime$runtime_status
  )

  # 1. Propagate S3 method NSE capture evidence onto the generic
  if (length(s3_method_classes) > 0L) {
    vals <- unlist(s3_method_classes, use.names = FALSE)
    if ("quoted_expression" %in% vals) {
      return(list(classification = "quoted_expression", evidence = ev))
    }
    if ("captures_promise" %in% vals) {
      return(list(classification = "captures_promise", evidence = ev))
    }
  }

  forced <- isTRUE(runtime$delayed_assign_forced) || isTRUE(runtime$error_sentinel_forced)
  unforced_ok <- !forced && isTRUE(runtime$error_sentinel_succeeded)

  # 2. Label-only substitute() / match.call() exclusion:
  #    deparse(substitute(x)) where x is forced normally is normal; when x is
  #    not forced and substitute(x) is label-only, do not emit captures_promise.
  if (isTRUE(ast_formal$ast_substitute_label_only) && !isTRUE(runtime$data_mask_unforced)) {
    if (forced) return(list(classification = "normal", evidence = ev))
    return(list(classification = "unknown", evidence = ev))
  }
  if (isTRUE(ast_fn$ast_match_call_label_only) && forced && !isTRUE(runtime$data_mask_unforced)) {
    return(list(classification = "normal", evidence = ev))
  }

  # 3. Differential runtime data-mask proof (handles base substitute/model.frame
  #    and tidyverse/rlang helpers like dplyr::filter / dplyr::mutate).
  if (isTRUE(runtime$data_mask_unforced)) {
    return(list(classification = "captures_promise", evidence = ev))
  }

  # 4. Unforced + forwarding witness distinguishes quoted_expression vs captures_promise
  if (unforced_ok && identical(runtime$forwarding_mode, "call_site_literal")) {
    return(list(classification = "quoted_expression", evidence = ev))
  }
  if (unforced_ok && identical(runtime$forwarding_mode, "caller_promise")) {
    return(list(classification = "captures_promise", evidence = ev))
  }

  # 5. Direct sys.call() capture-all (e.g. base::alist)
  if (isTRUE(ast_fn$ast_sys_call_capture_all) && !forced) {
    return(list(classification = "quoted_expression", evidence = ev))
  }

  # 6. Non-label substitute() or targeted match.call() without forcing
  if (!forced && (isTRUE(ast_formal$ast_substitute_non_label) ||
                  isTRUE(ast_formal$ast_dots_captured) ||
                  (isTRUE(ast_formal$ast_match_call_targeted) && isTRUE(ast_fn$ast_match_call_eval)))) {
    return(list(classification = "captures_promise", evidence = ev))
  }

  # 7. Conditional forcing without capture is still normal evaluation
  if (isTRUE(runtime$conditional_forcing) && !isTRUE(ast_formal$ast_substitute_non_label) &&
      !isTRUE(ast_formal$ast_match_call_targeted) && !isTRUE(runtime$data_mask_unforced)) {
    return(list(classification = "normal", evidence = ev))
  }

  # 8. Runtime observed forcing -> normal
  if (forced) {
    return(list(classification = "normal", evidence = ev))
  }

  # 9. Runtime probe skipped/crashed or errored before reaching this formal:
  #    fall back to AST evidence when decisive, else unknown.
  if (identical(runtime$runtime_status, "skipped_side_effect")) {
    if (isTRUE(ast_formal$ast_substitute_non_label) || isTRUE(ast_formal$ast_dots_captured)) {
      return(list(classification = "captures_promise", evidence = ev))
    }
    if (isTRUE(ast_formal$ast_direct_eval) && !isTRUE(ast_formal$ast_substitute) &&
        !isTRUE(ast_formal$ast_match_call_targeted)) {
      return(list(classification = "normal", evidence = ev))
    }
    return(list(classification = "unknown", evidence = ev))
  }

  if (isTRUE(ast_formal$ast_direct_eval) && !isTRUE(ast_formal$ast_substitute) &&
      !isTRUE(ast_formal$ast_match_call_targeted) && !isTRUE(ast_fn$ast_sys_call_capture_all)) {
    return(list(classification = "normal", evidence = ev))
  }

  if (identical(formal_name, "...") && isTRUE(ast_formal$ast_dots_forwarded) &&
      !isTRUE(ast_formal$ast_dots_captured) && !isTRUE(ast_fn$ast_match_call) &&
      !isTRUE(ast_fn$ast_sys_call)) {
    return(list(classification = "normal", evidence = ev))
  }

  list(classification = "unknown", evidence = ev)
}

# ---------------------------------------------------------------------------
# Function-level Probing (including S3 Dispatch and match.call Delegation)
# ---------------------------------------------------------------------------

probe_function <- function(fn, fn_name, source_package, inspect_s3 = TRUE,
                           inspect_delegates = TRUE) {
  f_list <- get_fn_formals(fn)
  params <- names(f_list) %||% character()
  ast_fn <- analyze_body_nse(fn, params)

  s3_methods_out <- list()
  s3_by_formal <- list()
  s3_all_extra_formals <- list()

  if (inspect_s3 && !is.null(ast_fn$s3_generic)) {
    methods_found <- discover_s3_methods(ast_fn$s3_generic, source_package)
    for (m_key in names(methods_found)) {
      m_info <- methods_found[[m_key]]
      m_res <- probe_function(
        m_info$fn, m_info$name, m_info$source_package,
        inspect_s3 = FALSE, inspect_delegates = FALSE
      )
      s3_methods_out[[m_key]] <- list(
        class = m_info$class,
        source_package = m_info$source_package,
        formals = m_res$formals
      )
      for (mp in names(m_res$formals)) {
        cls_val <- m_res$formals[[mp]]$classification
        if (cls_val %in% c("captures_promise", "quoted_expression")) {
          if (is.null(s3_by_formal[[mp]])) s3_by_formal[[mp]] <- character()
          s3_by_formal[[mp]][[m_key]] <- cls_val
        }
        if (!(mp %in% params) && identical(mp, "formula")) {
          if (is.null(s3_all_extra_formals[[mp]])) s3_all_extra_formals[[mp]] <- character()
          s3_all_extra_formals[[mp]][[m_key]] <- cls_val
        }
      }
    }
  }

  # Follow match.call() call-head delegations (e.g. stats::aov -> stats::lm)
  delegates_out <- list()
  delegate_by_formal <- list()
  if (inspect_delegates && "..." %in% params && isTRUE(ast_fn$ast_match_call_eval) &&
      length(ast_fn$ast_match_call_delegates) > 0L) {
    for (del in ast_fn$ast_match_call_delegates) {
      del_pkg <- del$pkg %||% source_package
      del_obj <- tryCatch(getExportedValue(del_pkg, del$fn), error = function(e) {
        tryCatch(get(del$fn, envir = asNamespace(del_pkg), inherits = FALSE), error = function(e2) NULL)
      })
      if (!is.function(del_obj)) next
      del_key <- paste0(del_pkg, "::", del$fn)
      del_res <- probe_function(
        del_obj, del$fn, del_pkg, inspect_s3 = FALSE, inspect_delegates = FALSE
      )
      delegates_out[[del_key]] <- list(
        source_package = del_pkg,
        formals = del_res$formals
      )
      for (dp in setdiff(names(del_res$formals), params)) {
        cls_val <- del_res$formals[[dp]]$classification
        if (cls_val %in% c("captures_promise", "quoted_expression")) {
          if (is.null(delegate_by_formal[[dp]])) delegate_by_formal[[dp]] <- character()
          delegate_by_formal[[dp]][[del_key]] <- cls_val
        }
      }
    }
  }

  optional_formals <- params[vapply(params, function(p) isTRUE(ast_fn$formals[[p]]$ast_missing_check), logical(1))]
  formals_out <- list()
  for (p in params) {
    ast_p <- ast_fn$formals[[p]]
    rt_p <- probe_formal_runtime(fn, fn_name, f_list, p, ast_formal = ast_p,
                                 optional_formals = optional_formals)
    s3_ev <- s3_by_formal[[p]]
    formals_out[[p]] <- classify_formal(p, ast_fn, ast_p, rt_p, s3_method_classes = s3_ev)
  }

  # Surface S3-only or delegated formals forwarded through `...` without
  # fabricating generic probe outcomes: leave generic witness fields NA where
  # no generic probe ran, and point to the contributing S3 methods or
  # match.call() delegates (whose full evidence lives in `s3_methods` /
  # `match_call_delegates`).
  make_forwarded_formal_entry <- function(cls_val, contributors, status, is_delegate = FALSE) {
    list(
      classification = cls_val,
      evidence = list(
        delayed_assign_forced = NA,
        error_sentinel_forced = NA,
        error_sentinel_succeeded = NA,
        data_mask_unforced = NA,
        forwarding_mode = NA_character_,
        ast_substitute = FALSE,
        ast_substitute_label_only = FALSE,
        ast_match_call = isTRUE(ast_fn$ast_match_call),
        ast_match_call_targeted = FALSE,
        ast_sys_call = isTRUE(ast_fn$ast_sys_call),
        ast_missing_check = FALSE,
        missing_argument_ok = NA,
        conditional_forcing = FALSE,
        dots_forwarding = TRUE,
        s3_method_evidence = if (!is_delegate) as.list(names(contributors)) else list(),
        delegate_evidence = if (is_delegate) as.list(names(contributors)) else list(),
        runtime_status = status
      )
    )
  }

  if ("..." %in% params) {
    for (ep in setdiff(names(s3_by_formal), params)) {
      vals <- unlist(s3_by_formal[[ep]], use.names = FALSE)
      cls_val <- if ("quoted_expression" %in% vals) "quoted_expression" else "captures_promise"
      formals_out[[ep]] <- make_forwarded_formal_entry(
        cls_val, s3_by_formal[[ep]], "via_s3_method", is_delegate = FALSE
      )
    }
    for (ep in setdiff(names(s3_all_extra_formals), names(formals_out))) {
      vals <- unlist(s3_all_extra_formals[[ep]], use.names = FALSE)
      cls_val <- if ("quoted_expression" %in% vals) "quoted_expression"
                 else if ("captures_promise" %in% vals) "captures_promise"
                 else if ("normal" %in% vals) "normal"
                 else "unknown"
      formals_out[[ep]] <- make_forwarded_formal_entry(
        cls_val, s3_all_extra_formals[[ep]], "via_s3_method", is_delegate = FALSE
      )
    }
    for (dp in setdiff(names(delegate_by_formal), names(formals_out))) {
      vals <- unlist(delegate_by_formal[[dp]], use.names = FALSE)
      cls_val <- if ("quoted_expression" %in% vals) "quoted_expression" else "captures_promise"
      formals_out[[dp]] <- make_forwarded_formal_entry(
        cls_val, delegate_by_formal[[dp]], "via_match_call_delegate", is_delegate = TRUE
      )
    }
  }

  out <- list(
    source_package = source_package,
    is_primitive = is.primitive(fn),
    s3_generic = !is.null(ast_fn$s3_generic),
    s3_methods_inspected = as.list(names(s3_methods_out)),
    formals = formals_out
  )
  if (length(s3_methods_out) > 0L) {
    out$s3_methods <- s3_methods_out
  }
  if (length(delegates_out) > 0L) {
    out$match_call_delegates <- delegates_out
  }
  out
}

# ---------------------------------------------------------------------------
# Disposable Worker Subprocess Isolation (Crash & Timeout Containment)
# ---------------------------------------------------------------------------

make_crashed_function_report <- function(fn, source_package) {
  f_list <- get_fn_formals(fn)
  params <- names(f_list) %||% character()
  formals_out <- setNames(lapply(params, function(...) {
    list(
      classification = "unknown",
      evidence = list(
        delayed_assign_forced = NA,
        error_sentinel_forced = NA,
        error_sentinel_succeeded = NA,
        data_mask_unforced = NA,
        forwarding_mode = NA_character_,
        ast_substitute = FALSE,
        ast_substitute_label_only = FALSE,
        ast_match_call = FALSE,
        ast_match_call_targeted = FALSE,
        ast_sys_call = FALSE,
        ast_missing_check = FALSE,
        missing_argument_ok = NA,
        conditional_forcing = FALSE,
        dots_forwarding = FALSE,
        s3_method_evidence = list(),
        delegate_evidence = list(),
        runtime_status = "crashed_or_timed_out"
      )
    )
  }), params)
  list(
    source_package = source_package,
    is_primitive = is.primitive(fn),
    s3_generic = FALSE,
    s3_methods_inspected = list(),
    formals = formals_out
  )
}

run_worker_batch <- function(script_path, package, fn_names, include_standard,
                             timeout_sec = 30L) {
  in_file <- tempfile("nse-worker-in-", fileext = ".rds")
  out_file <- tempfile("nse-worker-out-", fileext = ".rds")
  on.exit(unlink(c(in_file, out_file)), add = TRUE)
  saveRDS(list(
    package = package,
    functions = fn_names,
    include_standard = include_standard
  ), in_file)

  rscript <- file.path(R.home("bin"), "Rscript")
  env_vars <- c("EDITOR=true", "VISUAL=true", "PAGER=cat", "R_INTERACTIVE=false")
  status <- suppressWarnings(system2(
    rscript,
    c("--vanilla", shQuote(script_path), "--worker", shQuote(in_file), shQuote(out_file)),
    stdout = FALSE,
    stderr = FALSE,
    env = env_vars,
    timeout = timeout_sec
  ))
  if (identical(status, 0L) && file.exists(out_file)) {
    return(list(ok = TRUE, data = readRDS(out_file)))
  }
  list(ok = FALSE, data = NULL)
}

probe_functions_isolated <- function(script_path, package, fn_names,
                                     include_standard, chunk_size = 40L,
                                     timeout_sec = 30L) {
  results <- list()
  probe_slice <- function(slice) {
    if (!length(slice)) return(invisible())
    res <- run_worker_batch(
      script_path, package, slice, include_standard,
      timeout_sec = if (length(slice) == 1L) 10L else timeout_sec
    )
    if (isTRUE(res$ok)) {
      for (nm in names(res$data)) results[[nm]] <<- res$data[[nm]]
      return(invisible())
    }
    if (length(slice) == 1L) {
      nm <- slice[[1L]]
      resolved <- resolve_package_function(nm, package, include_standard = include_standard)
      if (!is.null(resolved)) {
        results[[nm]] <<- make_crashed_function_report(resolved$fn, resolved$source_package)
      }
      return(invisible())
    }
    mid <- length(slice) %/% 2L
    probe_slice(slice[seq_len(mid)])
    probe_slice(slice[seq.int(mid + 1L, length(slice))])
  }

  idx <- seq_along(fn_names)
  chunks <- split(fn_names, ceiling(idx / chunk_size))
  for (ch in chunks) {
    probe_slice(ch)
  }
  results
}

# ---------------------------------------------------------------------------
# Stub Comparison & Provenance Report
# ---------------------------------------------------------------------------

project_stub_eval <- function(stub_eval_mode) {
  if (is.null(stub_eval_mode) || identical(stub_eval_mode, "normal")) return("normal")
  if (identical(stub_eval_mode, "quoted_expression")) return("quoted_expression")
  if (stub_eval_mode %in% c("captures_promise", "data_mask", "tidy_select", "quoted_symbol")) {
    return("captures_promise")
  }
  "unknown"
}

is_documented_formula_exception <- function(formal_name, stub_mode, observed) {
  identical(formal_name, "formula") &&
    identical(stub_mode, "quoted_expression") &&
    identical(observed, "normal")
}

resolve_stub_path <- function(package, repo_root, explicit_stub = NULL) {
  if (!is.null(explicit_stub) && nzchar(explicit_stub)) {
    return(normalizePath(explicit_stub, mustWork = TRUE))
  }
  stubs_dir <- file.path(repo_root, "stubs")
  if (!dir.exists(stubs_dir)) return(NULL)
  direct <- file.path(stubs_dir, package, paste0(package, ".json"))
  if (file.exists(direct)) return(normalizePath(direct, mustWork = TRUE))
  candidates <- list.files(stubs_dir, pattern = "[.]json$", recursive = TRUE, full.names = TRUE)
  matches <- candidates[tolower(basename(candidates)) == tolower(paste0(package, ".json"))]
  if (length(matches) == 1L) return(normalizePath(matches[[1L]], mustWork = TRUE))
  NULL
}

fn_source_package <- function(fn, fallback_pkg) {
  if (!is.function(fn)) return(fallback_pkg)
  env <- environment(fn)
  if (is.null(env)) return(fallback_pkg)
  ename <- environmentName(env)
  if (!nzchar(ename) || identical(ename, "R_GlobalEnv") || identical(ename, "R_EmptyEnv")) {
    return(fallback_pkg)
  }
  sub("^namespace:", "", ename)
}

resolve_package_function <- function(name, package, include_standard = TRUE) {
  pkgs <- if (identical(package, "base") && include_standard) STANDARD_PACKAGES else package
  for (pkg in pkgs) {
    if (!requireNamespace(pkg, quietly = TRUE)) next
    # Prefer getExportedValue() so re-exports (e.g. dplyr::quo) resolve cleanly.
    obj <- tryCatch(getExportedValue(pkg, name), error = function(e) NULL)
    if (is.function(obj)) {
      return(list(fn = obj, source_package = fn_source_package(obj, pkg)))
    }
    ns <- asNamespace(pkg)
    if (exists(name, envir = ns, inherits = FALSE)) {
      obj2 <- get(name, envir = ns, inherits = FALSE)
      if (is.function(obj2)) {
        return(list(fn = obj2, source_package = fn_source_package(obj2, pkg)))
      }
    }
  }
  NULL
}

generate_nse_report <- function(package, repo_root, functions = NULL,
                                stub_path = NULL, stub_only = FALSE,
                                include_standard = TRUE, isolate = TRUE,
                                script_path = NULL) {
  if (!requireNamespace(package, quietly = TRUE)) {
    stop(sprintf("package '%s' is not installed", package), call. = FALSE)
  }

  resolved_stub <- resolve_stub_path(package, repo_root, explicit_stub = stub_path)
  stub_doc <- if (!is.null(resolved_stub) && file.exists(resolved_stub)) {
    jsonlite::read_json(resolved_stub, simplifyVector = FALSE)
  } else {
    NULL
  }

  target_names <- if (!is.null(functions) && length(functions) > 0L) {
    unique(functions)
  } else if (isTRUE(stub_only) && !is.null(stub_doc)) {
    sort(names(stub_doc$functions %||% list()))
  } else {
    exports <- getNamespaceExports(package)
    exported_fns <- exports[vapply(exports, function(nm) {
      obj <- tryCatch(getExportedValue(package, nm), error = function(e) NULL)
      is.function(obj)
    }, logical(1))]
    if (identical(package, "base") && include_standard && !is.null(stub_doc)) {
      sort(unique(c(exported_fns, names(stub_doc$functions %||% list()))))
    } else {
      sort(unique(exported_fns))
    }
  }

  worker_script <- script_path %||% file.path(repo_root, "scripts", "gen_nse_observed.R")
  if (isTRUE(isolate) && file.exists(worker_script)) {
    fn_reports <- probe_functions_isolated(
      worker_script, package, target_names, include_standard = include_standard
    )
  } else {
    fn_reports <- list()
    for (nm in target_names) {
      resolved <- resolve_package_function(nm, package, include_standard = include_standard)
      if (is.null(resolved)) next
      fn_reports[[nm]] <- probe_function(resolved$fn, nm, resolved$source_package)
    }
  }

  source_pkgs_used <- character()
  counts <- list(normal = 0L, captures_promise = 0L, quoted_expression = 0L, unknown = 0L)
  for (nm in names(fn_reports)) {
    rep <- fn_reports[[nm]]
    source_pkgs_used <- unique(c(source_pkgs_used, rep$source_package))
    for (p in names(rep$formals)) {
      cls <- rep$formals[[p]]$classification
      if (cls %in% names(counts)) counts[[cls]] <- counts[[cls]] + 1L
    }
  }

  # Compare against stub eval entries
  disagreements <- list()
  documented_exceptions <- list()
  unannotated_candidates <- list()
  curated_eval_total <- 0L
  curated_eval_agreed <- 0L
  curated_fn_formals_total <- 0L
  curated_fn_formals_agreed <- 0L
  all_stub_formals_total <- 0L
  all_stub_formals_agreed <- 0L

  if (!is.null(stub_doc) && length(stub_doc$functions) > 0L) {
    for (nm in intersect(names(fn_reports), names(stub_doc$functions))) {
      stub_fn <- stub_doc$functions[[nm]]
      stub_eval <- stub_fn$eval %||% list()
      has_curated_eval <- length(stub_eval) > 0L
      rep_formals <- fn_reports[[nm]]$formals

      for (p in names(stub_eval)) {
        curated_eval_total <- curated_eval_total + 1L
        curated_fn_formals_total <- curated_fn_formals_total + 1L
        all_stub_formals_total <- all_stub_formals_total + 1L

        stub_mode <- stub_eval[[p]]
        projected <- project_stub_eval(stub_mode)
        observed <- if (!is.null(rep_formals[[p]])) rep_formals[[p]]$classification else "missing_formal"

        if (identical(observed, projected)) {
          curated_eval_agreed <- curated_eval_agreed + 1L
          curated_fn_formals_agreed <- curated_fn_formals_agreed + 1L
          all_stub_formals_agreed <- all_stub_formals_agreed + 1L
        } else if (is_documented_formula_exception(p, stub_mode, observed)) {
          documented_exceptions[[length(documented_exceptions) + 1L]] <- list(
            "function" = nm,
            formal = p,
            stub_eval = stub_mode,
            observed = observed,
            reason = "GNU R forces `formula` as a normal argument; `y ~ x` is quoted by the `~` primitive"
          )
        } else {
          disagreements[[length(disagreements) + 1L]] <- list(
            "function" = nm,
            formal = p,
            stub_eval = stub_mode,
            stub_projected = projected,
            observed = observed,
            reason = sprintf("observed %s vs stub %s (projected %s)", observed, stub_mode, projected)
          )
        }
      }

      for (p in setdiff(names(rep_formals), names(stub_eval))) {
        observed <- rep_formals[[p]]$classification
        all_stub_formals_total <- all_stub_formals_total + 1L
        if (has_curated_eval) curated_fn_formals_total <- curated_fn_formals_total + 1L

        if (identical(observed, "normal")) {
          all_stub_formals_agreed <- all_stub_formals_agreed + 1L
          if (has_curated_eval) curated_fn_formals_agreed <- curated_fn_formals_agreed + 1L
        } else if (observed %in% c("captures_promise", "quoted_expression")) {
          unannotated_candidates[[length(unannotated_candidates) + 1L]] <- list(
            "function" = nm,
            formal = p,
            observed = observed,
            reason = sprintf("stub omits eval (implicitly normal); runtime/AST observed %s", observed)
          )
        }
      }
    }
  }

  non_exception_total <- curated_eval_total - length(documented_exceptions)
  stub_comparison <- list(
    curated_eval_entries = curated_eval_total,
    curated_eval_agreed = curated_eval_agreed,
    curated_eval_agreement_rate = if (curated_eval_total > 0L) round(curated_eval_agreed / curated_eval_total, 4) else NULL,
    documented_exceptions_count = length(documented_exceptions),
    curated_eval_agreement_excluding_exceptions = if (non_exception_total > 0L) round(curated_eval_agreed / non_exception_total, 4) else NULL,
    curated_fn_formals = curated_fn_formals_total,
    curated_fn_formals_agreed = curated_fn_formals_agreed,
    curated_fn_formals_agreement_rate = if (curated_fn_formals_total > 0L) round(curated_fn_formals_agreed / curated_fn_formals_total, 4) else NULL,
    all_stub_formals = all_stub_formals_total,
    all_stub_formals_agreed = all_stub_formals_agreed,
    all_stub_formals_agreement_rate = if (all_stub_formals_total > 0L) round(all_stub_formals_agreed / all_stub_formals_total, 4) else NULL,
    disagreements_count = length(disagreements),
    unannotated_candidates_count = length(unannotated_candidates)
  )

  list(
    schema_version = "1",
    generator = "gen_nse_observed.R",
    provenance = list(
      package = package,
      package_version = as.character(utils::packageVersion(package)),
      r_version = R.version.string,
      source_packages = as.list(sort(source_pkgs_used)),
      stub_path = if (!is.null(resolved_stub)) resolved_stub else NULL,
      probe_inputs = list(
        sentinel_symbol = NSE_SENTINEL_SYMBOL,
        error_tag = NSE_ERROR_TAG,
        data_mask_columns = list("x", "y", NSE_SENTINEL_SYMBOL),
        dispatch_classes = list("data.frame", "formula", "default", "list", "matrix"),
        conditional_controls = list(TRUE, FALSE)
      )
    ),
    summary = list(
      functions_probed = length(fn_reports),
      formals_classified = sum(unlist(counts)),
      counts = counts,
      stub_comparison = stub_comparison
    ),
    functions = fn_reports,
    documented_exceptions = documented_exceptions,
    disagreements = disagreements,
    unannotated_candidates = unannotated_candidates
  )
}

# ---------------------------------------------------------------------------
# Safety Guard & CLI
# ---------------------------------------------------------------------------

collapse_dot_segments <- function(path) {
  is_abs <- startsWith(path, "/")
  parts <- strsplit(path, "/", fixed = TRUE)[[1L]]
  stack <- character()
  for (part in parts) {
    if (!nzchar(part) || identical(part, ".")) next
    if (identical(part, "..")) {
      if (length(stack) > 0L) stack <- stack[-length(stack)]
    } else {
      stack <- c(stack, part)
    }
  }
  joined <- paste(stack, collapse = "/")
  if (is_abs) paste0("/", joined) else joined
}

canonicalize_path <- function(path, max_hops = 20L) {
  # Expand relative paths against getwd(), resolve both existing and dangling
  # symlinks via Sys.readlink() + nearest existing ancestor, and collapse `.` /
  # `..` segments so paths like `new/../stubs/report.json` cannot bypass the
  # stubs/ guard before dir.create().
  cur <- path.expand(path)
  if (!grepl("^(/|[A-Za-z]:[/\\\\])", cur)) {
    cur <- file.path(getwd(), cur)
  }
  cur <- collapse_dot_segments(gsub("\\\\", "/", cur))
  for (hop in seq_len(max_hops)) {
    link_target <- tryCatch(Sys.readlink(cur), error = function(e) "")
    if (length(link_target) == 1L && !is.na(link_target) && nzchar(link_target)) {
      if (!grepl("^(/|[A-Za-z]:[/\\\\])", link_target)) {
        link_target <- file.path(dirname(cur), link_target)
      }
      cur <- collapse_dot_segments(gsub("\\\\", "/", link_target))
      next
    }
    break
  }
  suffix <- character()
  while (!file.exists(cur)) {
    parent <- dirname(cur)
    if (identical(parent, cur)) break
    suffix <- c(basename(cur), suffix)
    cur <- parent
    for (hop in seq_len(max_hops)) {
      link_target <- tryCatch(Sys.readlink(cur), error = function(e) "")
      if (length(link_target) == 1L && !is.na(link_target) && nzchar(link_target)) {
        if (!grepl("^(/|[A-Za-z]:[/\\\\])", link_target)) {
          link_target <- file.path(dirname(cur), link_target)
        }
        cur <- collapse_dot_segments(gsub("\\\\", "/", link_target))
        next
      }
      break
    }
  }
  base_norm <- normalizePath(cur, winslash = "/", mustWork = FALSE)
  if (length(suffix) == 0L) return(collapse_dot_segments(base_norm))
  collapse_dot_segments(do.call(file.path, c(list(base_norm), as.list(suffix), list(fsep = "/"))))
}

assert_not_in_stubs <- function(output_path, repo_root) {
  norm_stubs <- canonicalize_path(file.path(repo_root, "stubs"))
  norm_out <- canonicalize_path(output_path)
  if (identical(norm_out, norm_stubs) ||
      startsWith(norm_out, paste0(norm_stubs, "/"))) {
    stop("gen_nse_observed.R never writes into stubs/; choose a review output path", call. = FALSE)
  }
}

parse_cli_args <- function(args) {
  if (length(args) == 0L) {
    stop(paste(
      "usage: Rscript --vanilla scripts/gen_nse_observed.R <package>",
      "[--output <path>] [--functions <a,b,c>] [--stub <path>] [--stub-only] [--no-standard]"
    ), call. = FALSE)
  }
  if (identical(args[[1L]], "--worker")) {
    if (length(args) != 3L) stop("--worker requires <in.rds> <out.rds>", call. = FALSE)
    return(list(worker = TRUE, worker_in = args[[2L]], worker_out = args[[3L]]))
  }
  opts <- list(
    worker = FALSE,
    package = NULL,
    output = NULL,
    functions = NULL,
    stub = NULL,
    stub_only = FALSE,
    include_standard = TRUE
  )
  i <- 1L
  while (i <= length(args)) {
    a <- args[[i]]
    if (a %in% c("--output", "-o")) {
      if (i == length(args)) stop("--output requires a path", call. = FALSE)
      opts$output <- args[[i + 1L]]
      i <- i + 2L
    } else if (identical(a, "--functions")) {
      if (i == length(args)) stop("--functions requires a comma-separated list", call. = FALSE)
      fns <- trimws(strsplit(args[[i + 1L]], ",", fixed = TRUE)[[1L]])
      opts$functions <- fns[nzchar(fns)]
      i <- i + 2L
    } else if (identical(a, "--stub")) {
      if (i == length(args)) stop("--stub requires a file path", call. = FALSE)
      opts$stub <- args[[i + 1L]]
      i <- i + 2L
    } else if (identical(a, "--stub-only")) {
      opts$stub_only <- TRUE
      i <- i + 1L
    } else if (identical(a, "--no-standard")) {
      opts$include_standard <- FALSE
      i <- i + 1L
    } else if (startsWith(a, "-")) {
      stop(sprintf("unknown option: %s", a), call. = FALSE)
    } else if (is.null(opts$package)) {
      opts$package <- a
      i <- i + 1L
    } else {
      stop(sprintf("unexpected positional argument: %s", a), call. = FALSE)
    }
  }
  if (is.null(opts$package) || !nzchar(opts$package)) {
    stop("a package name is required", call. = FALSE)
  }
  opts
}

main <- function(args = commandArgs(trailingOnly = TRUE)) {
  script_arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  script_path <- if (length(script_arg) == 1L) {
    normalizePath(sub("^--file=", "", script_arg), mustWork = TRUE)
  } else {
    NULL
  }
  repo_root <- if (!is.null(script_path)) dirname(dirname(script_path)) else getwd()

  opts <- parse_cli_args(args)
  if (isTRUE(opts$worker)) {
    assert_not_in_stubs(opts$worker_out, repo_root)
    spec <- readRDS(opts$worker_in)
    out <- list()
    for (nm in spec$functions) {
      resolved <- resolve_package_function(
        nm, spec$package, include_standard = isTRUE(spec$include_standard)
      )
      if (is.null(resolved)) next
      out[[nm]] <- probe_function(resolved$fn, nm, resolved$source_package)
    }
    saveRDS(out, opts$worker_out)
    return(invisible())
  }

  if (!requireNamespace("jsonlite", quietly = TRUE)) {
    stop("the jsonlite package is required", call. = FALSE)
  }
  if (!is.null(opts$output)) {
    assert_not_in_stubs(opts$output, repo_root)
  }

  report <- generate_nse_report(
    package = opts$package,
    repo_root = repo_root,
    functions = opts$functions,
    stub_path = opts$stub,
    stub_only = opts$stub_only,
    include_standard = opts$include_standard,
    isolate = TRUE,
    script_path = script_path
  )

  json_text <- jsonlite::toJSON(report, auto_unbox = TRUE, pretty = TRUE, null = "null")
  if (!is.null(opts$output)) {
    dir.create(dirname(opts$output), recursive = TRUE, showWarnings = FALSE)
    writeLines(json_text, opts$output)
  } else {
    cat(json_text, "\n", sep = "")
  }
}

if (sys.nframe() == 0L) {
  main()
}
