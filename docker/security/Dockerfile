# Security scanner image: Go plus govulncheck, gosec and gitleaks, installed once
# instead of compiled on every run. The versions come from
# scripts/go.env and scripts/security-tools.env. Build with scripts/build.sh.

# Debian slim plus the Go toolchain copied from the golang image: the full
# golang image adds ~500 MB (mercurial, subversion, ...) that is not needed.
# The Go release of scripts/go.env, which the builds pass as a build argument.
ARG GO_VERSION=1.27.5
FROM golang:${GO_VERSION} AS go
FROM debian:trixie-slim

COPY --from=go /usr/local/go /usr/local/go
ENV GOPATH=/go \
    PATH=/go/bin:/usr/local/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

ARG GOVULNCHECK_VERSION
ARG GOSEC_VERSION
ARG GITLEAKS_VERSION
ARG GOLANGCI_VERSION

# The tool versions, readable without pulling the image.
LABEL tools.govulncheck.version=$GOVULNCHECK_VERSION \
      tools.gosec.version=$GOSEC_VERSION \
      tools.gitleaks.version=$GITLEAKS_VERSION \
      tools.golangci.version=$GOLANGCI_VERSION

# GOBIN keeps the binaries out of GOPATH, which the workflow's module cache may
# shadow. GOTOOLCHAIN=auto lets go.mod ask for a newer Go than the image has.
ENV GOBIN=/usr/local/bin \
    GOTOOLCHAIN=auto

# The cgo dependencies of the modules to scan (GTK 4 and WebKitGTK for Wails,
# OpenSSL), so that gosec and govulncheck can type-check them. apt-get update
# is part of the same RUN: the base image has no package lists. Not pinned
# (DL3008): Debian drops old package versions, so a pin would break the build.
# hadolint ignore=DL3008
RUN apt-get -o Acquire::Retries=5 update \
 && apt-get -o Acquire::Retries=5 install -y --no-install-recommends \
      build-essential git ca-certificates pkg-config libgtk-4-dev libwebkitgtk-6.0-dev libssl-dev \
 && rm -rf /var/lib/apt/lists/*

RUN test -n "$GOVULNCHECK_VERSION" && test -n "$GOSEC_VERSION" && test -n "$GITLEAKS_VERSION" \
 && go install golang.org/x/vuln/cmd/govulncheck@${GOVULNCHECK_VERSION} \
 && go install github.com/securego/gosec/v2/cmd/gosec@${GOSEC_VERSION} \
 && go install github.com/zricethezav/gitleaks/v8@${GITLEAKS_VERSION} \
 && go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.15.0 \
 && go clean -cache -modcache
