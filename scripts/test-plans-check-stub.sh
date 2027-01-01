#!/usr/bin/env bash
set -euo pipefail

repo_dir=""
while [[ $# -gt 0 ]]; do
  case "$1" in
  -C)
    repo_dir="$2"
    shift 2
    ;;
  *)
    shift
    ;;
  esac
done

if [[ -z $repo_dir ]]; then
  echo "expected -C <dir> argument" >&2
  exit 1
fi

# Verify parent-relative targets from plans/ resolve inside the filtered sandbox.
check_rel() {
  local base_dir="$1"
  local rel_target="$2"
  local resolved
  resolved="$(cd "$base_dir" && realpath --canonicalize-missing "$rel_target")"
  if [[ ! -f $resolved ]]; then
    printf 'broken relative link %s from %s (resolved %s missing)\n' "$rel_target" "$base_dir" "$resolved" >&2
    exit 1
  fi
}

check_rel "$repo_dir/plans" "../docs/architecture.md"
check_rel "$repo_dir/plans/demo" "../../docs/architecture.md"
check_rel "$repo_dir/plans/demo" "../../spec/SPEC.md"
check_rel "$repo_dir/plans/demo" "../../README.md"

if [[ ${EXPECT_EXTRA_PATH:-0} == "1" ]]; then
  check_rel "$repo_dir/plans/demo" "../../extra/notes.md"
fi

if [[ ${EXPECT_EXCLUDED_SRC:-1} == "1" && -e "$repo_dir/src/app.rs" ]]; then
  echo "unexpected volatile source file src/app.rs leaked into PLANS_SRC" >&2
  exit 1
fi

printf '{"ok":true,"errors":[],"warnings":[]}\n'
