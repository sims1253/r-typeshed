# #184: download.file() inside a user-called function is clean (no RY124).
download_season <- function(path) {
  utils::download.file("https://example.invalid/season.csv", path)
}
