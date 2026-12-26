#!/usr/bin/env bash
# Inference gate: run the candidate stubs through the pinned ry checker's
# inference and assert diagnostic identities plus inferred binding types.
#
# Usage:
#   scripts/inference_gate.sh [RY_BIN] [STUBS_DIR]
#
# Defaults: RY_BIN=ry on PATH, STUBS_DIR=stubs/ at the repo root. CI passes
# the just-built pinned binary and the candidate stubs explicitly.
#
# What it checks:
#   1. check step — `ry check --typeshed <stubs>` over tests/inference/*-{clean,diag}.R;
#      every file must produce exactly the diagnostics in expectations.json
#      (rule code, severity, line, column). Clean files expect none.
#   2. dump step — `ry dump-types` over tests/inference/dump-*.R inside a
#      scratch project whose ry.toml points at the candidate stubs
#      (dump-types has no --typeshed flag at the pin); every binding must
#      equal the type string in dump-expectations.json.
#
# Proof that the override path is live is handled by the schema-valid semantic
# mutation self-test in scripts/inference_mutation_test.sh.
#
# Deterministic by construction: fixed fixture files, fixed expectations,
# JSON output parsing, no installed-library discovery, no randomness.
set -euo pipefail

RY_BIN="${1:-ry}"
STUBS_DIR="${2:-stubs}"
GATE_NAME="inference-gate"

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repo_root=$(cd "$script_dir/.." && pwd)
# shellcheck source=scripts/inference_gate_lib.sh
source "$script_dir/inference_gate_lib.sh"
gate_init_env

fixture_dir="$repo_root/tests/inference"
expectations="$fixture_dir/expectations.json"
dump_expectations="$fixture_dir/dump-expectations.json"

# --- step 1: check diagnostics against candidate stubs -----------------------
gate_run_checks "$fixture_dir" "$expectations" "check" "" --typeshed "$STUBS_DIR"

# --- step 2: inferred binding types via the ry.toml override path ------------
dump_root=$(mktemp -d "${TMPDIR:-/tmp}/inference-gate.XXXXXX")
trap 'rm -rf "$dump_root"' EXIT
# Resolve to an absolute path: ry resolves relative ry.toml `typeshed`
# entries against the config directory, so an absolute entry keeps the
# scratch project valid wherever it is created.
case "$STUBS_DIR" in
  /*) abs_stubs="$STUBS_DIR" ;;
  *) abs_stubs="$repo_root/$STUBS_DIR" ;;
esac
printf 'typeshed = [%s]\n' "$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$abs_stubs")" \
  > "$dump_root/ry.toml"
gate_run_dumps "$fixture_dir" "$dump_expectations" "$dump_root" "dump"

printf 'inference-gate: %d fixture(s) checked, %d failure(s).\n' "$checked" "$failures"
[ "$failures" -eq 0 ]
