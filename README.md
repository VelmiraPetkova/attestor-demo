# attestor-demo

Live demo for [Attestor](https://github.com/VelmiraPetkova/attestor), a Kubernetes
operator that keeps an AI agent's capability endpoint available only while its
`AgentContract` holds, and withdraws it (fail-closed) the moment a guarantee is
denied or cannot be verified.

This repository holds everything that is specific to the demo. Attestor itself
knows nothing about it: the demo installs Attestor and points a contract at its own
MCP server.

## Scenario

An agent queries a sales semantic model through an MCP server. Its `AgentContract`
requires two guarantees (PII access and data freshness). The agent client polls the
endpoint every few seconds, so the audience sees the endpoint go dark and come back
as the contract breaks and recovers.

## Layout

| Path | What it is |
|---|---|
| `mcp-server/` | Minimal MCP server: `semantic_query` tool over DuckDB |
| `agent-client/` | Thin MCP poll client that shows the live endpoint state |
| `model/` | Synthetic sales data and the concept→SQL mapping |
| `deploy/` | Kubernetes manifests: MCP server, agent client, `AgentContract` |
| `policy-verifier/` | Legacy stub verifier from the first prototype (to be replaced by OPA) |
| `reset.sh` | Resets the demo to the happy path |

## Status

Work in progress. The files moved here from the Attestor repository with their
history. The demo is being migrated to Attestor's generic, OPA-backed controller:

- [ ] OPA with the demo policies (`pii_access`, `data_freshness`)
- [ ] kind cluster config and `make demo` that installs a pinned Attestor release
- [ ] Break/restore scripts: policy denies, OPA goes down, agent identity changes
- [ ] Remove `policy-verifier/`

## License

Apache 2.0, see [LICENSE](LICENSE).
