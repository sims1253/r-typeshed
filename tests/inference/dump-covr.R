# Pin curated covr return and dataset types via dump-types, including the
# covr 4.1.0 instrumentation API (`base_r_exclusions`, `instrument_packages`).
flag <- covr::in_covr()
pal <- covr::colorblind_palette
pct <- covr::percent_coverage(covr::code_coverage("f <- function(x) x", "f(1)"))
tally <- covr::tally_coverage(covr::code_coverage("f <- function(x) x", "f(1)"))
excl <- covr::base_r_exclusions()
inst <- covr::instrument_packages(c("pkg_a", "pkg_b"))
