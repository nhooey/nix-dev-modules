#!/usr/bin/env bash
set -euo pipefail

tracked_path="$LEFTHOOK_TRACKED_SRC/$LEFTHOOK_CONFIG_FILE"
sync_hint="${LEFTHOOK_SYNC_HINT:-sync-lefthook}"

if [[ ${LEFTHOOK_VALIDATE:-1} == "1" ]]; then
  work_tmp="${TMPDIR:-/tmp}"
  validate_dir="$work_tmp/lefthook-validate"
  validate_home="$work_tmp/lefthook-home"
  mkdir --parents "$validate_dir" "$validate_home"
  (
    cd "$validate_dir"
    export HOME="$validate_home"
    export GIT_CONFIG_NOSYSTEM=1
    git init --quiet
    LEFTHOOK_CONFIG="$LEFTHOOK_GENERATED_CONFIG" lefthook validate
  )
fi

if [[ ! -f $tracked_path ]]; then
  printf "Error: tracked lefthook configuration \`%s\` is missing.\n" "$LEFTHOOK_CONFIG_FILE" >&2
  printf 'Run %s from the repository root to generate it.\n' "$sync_hint" >&2
  exit 1
fi

if ! diff_output=$(
  diff --unified \
    --label "tracked/$LEFTHOOK_CONFIG_FILE" \
    --label "generated/$LEFTHOOK_CONFIG_FILE" \
    "$tracked_path" \
    "$LEFTHOOK_GENERATED_CONFIG"
); then
  printf "Error: tracked \`%s\` is out of date with the Nix-generated lefthook configuration.\n" "$LEFTHOOK_CONFIG_FILE" >&2
  printf 'Run %s from the repository root to update it.\n\n' "$sync_hint" >&2
  printf '%s\n' "$diff_output" >&2
  exit 1
fi
