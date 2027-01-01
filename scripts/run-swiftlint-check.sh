#!/usr/bin/env bash
set -euo pipefail

script_dir=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=scripts/lib-lint-check.sh
source "${LINT_LIB_SH:-$script_dir/lib-lint-check.sh}"

export HOME="$TMPDIR"

work_dir=$(lint_prepare_workdir "$LINT_SRC" "${LINT_EXCLUDES:-}" 0)
cd "$work_dir"

args=(lint --no-cache --quiet)
if [[ ${LINT_SWIFTLINT_DISABLE_SOURCEKIT:-1} == "1" ]]; then
  args+=(--disable-sourcekit)
fi
if [[ ${LINT_FAIL_ON_WARNING:-0} == "1" ]]; then
  args+=(--strict)
fi
if [[ -n ${LINT_SWIFTLINT_CONFIG:-} ]]; then
  args+=(--config "$LINT_SWIFTLINT_CONFIG")
fi

if [[ -n ${LINT_EXTRA_ARGS:-} ]]; then
  while IFS= read -r arg; do
    [[ -n $arg ]] && args+=("$arg")
  done <<<"$LINT_EXTRA_ARGS"
fi

swiftlint "${args[@]}"
