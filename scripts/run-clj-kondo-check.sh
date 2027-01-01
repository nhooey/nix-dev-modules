#!/usr/bin/env bash
set -euo pipefail

script_dir=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=scripts/lib-lint-check.sh
source "${LINT_LIB_SH:-$script_dir/lib-lint-check.sh}"

export HOME="$TMPDIR"

work_dir=$(lint_prepare_workdir "$LINT_SRC" "${LINT_EXCLUDES:-}" 0)
cd "$work_dir"

fail_level="error"
if [[ ${LINT_FAIL_ON_WARNING:-0} == "1" ]]; then
  fail_level="warning"
fi

paths=()
if [[ -n ${LINT_PATHS:-} ]]; then
  while IFS= read -r p; do
    [[ -n $p ]] && paths+=("$p")
  done <<<"$LINT_PATHS"
fi
if ((${#paths[@]} == 0)); then
  paths=(.)
fi

args=(--repro --cache false --fail-level "$fail_level" --lint "${paths[@]}")
if [[ -n ${LINT_EXTRA_ARGS:-} ]]; then
  while IFS= read -r arg; do
    [[ -n $arg ]] && args+=("$arg")
  done <<<"$LINT_EXTRA_ARGS"
fi

clj-kondo "${args[@]}"
