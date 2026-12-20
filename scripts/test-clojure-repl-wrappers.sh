#!/usr/bin/env bash
set -euo pipefail

repl_out="$(repl)"
case "$repl_out" in
*"-M:test:dev"*"nrepl.server/start-server"*) ;;
*)
  printf 'unexpected repl output: %s\n' "$repl_out" >&2
  exit 1
  ;;
esac

nrepl_out="$(repl-nrepl)"
case "$nrepl_out" in
*"-M:test:dev -m nrepl.cmdline --bind 127.0.0.1 --port 0 --middleware [cider.nrepl/cider-middleware]"*) ;;
*)
  printf 'unexpected repl-nrepl output: %s\n' "$nrepl_out" >&2
  exit 1
  ;;
esac
