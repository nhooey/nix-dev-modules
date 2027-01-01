#!/usr/bin/env bash
set -euo pipefail

assert_fails_with() {
  local label="$1"
  local expected="$2"
  shift 2

  local case_tmp="$TMPDIR/case-$label"
  mkdir -p "$case_tmp"
  local log_file="$TMPDIR/log-$label.txt"

  if (
    export TMPDIR="$case_tmp"
    "$@"
  ) >"$log_file" 2>&1; then
    echo "FAIL ($label): expected non-zero exit code, got 0" >&2
    cat "$log_file" >&2
    exit 1
  fi

  if ! grep -Fq -- "$expected" "$log_file"; then
    echo "FAIL ($label): output did not contain expected text: $expected" >&2
    echo "--- output ---" >&2
    cat "$log_file" >&2
    exit 1
  fi
}

# Verify positive derivations built cleanly.
test -f "$DEADNIX_EXCLUDED_LITERAL"
test -f "$DEADNIX_EXCLUDED_GLOB"
test -f "$DEADNIX_WARN_ALLOWED"
test -f "$CARGO_MACHETE_IGNORED_METADATA"
test -f "$CLJ_KONDO_WARN_ALLOWED"
test -f "$CLJ_KONDO_CONFIG_SUPPRESSED"
test -f "$OXLINT_WARN_ALLOWED"
test -f "$OXLINT_EXCLUDED_LITERAL"
test -f "$OXLINT_EXCLUDED_GLOB"
test -f "$PYRIGHT_STDLIB"
test -f "$PYRIGHT_THIRD_PARTY"
test -f "$GO_LINT_VENDORED"

# Negative cases: real defects and failOnWarning = true escalations.
assert_fails_with "deadnix-unused" "unused" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_DEADNIX_UNUSED" LINT_FAIL_ON_WARNING=0 \
  bash "$DEADNIX_SCRIPT"

assert_fails_with "deadnix-fail-on-warning" "_used" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_DEADNIX_UNDERSCORE" LINT_FAIL_ON_WARNING=1 \
  bash "$DEADNIX_SCRIPT"

assert_fails_with "cargo-machete-unused" "serde" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_CARGO_MACHETE_UNUSED" \
  bash "$CARGO_MACHETE_SCRIPT"

assert_fails_with "clj-kondo-fail-on-warning" "unused" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_CLJ_KONDO_WARN" LINT_FAIL_ON_WARNING=1 \
  bash "$CLJ_KONDO_SCRIPT"

assert_fails_with "clj-kondo-error" "missing-symbol-fn" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_CLJ_KONDO_ERR" LINT_FAIL_ON_WARNING=0 \
  bash "$CLJ_KONDO_SCRIPT"

assert_fails_with "oxlint-fail-on-warning" "no-console" \
  env LINT_SRC="$FIXTURE_OXLINT_WARN" LINT_FAIL_ON_WARNING=1 \
  bash "$OXLINT_SCRIPT"

assert_fails_with "oxlint-error" "no-const-assign" \
  env LINT_SRC="$FIXTURE_OXLINT_ERR" LINT_FAIL_ON_WARNING=0 \
  bash "$OXLINT_SCRIPT"

assert_fails_with "pyright-missing-third-party" "packaging" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_PYRIGHT_THIRD_PARTY" \
  LINT_BIN="$PYRIGHT_BIN" LINT_PYTHON_BIN="$BARE_PYTHON_BIN" LINT_FAIL_ON_WARNING=0 \
  bash "$PYRIGHT_SCRIPT"

assert_fails_with "pyright-type-error" "not-an-int" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_PYRIGHT_TYPE_ERROR" \
  LINT_BIN="$PYRIGHT_BIN" LINT_PYTHON_BIN="$BARE_PYTHON_BIN" LINT_FAIL_ON_WARNING=0 \
  bash "$PYRIGHT_SCRIPT"

assert_fails_with "go-lint-missing-go-modules" "goModules" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_GO_VENDORED" LINT_GO_MODULES="" \
  bash "$GO_LINT_SCRIPT"

assert_fails_with "go-lint-vet-error" "Printf" \
  env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_GO_VET_ERROR" LINT_GO_MODULES="" \
  bash "$GO_LINT_SCRIPT"

if [[ ${IS_DARWIN:-0} == "1" ]]; then
  test -f "$SWIFTLINT_WARN_ALLOWED"
  test -f "$SWIFTLINT_CONFIG_SUPPRESSED"

  assert_fails_with "swiftlint-fail-on-warning" "trailing_semicolon" \
    env LINT_LIB_SH="$LINT_LIB_SH" LINT_SRC="$FIXTURE_SWIFTLINT_WARN" \
    LINT_SWIFTLINT_DISABLE_SOURCEKIT=1 LINT_FAIL_ON_WARNING=1 \
    bash "$SWIFTLINT_SCRIPT"
fi
