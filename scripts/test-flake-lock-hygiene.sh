#!/usr/bin/env bash
set -euo pipefail

assert_fails_with() {
  local label="$1"
  local script="$2"
  shift 2

  local stderr_file="$TMPDIR/stderr-$label.txt"
  if out="$TMPDIR/out-$label" "$script" 2>"$stderr_file"; then
    echo "FAIL ($label): expected non-zero exit code, got 0" >&2
    exit 1
  fi

  local expected
  for expected in "$@"; do
    if ! grep -Fq -- "$expected" "$stderr_file"; then
      echo "FAIL ($label): stderr did not contain expected text: $expected" >&2
      echo "--- stderr ---" >&2
      cat "$stderr_file" >&2
      exit 1
    fi
  done
}

test -f "$CLEAN_CHECK"
test -f "$OPT_OUT_CHECK"

assert_fails_with "leaked-dev-inputs" "$LEAKED_DEV_SCRIPT" \
  "[leaked-dev-input]" \
  "(devshell)" \
  "(treefmt-nix)" \
  "(pre-commit-hooks)" \
  "(git-hooks)" \
  "(nix-dev-bundle)" \
  "(nix-perf)" \
  "(nix-unit)"
assert_fails_with "duplicate-infra" "$DUPLICATE_INFRA_SCRIPT" \
  "[duplicate-infra-input]" \
  "(flake-parts)" \
  "(systems)" \
  "flake-parts_2" \
  "systems_2"
assert_fails_with "forbidden-aggregator" "$FORBIDDEN_AGGREGATOR_SCRIPT" \
  "[forbidden-aggregator]" \
  "(agent-skills-nixpkgs)" \
  "(nur)"
assert_fails_with "excessive-flake-false" "$EXCESSIVE_FLAKE_FALSE_SCRIPT" \
  "[excessive-flake-false-sources]" \
  "npins"
assert_fails_with "missing-lock-file" "$MISSING_LOCK_SCRIPT" \
  "[missing-lock-file]"
