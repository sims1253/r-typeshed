# Pin curated carrier return types via dump-types.
fn <- carrier::crate(function(x) x + 1)
lambda <- carrier::crate(~ .x * 2)
ok <- carrier::is_crate(fn)
