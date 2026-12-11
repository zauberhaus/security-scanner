#!/usr/bin/env bash
#
# Set the Go release in scripts/go.env and the Dockerfiles, and the tool
# versions in scripts/security-tools.env, to the latest stable releases, as
# go.dev and the Go module proxy report them (pre-releases are ignored).
#
#   scripts/upgrade.sh      update the files and show what changed
#   scripts/upgrade.sh -n   only show what would change
#
# Review the change, then build (scripts/build.sh) and commit it.
set -euo pipefail

cd "$(dirname "$0")/.."

GO_ENV=scripts/go.env
ENV_FILE=scripts/security-tools.env
PROXY=${GOPROXY_URL:-https://proxy.golang.org}
GO_DL=${GO_DL_URL:-https://go.dev/dl/?mode=json}
DRY_RUN=false

while getopts "nh" opt; do
  case "$opt" in
    n) DRY_RUN=true ;;
    h) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) exit 2 ;;
  esac
done

command -v curl >/dev/null || { echo "error: curl is required" >&2; exit 1; }
for f in "$GO_ENV" "$ENV_FILE" docker/*/Dockerfile*; do
  [ -w "$f" ] || { echo "error: cannot write $f" >&2; exit 1; }
done

# latest MODULE: the latest stable version of a Go module.
latest() {
  local version
  version=$(curl -fsS "$PROXY/$1/@latest" | sed -n 's/.*"Version":"\([^"]*\)".*/\1/p') || return 1
  [[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: unexpected version '$version' for $1" >&2; return 1; }
  printf '%s\n' "$version"
}

# latest_go: the latest stable Go release, without the "go" prefix. go.dev
# lists only stable releases, newest first.
latest_go() {
  local version
  version=$(curl -fsS "$GO_DL" | sed -n 's/^ *"version": *"go\([^"]*\)".*/\1/p' | head -n1) || return 1
  [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "error: unexpected Go version '$version'" >&2; return 1; }
  printf '%s\n' "$version"
}

# set_line FILE PREFIX VALUE: replace the line starting with PREFIX in FILE by
# PREFIX VALUE, or append it if there is none.
set_line() {
  local file=$1 prefix=$2 value=$3
  if grep -q "^$prefix" "$file"; then
    sed -i.bak "s|^$prefix.*|$prefix$value|" "$file" && rm -f "$file.bak"
  else
    [ -z "$(tail -c1 "$file")" ] || echo >> "$file"
    printf '%s%s\n' "$prefix" "$value" >> "$file"
  fi
}

changed=false

# report KEY OLD NEW: print the change; returns 1 if there is nothing to do.
report() {
  if [ "$2" = "$3" ]; then
    printf '%-20s %s (up to date)\n' "$1" "$2"
    return 1
  fi
  printf '%-20s %s -> %s\n' "$1" "${2:-unset}" "$3"
  changed=true
}

# The Go release: scripts/go.env and the ARG GO_VERSION default of every
# Dockerfile, which the Test workflow requires to match.
update_go() {
  local old new f
  old=$(sed -n 's/^GO_VERSION=//p' "$GO_ENV")
  new=$(latest_go)
  report GO_VERSION "$old" "$new" || return 0
  $DRY_RUN && return
  set_line "$GO_ENV" GO_VERSION= "$new"
  for f in docker/*/Dockerfile*; do
    grep -q '^ARG GO_VERSION=' "$f" && set_line "$f" 'ARG GO_VERSION=' "$new"
  done
}

update() {
  local key=$1 module=$2 old new
  old=$(sed -n "s/^$key=//p" "$ENV_FILE")
  new=$(latest "$module")
  report "$key" "$old" "$new" || return 0
  $DRY_RUN || set_line "$ENV_FILE" "$key=" "$new"
}

update_go
update GOVULNCHECK_VERSION golang.org/x/vuln
update GOSEC_VERSION github.com/securego/gosec/v2
update GITLEAKS_VERSION github.com/zricethezav/gitleaks/v8

if ! $changed; then
  echo "Nothing to upgrade."
elif $DRY_RUN; then
  echo "Dry run: nothing changed."
else
  echo "Updated. Build with scripts/build.sh before committing."
fi
