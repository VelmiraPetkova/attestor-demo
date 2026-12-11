#!/usr/bin/env bash
# Sends OPA the same input Attestor sends for each guarantee and prints the answer.
# This is how you see *why* a guarantee is allowed or denied.
source "$(dirname "$0")/lib.sh"
command -v jq >/dev/null || { echo "explain.sh needs jq" >&2; exit 1; }

contract_json="$("$KUBECTL" -n "$NS" get agentcontract "$CONTRACT" -o json)"

explain() {
  local name policy input
  while IFS=$'\t' read -r name policy; do
    input="$(jq --arg g "$name" '{input: {
        contract: {name: .metadata.name, namespace: .metadata.namespace, generation: .metadata.generation},
        subject: .spec.subject,
        endpoint: .spec.endpointRef,
        capabilities: (.spec.capabilities // []),
        resources: (.spec.resources // []),
        parameters: (.spec.parameters // {}),
        guarantee: $g}}' <<<"$contract_json")"
    bold "Guarantee $name → POST /v1/data/$policy"
    echo "input:"
    jq '.input' <<<"$input" | sed 's/^/  /'
    echo "OPA answer (allow, reason):"
    curl -fsS -X POST -H 'Content-Type: application/json' \
      "http://localhost:${OPA_LOCAL_PORT}/v1/data/${policy}" -d "$input" \
      | jq '.result | {allow, reason}' | sed 's/^/  /'
    echo
  done < <(jq -r '.spec.guarantees[] | [.name, .policy] | @tsv' <<<"$contract_json")

  bold "Facts in OPA (data.attestor)"
  curl -fsS "http://localhost:${OPA_LOCAL_PORT}/v1/data/attestor/pii_models" | jq -c '{pii_models: .result}' | sed 's/^/  /'
  curl -fsS "http://localhost:${OPA_LOCAL_PORT}/v1/data/attestor/pii_approved" | jq -c '{pii_approved: .result}' | sed 's/^/  /'
  curl -fsS "http://localhost:${OPA_LOCAL_PORT}/v1/data/attestor/freshness" | jq -c '{freshness: .result}' | sed 's/^/  /'
}

with_opa explain
