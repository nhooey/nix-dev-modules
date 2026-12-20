#!/usr/bin/env bash
set -euo pipefail

root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "${root}"

alias_args=()
if [[ -n ${CLOJURE_REPL_ALIASES:-} ]]; then
  read -r -a alias_args <<<"${CLOJURE_REPL_ALIASES}"
fi

exec clojure "${alias_args[@]}" -m nrepl.cmdline \
  --bind 127.0.0.1 \
  --port 0 \
  --middleware "${CLOJURE_REPL_MIDDLEWARE:-[cider.nrepl/cider-middleware]}" \
  "$@"
