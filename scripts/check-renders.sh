#!/usr/bin/env bash
# Renders the chart with every values file in charts/*/ci and test/render, and asks the
# Kubernetes API server in the current kubectl context to validate the result with a
# server-side dry run. test/render holds cases that can't be installed by `ct install`
# because they depend on objects (secrets, claims) that would have to exist first.
#
# Usage: scripts/check-renders.sh
set -euo pipefail

cd "$(dirname "$0")/.."
chart=charts/seq
namespace="render-check-$$"
failures=0

kubectl create namespace "$namespace" >/dev/null
trap 'kubectl delete namespace "$namespace" --wait=false >/dev/null' EXIT

check() {
  local name=$1; shift
  local manifest
  if ! manifest=$(helm template "$name" "$chart" --namespace "$namespace" "$@" 2>&1); then
    echo "FAIL: $name: helm template failed"; echo "$manifest" | sed 's/^/    /'
    failures=$((failures + 1)); return
  fi
  local result
  if ! result=$(echo "$manifest" | kubectl apply --dry-run=server --namespace "$namespace" -f - 2>&1); then
    echo "FAIL: $name: rejected by the API server"; echo "$result" | grep -v ' created (server dry run)$' | sed 's/^/    /'
    failures=$((failures + 1)); return
  fi
  echo "PASS: $name"
}

for values in "$chart"/ci/*-values.yaml test/render/*-values.yaml; do
  name=$(basename "$values" -values.yaml)
  check "$name" -f "$values"
done

# Two releases of the chart must be able to live in one namespace.
both=$( { helm template first "$chart" --set firstRunNoAuthentication=true --set networkPolicy.enabled=true \
                 --set serviceAccount.create=true --set rbac.create=true --set gelf.enabled=true
          helm template second "$chart" --set firstRunNoAuthentication=true --set networkPolicy.enabled=true \
                 --set serviceAccount.create=true --set rbac.create=true --set gelf.enabled=true; } )
duplicates=$(echo "$both" | awk '/^kind:/ {k=$2} /^  name:/ && k {print k "/" $2; k=""}' | sort | uniq -d)
if [ -n "$duplicates" ]; then
  echo "FAIL: two-releases: both releases render objects with the same name:"; echo "$duplicates" | sed 's/^/    /'
  failures=$((failures + 1))
else
  echo "PASS: two-releases"
fi

# The chart must refuse to render without a way to set up the admin account.
if out=$(helm template no-password "$chart" 2>&1); then
  echo "FAIL: no-password: rendered without any first-run admin password"
  failures=$((failures + 1))
elif ! grep -q "must be specified" <<<"$out"; then
  echo "FAIL: no-password: failed for an unexpected reason:"; echo "$out" | sed 's/^/    /'
  failures=$((failures + 1))
else
  echo "PASS: no-password"
fi

if [ "$failures" -gt 0 ]; then
  echo "$failures render check(s) failed"
  exit 1
fi
