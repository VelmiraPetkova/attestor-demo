#!/usr/bin/env bash
# Shared helpers for the demo scripts.
set -euo pipefail

KUBECTL="${KUBECTL:-kubectl}"
export NS=demo
export CONTRACT=sales-agent
OPA_LOCAL_PORT="${OPA_LOCAL_PORT:-18181}"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
info() { printf '\033[36m→ %s\033[0m\n' "$*"; }

# with_opa CMD... runs CMD while OPA's API is reachable on localhost:$OPA_LOCAL_PORT.
with_opa() {
  "$KUBECTL" -n opa-system port-forward svc/opa "${OPA_LOCAL_PORT}:8181" >/dev/null 2>&1 &
  local pf=$!
  trap 'kill '"$pf"' 2>/dev/null || true' RETURN
  for _ in $(seq 1 50); do
    curl -fsS "http://localhost:${OPA_LOCAL_PORT}/health" >/dev/null 2>&1 && break
    sleep 0.1
  done
  "$@"
}

# opa_put PATH JSON replaces an OPA data document, e.g. opa_put attestor/pii_models '["a"]'.
opa_put() {
  info "OPA: PUT /v1/data/$1 = $2"
  curl -fsS -X PUT -H 'Content-Type: application/json' \
    "http://localhost:${OPA_LOCAL_PORT}/v1/data/$1" -d "$2"
}

replicas() {
  "$KUBECTL" -n "$NS" get deployment mcp-server -o jsonpath='{.spec.replicas}'
}
