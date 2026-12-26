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
GATE_NAME="embedded-inference-gate"

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
# shellcheck source=scripts/inference_gate_lib.sh
source "$script_dir/inference_gate_lib.sh"
gate_init_env

embedded_dir="$repo_root/tests/inference/embedded"
expectations="$embedded_dir/expectations.json"
dump_expectations="$embedded_dir/dump-expectations.json"

# --- step 1: embedded check diagnostics (NO --typeshed) ----------------------
# Stage fixtures in a scratch directory outside tests/ so path-based test
# suppressions (such as RY124 top-level-network) do not mask diagnostics.
scratch_root=$(mktemp -d "${TMPDIR:-/tmp}/embedded-inference-gate.XXXXXX")
trap 'rm -rf "$scratch_root"' EXIT
check_root="$scratch_root/check"
dump_root="$scratch_root/dump"
mkdir -p "$check_root" "$dump_root"

gate_run_checks "$embedded_dir" "$expectations" "embedded check" "$check_root"

# --- step 2: embedded dump-types (NO ry.toml typeshed override) --------------
gate_run_dumps "$embedded_dir" "$dump_expectations" "$dump_root" "embedded dump"

# --- step 3: provenance divergence witness -----------------------------------
# Prove that --typeshed disables SpecialCallProvenance::Proven on the exact
# same binary and stub tree, confirming this gate covers code paths that
# scripts/inference_gate.sh cannot reach.
witness="$embedded_dir/special-forms-diag.R"
if [ -e "$witness" ]; then
  checked=$((checked + 1))
  override_actual=$(gate_collect_diagnostics "$witness" --typeshed "$STUBS_DIR")
  if [ "$override_actual" = "[]" ]; then
    pass "provenance witness (--typeshed override suppresses SpecialCallProvenance::Proven)"
  else
    fail "provenance witness: expected [] under --typeshed, got $override_actual"
  fi
fi

printf 'embedded-inference-gate: %d check(s), %d failure(s).\n' "$checked" "$failures"
[ "$failures" -eq 0 ]
