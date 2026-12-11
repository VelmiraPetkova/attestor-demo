#!/usr/bin/env bash
# Prints the contract verdict and the endpoint replicas every second.
source "$(dirname "$0")/lib.sh"
while true; do
  status="$("$KUBECTL" -n "$NS" get agentcontract "$CONTRACT" \
    -o jsonpath='{.status.conditions[?(@.type=="ContractValid")].status}' 2>/dev/null || echo "?")"
  reason="$("$KUBECTL" -n "$NS" get agentcontract "$CONTRACT" \
    -o jsonpath='{.status.conditions[?(@.type=="ContractValid")].reason}' 2>/dev/null || echo "?")"
  printf '%s  ContractValid=%-5s %-24s replicas=%s\n' "$(date +%H:%M:%S)" "$status" "$reason" \
    "$(replicas 2>/dev/null || echo ?)"
  sleep 1
done
