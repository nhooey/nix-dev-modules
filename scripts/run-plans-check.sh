#!/usr/bin/env bash
set -euo pipefail

out_json=$(plans -C "$PLANS_SRC" check --json)
printf '%s\n' "$out_json"
jq -e '.ok == true and (.errors | length == 0) and (.warnings | length == 0)' <<<"$out_json" >/dev/null
