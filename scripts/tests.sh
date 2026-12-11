#!/usr/bin/env bash
#
# Runs the checks of the Test workflow (.github/workflows/test.yml) locally:
# the Go version check, BuildKit's Dockerfile check and hadolint (errors and warnings fail) on
# every Dockerfile in docker/.
# Needs Docker. Exits non-zero if any check fails.

set -uo pipefail

cd "$(dirname "$0")/.."

HADOLINT_IMAGE=hadolint/hadolint:v2.12.0

status=0

# Every Dockerfile defaults GO_VERSION to the Go release of scripts/go.env.
. scripts/go.env
echo "==> Go $GO_VERSION in every Dockerfile"
for f in docker/*/Dockerfile*; do
  grep -qx "ARG GO_VERSION=$GO_VERSION" "$f" || { echo "$f: ARG GO_VERSION is not $GO_VERSION (scripts/go.env)" >&2; status=1; }
done

for f in docker/*/Dockerfile*; do
  echo "==> docker build --check $f"
  docker build --check -f "$f" . || status=1

  echo "==> hadolint $f"
  docker run --rm -i "$HADOLINT_IMAGE" hadolint --failure-threshold warning - < "$f" || status=1
done

if [ "$status" -eq 0 ]; then
  echo "All checks passed"
else
  echo "Some checks failed" >&2
fi
exit "$status"
