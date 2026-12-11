#!/usr/bin/env bash
# Shows the contract's verdict, the identity check, every guarantee and the endpoint.
source "$(dirname "$0")/lib.sh"

c() { "$KUBECTL" -n "$NS" get agentcontract "$CONTRACT" -o jsonpath="$1"; }

bold "AgentContract $NS/$CONTRACT"
printf '  ContractValid: %s (%s)\n' \
  "$(c '{.status.conditions[?(@.type=="ContractValid")].status}')" \
  "$(c '{.status.conditions[?(@.type=="ContractValid")].reason}')"
printf '  message:       %s\n' "$(c '{.status.conditions[?(@.type=="ContractValid")].message}')"
echo
bold "Identity"
printf '  %s: %s\n' "$(c '{.status.subject.reason}')" "$(c '{.status.subject.message}')"
echo
bold "Guarantees"
c '{range .status.guarantees[*]}  {.name}: verified={.verified} {.reason} — {.message}{"\n"}{end}'
echo
bold "Endpoint (Deployment $NS/mcp-server)"
printf '  replicas: %s   withdrawn by Attestor: %s   original replicas: %s\n' \
  "$(replicas)" "$(c '{.status.endpoint.withdrawn}')" "$(c '{.status.endpoint.originalReplicas}')"
printf '  runs as ServiceAccount: %s\n' \
  "$("$KUBECTL" -n "$NS" get deployment mcp-server -o jsonpath='{.spec.template.spec.serviceAccountName}')"
