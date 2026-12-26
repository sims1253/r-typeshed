# Shared utility helpers sourced by scripts/ tools and test harnesses.
# Source with `local = TRUE` so callers using sys.source() keep bindings local.

BASE_SEARCH_PACKAGES <- c("base", "stats", "utils", "graphics", "grDevices", "methods")

find_repo_root <- function() {
  file_arg <- grep("^--file=", commandArgs(FALSE), value = TRUE)
  if (length(file_arg)) {
    script <- normalizePath(sub("^--file=", "", file_arg[[1L]]), mustWork = TRUE)
    return(dirname(dirname(script)))
  }
  normalizePath(".", mustWork = TRUE)
}

# Compare versions via package_version() so dot-normalized spellings
# (e.g. "1.9.0") match CRAN dash spellings ("1.9-0"). Unparseable values
# fall back to exact string comparison; NA or missing inputs return FALSE.
same_version <- function(a, b) {
  if (length(a) != 1L || length(b) != 1L || is.na(a) || is.na(b)) return(FALSE)
  parsed <- tryCatch(list(package_version(a), package_version(b)), error = function(error) NULL)
  if (is.null(parsed)) return(identical(as.character(a), as.character(b)))
  identical(parsed[[1L]], parsed[[2L]])
}

extract_param_names <- function(params) {
  if (!length(params)) return(character())
  vapply(params, function(p) {
    if (is.character(p) && length(p) == 1L) p else as.character(p$name)[[1L]]
  }, character(1))
}

# Case-insensitive single-stub JSON lookup under stubs_dir.
find_stub_file <- function(pkg, stubs_dir) {
  exact <- file.path(stubs_dir, pkg, paste0(pkg, ".json"))
  if (file.exists(exact)) {
    return(normalizePath(exact, mustWork = TRUE))
  }
  if (dir.exists(stubs_dir)) {
    dirs <- list.dirs(stubs_dir, full.names = TRUE, recursive = FALSE)
    matches <- dirs[tolower(basename(dirs)) == tolower(pkg)]
    if (length(matches) == 1L) {
      jsons <- list.files(matches[[1L]], pattern = "[.]json$", full.names = TRUE)
      if (length(jsons) == 1L) {
        return(normalizePath(jsons[[1L]], mustWork = TRUE))
      }
    }
  }
  NULL
}
