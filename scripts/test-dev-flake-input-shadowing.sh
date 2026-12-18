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

  local token expected
  for token in "$@"; do
    expected="\`$token\`"
    if ! grep -Fq -- "$expected" "$stderr_file"; then
      echo "FAIL ($label): stderr did not contain expected text: $expected" >&2
      echo "--- stderr ---" >&2
      cat "$stderr_file" >&2
      exit 1
    fi
  done
}

test -f "$COMPLIANT_CHECK"
test -f "$MISSING_CHECK"

assert_fails_with "bare-nixpkgs" "$BARE_NIXPKGS_SCRIPT" nixpkgs dev-nixpkgs
assert_fails_with "bare-flake-parts" "$BARE_FLAKE_PARTS_SCRIPT" flake-parts dev-flake-parts
assert_fails_with "bare-systems" "$BARE_SYSTEMS_SCRIPT" systems dev-systems
assert_fails_with "bare-all" "$BARE_ALL_SCRIPT" \
  flake-parts dev-flake-parts \
  nixpkgs dev-nixpkgs \
  systems dev-systems
