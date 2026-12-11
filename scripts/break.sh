#!/usr/bin/env bash
# Breaks one guarantee of the contract. Attestor notices within the verification
# interval (2s in this demo) and withdraws the endpoint.
source "$(dirname "$0")/lib.sh"

case "${1:-}" in
  freshness)
    bold "Scenario: the sales data stops loading (data-freshness → PolicyDenied)"
    with_opa opa_put attestor/freshness/sales-v3 '{"age_seconds": 86400}'
    ;;
  pii)
    bold "Scenario: sales-v3 is reclassified as personal data (pii-access → PolicyDenied)"
    with_opa opa_put attestor/pii_models '["customers-v1", "sales-v3"]'
    ;;
  opa)
    bold "Scenario: the policy engine goes down (→ PolicyUnverifiable, fail-closed)"
    "$KUBECTL" -n opa-system scale deployment/opa --replicas=0
    ;;
  identity)
    bold "Scenario: the endpoint starts running as another identity (→ SubjectMismatch)"
    "$KUBECTL" -n "$NS" set serviceaccount deployment/mcp-server intruder
    ;;
  *)
    echo "usage: $0 freshness|pii|opa|identity" >&2
    exit 2
    ;;
esac
info "Watch it with: make watch   (or make logs, make status)"
