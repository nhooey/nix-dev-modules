#!/usr/bin/env bash
set -euo pipefail

root="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "${root}"

alias_args=()
if [[ -n ${CLOJURE_REPL_ALIASES:-} ]]; then
  read -r -a alias_args <<<"${CLOJURE_REPL_ALIASES}"
fi

exec clojure "${alias_args[@]}" -e "
(require 'clojure.java.io 'nrepl.server 'cider.nrepl 'rebel-readline.main)
(let [port-file (clojure.java.io/file \".nrepl-port\")
      srv (nrepl.server/start-server :bind \"127.0.0.1\" :port 0 :handler cider.nrepl/cider-nrepl-handler)]
  (spit port-file (:port srv))
  (println (str \"nREPL server started on port \" (:port srv) \" (wrote .nrepl-port)\"))
  (try
    (rebel-readline.main/-main)
    (finally
      (nrepl.server/stop-server srv)
      (clojure.java.io/delete-file port-file true))))
" "$@"
