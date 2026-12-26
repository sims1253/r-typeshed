# shellcheck shell=bash
# Shared harness helpers for scripts/inference_gate.sh and
# scripts/embedded_inference_gate.sh.
#
# Callers set GATE_NAME (log prefix) and RY_BIN before calling
# gate_init_env, then invoke gate_run_checks / gate_run_dumps /
# gate_collect_diagnostics.

gate_init_env() {
  # Hermetic: ry must not consult the machine's installed R libraries. An
  # installed package's NAMESPACE gates a box import of that package
  # (`box::use(dplyr[filter])` is checked against it, stub or no stub), so a
  # library on the runner or on a developer's machine can change a fixture's
  # verdict and mask a missing or broken stub entry. Every ry invocation
  # below inherits this.
  export RY_NO_INSTALLED_LIBRARIES=1

  # The dump step runs the binary from a scratch directory, so a relative
  # RY_BIN (CI passes ry/target/release/ry) must be resolved against the
  # invocation directory before any cd. A bare command name (`ry` on PATH)
  # must stay untouched for PATH resolution.
  case "$RY_BIN" in
    /*) ;;
    */*) RY_BIN="$PWD/$RY_BIN" ;;
  esac

  failures=0
  checked=0
}

fail() {
  printf '%s FAIL: %s\n' "$GATE_NAME" "$1"
  failures=$((failures + 1))
}

pass() {
  printf '%s ok: %s\n' "$GATE_NAME" "$1"
}

# Run `ry check` on a fixture (plus any extra flags before `--exit-zero`)
# and emit the sorted JSON list of [code, severity, line, column] tuples.
gate_collect_diagnostics() {
  local target="$1"
  shift
  "$RY_BIN" check "$@" --exit-zero --color never \
    --output-format json "$target" 2>/dev/null \
    | python3 -c 'import json,sys; print(json.dumps(sorted(
        [(d["code"], d["severity"], d["line"], d["column"])
         for d in json.load(sys.stdin)])))'
}

# Compare every *-clean.R and *-diag.R fixture in fixture_dir against
# expectations.json. Pass a non-empty stage_dir to copy fixtures outside
# tests/ before checking; any trailing args are passed to `ry check`.
gate_run_checks() {
  local fixture_dir="$1"
  local expectations="$2"
  local label_prefix="$3"
  local stage_dir="$4"
  shift 4
  local fixture stem target actual expected
  for fixture in "$fixture_dir"/*-clean.R "$fixture_dir"/*-diag.R; do
    [ -e "$fixture" ] || continue
    stem=$(basename "$fixture" .R)
    checked=$((checked + 1))
    if [ -n "$stage_dir" ]; then
      target="$stage_dir/$stem.R"
      cp "$fixture" "$target"
    else
      target="$fixture"
    fi
    actual=$(gate_collect_diagnostics "$target" "$@")
    expected=$(python3 -c 'import json,sys; print(json.dumps(sorted(
        [(d["code"], d["severity"], d["line"], d["column"])
         for d in json.load(open(sys.argv[1]))[sys.argv[2]]])))' \
      "$expectations" "$stem")
    if [ "$actual" = "$expected" ]; then
      pass "$label_prefix $stem"
    else
      fail "$label_prefix $stem: expected $expected, got $actual"
    fi
  done
}

# Compare every dump-*.R fixture in fixture_dir against dump-expectations.json
# by copying into dump_root and running `ry dump-types --format json`.
gate_run_dumps() {
  local fixture_dir="$1"
  local dump_expectations="$2"
  local dump_root="$3"
  local label_prefix="$4"
  local fixture stem actual expected
  for fixture in "$fixture_dir"/dump-*.R; do
    [ -e "$fixture" ] || continue
    stem=$(basename "$fixture" .R)
    stem="${stem#dump-}"
    checked=$((checked + 1))
    cp "$fixture" "$dump_root/$stem.R"
    actual=$(cd "$dump_root" && "$RY_BIN" dump-types --format json "$stem.R" 2>/dev/null \
      | python3 -c 'import json,sys; print(json.dumps(
          {b["name"]: b["type"]
           for b in json.load(sys.stdin)["files"][0]["scopes"][0]["bindings"]},
          sort_keys=True))')
    expected=$(python3 -c 'import json,sys; print(json.dumps(
        json.load(open(sys.argv[1]))[sys.argv[2]]["bindings"], sort_keys=True))' \
      "$dump_expectations" "$stem")
    if [ "$actual" = "$expected" ]; then
      pass "$label_prefix $stem"
    else
      fail "$label_prefix $stem: expected $expected, got $actual"
    fi
  done
}
