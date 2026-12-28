#!/usr/bin/env bash
set -euo pipefail

usage() {
  printf 'Usage: sync-lefthook [--root DIR] [--check] [--help]\n'
  printf '\n'
  printf "Write the Nix-generated \`%s\` to the repository root.\n" "$LEFTHOOK_CONFIG_FILE"
  printf "Never runs \`lefthook install\` or modifies git hooks configuration.\n"
}

repo_root=""
check_only=0

while (($# > 0)); do
  case "$1" in
  --root)
    if (($# < 2)); then
      printf 'Error: --root requires a directory argument.\n' >&2
      exit 2
    fi
    repo_root="$2"
    shift 2
    ;;
  --check)
    check_only=1
    shift
    ;;
  --help | -h)
    usage
    exit 0
    ;;
  *)
    printf "Error: unknown argument \`%s\`.\n" "$1" >&2
    usage >&2
    exit 2
    ;;
  esac
done

if [[ -z $repo_root ]]; then
  if ! repo_root=$(git rev-parse --show-toplevel 2>/dev/null); then
    printf 'Error: not inside a git worktree; pass --root DIR explicitly.\n' >&2
    exit 1
  fi
fi

target_path="$repo_root/$LEFTHOOK_CONFIG_FILE"
target_dir=$(dirname "$target_path")

if [[ -f $target_path ]] && cmp --silent "$LEFTHOOK_GENERATED_CONFIG" "$target_path"; then
  printf 'OK: %s is already up to date.\n' "$LEFTHOOK_CONFIG_FILE"
  exit 0
fi

if ((check_only == 1)); then
  if [[ ! -f $target_path ]]; then
    printf 'Error: %s does not exist under %s.\n' "$LEFTHOOK_CONFIG_FILE" "$repo_root" >&2
    exit 1
  fi
  diff --unified \
    --label "tracked/$LEFTHOOK_CONFIG_FILE" \
    --label "generated/$LEFTHOOK_CONFIG_FILE" \
    "$target_path" \
    "$LEFTHOOK_GENERATED_CONFIG" >&2 || true
  exit 1
fi

mkdir --parents "$target_dir"
tmp_target=$(mktemp "$target_dir/.sync-lefthook.XXXXXX")
trap 'rm --force "$tmp_target"' EXIT
cp --no-preserve=mode "$LEFTHOOK_GENERATED_CONFIG" "$tmp_target"
chmod u=rw,go=r "$tmp_target"
mv --force "$tmp_target" "$target_path"
trap - EXIT

printf 'Updated %s.\n' "$target_path"
