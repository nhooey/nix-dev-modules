#!/usr/bin/env bash
set -euo pipefail

assert_check_fails_with() {
  local label="$1"
  local tracked_src="$2"
  local generated_cfg="$3"
  shift 3

  local stderr_file="$TMPDIR/stderr-$label.txt"
  if LEFTHOOK_TRACKED_SRC="$tracked_src" \
    LEFTHOOK_CONFIG_FILE="lefthook.yml" \
    LEFTHOOK_GENERATED_CONFIG="$generated_cfg" \
    LEFTHOOK_VALIDATE="1" \
    LEFTHOOK_SYNC_HINT="\`sync-lefthook\`" \
    bash "$CHECK_SCRIPT" 2>"$stderr_file"; then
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

# Passing fixture derivations must have built cleanly.
test -f "$MATCHING_CHECK"
test -f "$CUSTOM_PATH_CHECK"

# Generated YAML must use expected lefthook 2.x schema and match Prettier formatting.
grep -Fq -- "glob_matcher: doublestar" "$GENERATED_CONFIG"
grep -Fq -- "no_auto_install: true" "$GENERATED_CONFIG"
grep -Fq -- "stage_fixed: false" "$GENERATED_CONFIG"
grep -Fq -- "treefmt --fail-on-change {staged_files}" "$GENERATED_CONFIG"
prettier --check "$GENERATED_CONFIG" >/dev/null

# Drifted fixture fails with unified diff and actionable sync hint.
assert_check_fails_with "drifted" "$DRIFTED_SRC" "$GENERATED_CONFIG" \
  "out of date" \
  "sync-lefthook" \
  "stage_fixed: true" \
  "stage_fixed: false"

# Missing fixture fails with missing-config error and actionable sync hint.
assert_check_fails_with "missing" "$MISSING_SRC" "$GENERATED_CONFIG" \
  "is missing" \
  "sync-lefthook"

# Invalid schema config fails offline lefthook validate.
assert_check_fails_with "invalid-schema" "$DRIFTED_SRC" "$INVALID_GENERATED_CONFIG" \
  "validation failed"

# Exercise sync-lefthook CLI end-to-end inside a temporary git worktree.
work_repo="$TMPDIR/sync-work-repo"
work_home="$TMPDIR/sync-work-home"
global_hooks="$TMPDIR/global-hooks"
mkdir --parents "$work_repo/subdir" "$work_home" "$global_hooks"

(
  export HOME="$work_home"
  export GIT_CONFIG_NOSYSTEM=1
  git config --global core.hooksPath "$global_hooks"
  cd "$work_repo"
  git init --quiet
  git config user.name test
  git config user.email test@example.com

  # --check fails before sync.
  if "$SYNC_BIN" --root "$work_repo" --check 2>/dev/null; then
    echo "FAIL (sync-check-missing): expected --check to fail before sync" >&2
    exit 1
  fi

  # Sync from a nested subdirectory resolves the repo root automatically.
  (
    cd "$work_repo/subdir"
    "$SYNC_BIN"
  )

  test -f "$work_repo/lefthook.yml"
  test -w "$work_repo/lefthook.yml"
  cmp --silent "$GENERATED_CONFIG" "$work_repo/lefthook.yml"

  # --check passes and second sync is an idempotent no-op.
  "$SYNC_BIN" --root "$work_repo" --check
  second_out=$("$SYNC_BIN" --root "$work_repo")
  grep -Fq -- "already up to date" <<<"$second_out"

  # Mutating the tracked file makes --check fail and sync restores it cleanly.
  printf 'glob_matcher: gobwas\n' >"$work_repo/lefthook.yml"
  if "$SYNC_BIN" --root "$work_repo" --check 2>/dev/null; then
    echo "FAIL (sync-check-drifted): expected --check to fail after drift" >&2
    exit 1
  fi
  "$SYNC_BIN" --root "$work_repo"
  cmp --silent "$GENERATED_CONFIG" "$work_repo/lefthook.yml"

  # Never sets repo-local core.hooksPath or installs into global_hooks.
  if git config --local core.hooksPath >/dev/null 2>&1; then
    echo "FAIL (hooks-path): sync-lefthook must not set repo-local core.hooksPath" >&2
    exit 1
  fi
  test -z "$(ls -A "$global_hooks")"

  # Generated config validates cleanly and passes dump with global core.hooksPath set.
  lefthook validate
  lefthook dump >/dev/null
)
