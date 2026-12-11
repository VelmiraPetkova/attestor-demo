#!/usr/bin/env bash
# Runs every scenario against the running demo and asserts that Attestor withdraws
# the endpoint with the expected reason, then restores it. Used by CI.
source "$(dirname "$0")/lib.sh"
DIR="$(dirname "$0")"
TIMEOUT=60s

wait_reason() {
  "$KUBECTL" -n "$NS" wait "agentcontract/$CONTRACT" --timeout="$TIMEOUT" \
    --for=jsonpath='{.status.conditions[?(@.type=="ContractValid")].reason}'="$1"
}

wait_replicas() {
  "$KUBECTL" -n "$NS" wait deployment/mcp-server --timeout="$TIMEOUT" \
    --for=jsonpath='{.spec.replicas}'="$1"
}

bold "Baseline: contract valid, endpoint serving"
wait_reason AllGuaranteesVerified
original="$(replicas)"
[ "$original" -gt 0 ] || { echo "endpoint has no replicas at baseline" >&2; exit 1; }

bold "Baseline: the agent client gets answers from every replica"
sleep 20
client_logs="$("$KUBECTL" -n "$NS" logs deployment/agent-client --since=18s)"
echo "$client_logs"
ok="$(grep -c '✓' <<<"$client_logs" || true)"
failed="$(grep -c '✗' <<<"$client_logs" || true)"
if [ "$ok" -lt 3 ] || [ "$failed" -gt 0 ]; then
  echo "expected only successful polls while the contract is valid (ok=$ok, failed=$failed)" >&2
  exit 1
fi

declare -A expected=(
  [freshness]=PolicyDenied
  [pii]=PolicyDenied
  [opa]=PolicyUnverifiable
  [identity]=SubjectMismatch
)

for scenario in freshness pii opa identity; do
  echo
  "$DIR/break.sh" "$scenario"
  wait_reason "${expected[$scenario]}"
  wait_replicas 0
  info "withdrawn with ${expected[$scenario]}"

  "$DIR/restore.sh" "$scenario"
  wait_reason AllGuaranteesVerified
  wait_replicas "$original"
  info "restored to $original replicas"
done

echo
bold "All scenarios passed"
