#!/usr/bin/env bash
set -euo pipefail

export HOME="$TMPDIR"
cd "$LINT_SRC"

args=(--no-error-on-unmatched-pattern)
if [[ ${LINT_FAIL_ON_WARNING:-0} == "1" ]]; then
  args+=(--deny-warnings)
fi

if [[ -n ${LINT_EXCLUDES:-} ]]; then
  while IFS= read -r ex; do
    [[ -n $ex ]] && args+=(--ignore-pattern "$ex")
  done <<<"$LINT_EXCLUDES"
fi

if [[ -n ${LINT_EXTRA_ARGS:-} ]]; then
  while IFS= read -r arg; do
    [[ -n $arg ]] && args+=("$arg")
  done <<<"$LINT_EXTRA_ARGS"
fi

oxlint "${args[@]}" .
