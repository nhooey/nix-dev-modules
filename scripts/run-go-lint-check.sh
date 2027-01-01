#!/usr/bin/env bash
set -euo pipefail

script_dir=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=scripts/lib-lint-check.sh
source "${LINT_LIB_SH:-$script_dir/lib-lint-check.sh}"

export HOME="$TMPDIR"
export GOCACHE="$TMPDIR/go-build"
export GOPATH="$TMPDIR/gopath"
export GOMODCACHE="$TMPDIR/gomodcache"
export GOLANGCI_LINT_CACHE="$TMPDIR/golangci-lint"
export GOPROXY="off"
export GOSUMDB="off"

work_dir=$(lint_prepare_workdir "$LINT_SRC" "${LINT_EXCLUDES:-}" 1)
cd "$work_dir"

if [[ -n ${LINT_GO_MODULES:-} ]]; then
  rm -rf -- vendor
  cp -R "$LINT_GO_MODULES" vendor
  chmod -R u+w vendor
  mod_mode="vendor"
elif [[ -d vendor ]]; then
  mod_mode="vendor"
else
  mod_mode="readonly"
fi

export GOFLAGS="-mod=$mod_mode"

if ! go vet "-mod=$mod_mode" ./...; then
  if [[ -z ${LINT_GO_MODULES:-} && $mod_mode == "readonly" ]]; then
    echo "Hint: if this module has external Go dependencies, pass buildGoModule.goModules via nixDevModules.lintChecks.goLint.goModules (or presets.go.goModules) so go-lint runs offline with -mod=vendor." >&2
  fi
  exit 1
fi

golangci_args=(--modules-download-mode="$mod_mode")
if [[ -n ${LINT_GO_CONFIG:-} ]]; then
  golangci_args+=(--config "$LINT_GO_CONFIG")
fi

if [[ -n ${LINT_EXTRA_ARGS:-} ]]; then
  while IFS= read -r arg; do
    [[ -n $arg ]] && golangci_args+=("$arg")
  done <<<"$LINT_EXTRA_ARGS"
fi

golangci-lint run "${golangci_args[@]}" ./...
