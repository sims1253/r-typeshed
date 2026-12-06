# lifecycle signallers leave stage/when/what unforced in R (signal_stage() is
# a no-op returning invisible()), so omitting them must not emit RY091.
lifecycle::signal_stage()
lifecycle::signal_stage("experimental")
lifecycle::signal_experimental()
lifecycle::signal_superseded()
