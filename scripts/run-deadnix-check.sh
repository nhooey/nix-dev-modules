#!/usr/bin/env bash
set -euo pipefail

script_dir=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=scripts/lib-lint-check.sh
source "${LINT_LIB_SH:-$script_dir/lib-lint-check.sh}"

work_dir=$(lint_prepare_workdir "$LINT_SRC" "${LINT_EXCLUDES:-}" 0)
cd "$work_dir"

args=(--fail --no-lambda-pattern-names)
if [[ ${LINT_FAIL_ON_WARNING:-0} == "1" ]]; then
  args+=(--warn-used-underscore)
fi

if [[ -n ${LINT_EXTRA_ARGS:-} ]]; then
  while IFS= read -r arg; do
    [[ -n $arg ]] && args+=("$arg")
  done <<<"$LINT_EXTRA_ARGS"
fi

deadnix "${args[@]}" -- .
