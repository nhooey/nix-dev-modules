#!/usr/bin/env bash
set -euo pipefail

extra_args=()
if [[ ${AST_GREP_FAIL_ON_WARNING:-0} == "1" ]]; then
  extra_args+=(--error=warning)
fi

ast-grep scan --config "$AST_GREP_CONFIG" "${extra_args[@]}" "$AST_GREP_SRC"
