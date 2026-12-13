#!/usr/bin/env bash
# Embedded inference gate (#184): validate candidate stubs compiled directly
# into ry's embedded catalog (`crates/ry-typeshed/vendor/`), WITHOUT passing
# `--typeshed` or `ry.toml` `typeshed = [...]`.
#
# Unlike scripts/inference_gate.sh (which passes `--typeshed`, registering
# every stub as a user override and disabling SpecialCallProvenance::Proven),
# this gate exercises the exact embedded-stub provenance path end users hit.
#
# Usage:
#   scripts/embedded_inference_gate.sh [RY_EMBEDDED_BIN] [STUBS_DIR]
set -euo pipefail

RY_BIN="${1:-ry}"
STUBS_DIR="${2:-stubs}"

export RY_NO_INSTALLED_LIBRARIES=1

case "$RY_BIN" in
  /*) ;;
  */*) RY_BIN="$PWD/$RY_BIN" ;;
esac

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
embedded_dir="$repo_root/tests/inference/embedded"
expectations="$embedded_dir/expectations.json"
dump_expectations="$embedded_dir/dump-expectations.json"

failures=0
checked=0

fail() {
  printf 'embedded-inference-gate FAIL: %s\n' "$1"
  failures=$((failures + 1))
}

pass() {
  printf 'embedded-inference-gate ok: %s\n' "$1"
}

# --- step 1: embedded check diagnostics (NO --typeshed) ----------------------
# Stage fixtures in a scratch directory outside tests/ so path-based test
# suppressions (such as RY124 top-level-network) do not mask diagnostics.
scratch_root=$(mktemp -d "${TMPDIR:-/tmp}/embedded-inference-gate.XXXXXX")
trap 'rm -rf "$scratch_root"' EXIT
check_root="$scratch_root/check"
dump_root="$scratch_root/dump"
mkdir -p "$check_root" "$dump_root"

for fixture in "$embedded_dir"/*-clean.R "$embedded_dir"/*-diag.R; do
  [ -e "$fixture" ] || continue
  stem=$(basename "$fixture" .R)
  checked=$((checked + 1))
  cp "$fixture" "$check_root/$stem.R"
  actual=$("$RY_BIN" check --exit-zero --color never \
    --output-format json "$check_root/$stem.R" 2>/dev/null \
    | python3 -c 'import json,sys; print(json.dumps(sorted(
        [(d["code"], d["severity"], d["line"], d["column"])
         for d in json.load(sys.stdin)])))')
  expected=$(python3 -c 'import json,sys; print(json.dumps(sorted(
      [(d["code"], d["severity"], d["line"], d["column"])
       for d in json.load(open(sys.argv[1]))[sys.argv[2]]])))' \
    "$expectations" "$stem")
  if [ "$actual" = "$expected" ]; then
    pass "embedded check $stem"
  else
    fail "embedded check $stem: expected $expected, got $actual"
  fi
done

# --- step 2: embedded dump-types (NO ry.toml typeshed override) --------------
for fixture in "$embedded_dir"/dump-*.R; do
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
    pass "embedded dump $stem"
  else
    fail "embedded dump $stem: expected $expected, got $actual"
  fi
done

# --- step 3: provenance divergence witness -----------------------------------
# Prove that --typeshed disables SpecialCallProvenance::Proven on the exact
# same binary and stub tree, confirming this gate covers code paths that
# scripts/inference_gate.sh cannot reach.
witness="$embedded_dir/special-forms-diag.R"
if [ -e "$witness" ]; then
  checked=$((checked + 1))
  override_actual=$("$RY_BIN" check --typeshed "$STUBS_DIR" --exit-zero --color never \
    --output-format json "$witness" 2>/dev/null \
    | python3 -c 'import json,sys; print(json.dumps(sorted(
        [(d["code"], d["severity"], d["line"], d["column"])
         for d in json.load(sys.stdin)])))')
  if [ "$override_actual" = "[]" ]; then
    pass "provenance witness (--typeshed override suppresses SpecialCallProvenance::Proven)"
  else
    fail "provenance witness: expected [] under --typeshed, got $override_actual"
  fi
fi

printf 'embedded-inference-gate: %d check(s), %d failure(s).\n' "$checked" "$failures"
[ "$failures" -eq 0 ]
