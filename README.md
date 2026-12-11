# attestor-demo

Live demo for [Attestor](https://github.com/VelmiraPetkova/attestor), a Kubernetes
operator that keeps an AI agent's capability endpoint available only while its
`AgentContract` holds, and withdraws it (fail-closed) the moment a guarantee is
denied or cannot be verified.

Attestor itself knows nothing about this demo: the demo installs Attestor like any
user would and points a contract at its own MCP server.

## Scenario

Agent `agent-07` queries a sales semantic model through an MCP server. Its
`AgentContract` ([deploy/contract.yaml](deploy/contract.yaml)) says:

- the endpoint must run as ServiceAccount `agent-07` (checked by Attestor itself);
- **pii-access**: the agent may only use personal data if it is approved for it;
- **data-freshness**: the data behind `sales-v3` must be fresh.

The two guarantees are Rego policies in OPA ([policies/](policies)). Every 2 seconds
Attestor sends OPA the contract and asks each policy for `{allow, reason}`. The agent
client polls the endpoint every 3 seconds, so you see it go dark and come back.

```
 agent-client ──► mcp-server (Deployment, runs as agent-07)
                      ▲  scale 0 ⇄ original replicas
                      │
                  Attestor ──► OPA  (pii_access, data_freshness + facts)
                      │
                AgentContract demo/sales-agent
```

## Prerequisites

Docker, [kind](https://kind.sigs.k8s.io/), kubectl, make, curl and jq.
Optional: the [opa CLI](https://www.openpolicyagent.org/docs/latest/#running-opa) for
`make test-policies`.

## Run it

```bash
make demo        # kind cluster + Attestor (built from source) + OPA + app + contract
```

The first run takes a few minutes (it builds Attestor and two Python images).
`ATTESTOR_REF=<branch|tag|commit>` installs a specific Attestor version.

Open two extra terminals:

```bash
make watch       # contract verdict and endpoint replicas, every second
make logs        # the agent client: ✓ answers, ✗ connection refused
```

Then look around:

```bash
make status      # verdict, identity check, every guarantee, endpoint state
make explain     # the exact input Attestor sends OPA and OPA's answer per guarantee
```

## Break it

Each scenario breaks one thing. Attestor withdraws the endpoint within ~2 seconds and
restores it, with its original replica count, once you restore.

| Scenario | What happens | Expected reason |
|---|---|---|
| `freshness` | the sales data is marked as a day old in OPA | `PolicyDenied` |
| `pii` | `sales-v3` is reclassified as personal data in OPA | `PolicyDenied` |
| `opa` | OPA is scaled to 0: nothing can verify the contract | `PolicyUnverifiable` |
| `identity` | the MCP server starts running as ServiceAccount `intruder` | `SubjectMismatch` |

```bash
make break SCENARIO=freshness
make status          # data-freshness: verified=false, PolicyDenied — stale semantic models ...
make explain         # see the input and OPA's reason
make restore SCENARIO=freshness

make reset           # restore everything
```

`freshness` and `pii` change OPA's **facts** at runtime through its REST API, not the
contract and not the policies. That is the point: the contract was never re-applied,
yet the endpoint was withdrawn because a guarantee stopped holding.

## How the policies are tested

1. **Unit tests** (no cluster): [policies/*_test.rego](policies) cover allow, deny and
   edge cases of each policy. Run them with `make test-policies` (needs the opa CLI).
2. **Against the running demo**: `make explain` builds the same input Attestor builds
   from the contract and asks OPA directly, so you can see what each policy answers and
   why.
3. **End to end**: `make e2e` runs all four scenarios and asserts the reason and the
   replica count after each break and restore.

CI ([.github/workflows/demo.yml](.github/workflows/demo.yml)) runs 1 and 3 on every
push: policy tests, then the full demo in kind.

## Layout

| Path | What it is |
|---|---|
| `policies/` | Demo Rego policies, their tests and the facts (`data.json`) |
| `deploy/` | Manifests: OPA, the app (MCP server, agent client, ServiceAccounts), the contract, Attestor overlay |
| `scripts/` | status, explain, watch, break, restore, e2e |
| `mcp-server/` | Minimal MCP server: `semantic_query` tool over DuckDB |
| `agent-client/` | MCP poll client that shows the live endpoint state |
| `model/` | Synthetic sales data and the concept→SQL mapping (baked into the MCP server image) |

## Clean up

```bash
make clean
```

## License

Apache 2.0, see [LICENSE](LICENSE).
