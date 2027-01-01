#!/usr/bin/env bash
# Shared helper functions for nix-dev-modules Tier 1 offline lint checks.

lint_stage_src() {
  local src_dir="$1"
  local dest_dir="$2"
  local excludes_str="${3:-}"

  cp -R "$src_dir" "$dest_dir"
  chmod -R u+w "$dest_dir"

  if [[ -n $excludes_str ]]; then
    local entry
    while IFS= read -r entry; do
      entry="${entry%/}"
      [[ -z $entry ]] && continue
      if [[ $entry == /* || $entry == *..* ]]; then
        echo "Error: unsafe lint exclude path outside source root: $entry" >&2
        exit 1
      fi
      if [[ $entry == *[\*\?\[\]]* ]]; then
        find "$dest_dir" -path "$dest_dir/$entry" -prune -exec rm -rf -- {} +
      elif [[ -e "$dest_dir/$entry" ]]; then
        rm -rf -- "${dest_dir:?}/${entry:?}"
      fi
    done <<<"$excludes_str"
  fi
}

lint_prepare_workdir() {
  local src_dir="$1"
  local excludes_str="${2:-}"
  local force_copy="${3:-0}"

  if [[ $force_copy == "1" || -n $excludes_str ]]; then
    local dest_dir="$TMPDIR/lint-src"
    lint_stage_src "$src_dir" "$dest_dir" "$excludes_str"
    printf '%s\n' "$dest_dir"
  else
    printf '%s\n' "$src_dir"
  fi
}
