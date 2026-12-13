# #184: top-level download.file() triggers RY124 under embedded provenance.
season <- utils::download.file("https://example.invalid/season.csv", tempfile())
