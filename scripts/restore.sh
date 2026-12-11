#!/usr/bin/env bash
# Restores one guarantee (or all). Attestor restores the endpoint to its original
# replica count once every guarantee holds again.
source "$(dirname "$0")/lib.sh"

restore_opa() {
  bold "Restore: policy engine back up"
  "$KUBECTL" -n opa-system scale deployment/opa --replicas=1
  "$KUBECTL" -n opa-system rollout status deployment/opa --timeout=120s
}
restore_freshness() {
  bold "Restore: sales data is fresh again"
  with_opa opa_put attestor/freshness/sales-v3 '{"age_seconds": 120}'
}
restore_pii() {
  bold "Restore: sales-v3 is not personal data"
  with_opa opa_put attestor/pii_models '["customers-v1"]'
}
restore_identity() {
  bold "Restore: endpoint runs as agent-07 again"
  "$KUBECTL" -n "$NS" set serviceaccount deployment/mcp-server agent-07
}

case "${1:-}" in
  freshness) restore_freshness ;;
  pii) restore_pii ;;
  opa) restore_opa ;;
  identity) restore_identity ;;
  all)
    # OPA first: the other restores talk to it.
    restore_opa
    restore_freshness
    restore_pii
    restore_identity
    ;;
  *)
    echo "usage: $0 freshness|pii|opa|identity|all" >&2
    exit 2
    ;;
esac
