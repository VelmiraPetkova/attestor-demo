# Attestor demo — everything runs in a local kind cluster.
#
#   make demo      create the cluster and install everything (Attestor, OPA, app, contract)
#   make status    show the contract, its guarantees and the endpoint
#   make explain   show what OPA answers for each guarantee of the contract
#   make break SCENARIO=freshness|pii|opa|identity
#   make restore SCENARIO=freshness|pii|opa|identity
#   make reset     restore all scenarios
#   make e2e       run every scenario and assert the outcome (used by CI)
#   make clean     delete the cluster

CLUSTER       ?= attestor-demo
ATTESTOR_REPO ?= https://github.com/VelmiraPetkova/attestor.git
# Branch, tag or commit of Attestor to install. Pin it for a talk.
ATTESTOR_REF  ?= main
OPA_VERSION   ?= 1.4.2

KIND    ?= kind
KUBECTL ?= kubectl
DOCKER  ?= docker

export KUBECTL

.PHONY: demo
demo: cluster images attestor opa app contract ## Create the cluster and install everything
	@echo
	@echo "Demo is up. Try:"
	@echo "  make status"
	@echo "  make logs            # agent client polling the endpoint"
	@echo "  make break SCENARIO=freshness"

.PHONY: cluster
cluster: ## Create the kind cluster if it does not exist
	@if $(KIND) get clusters | grep -qx '$(CLUSTER)'; then \
		echo "kind cluster '$(CLUSTER)' already exists"; \
	else \
		$(KIND) create cluster --name $(CLUSTER); \
	fi
	@$(KUBECTL) config use-context kind-$(CLUSTER) >/dev/null

.PHONY: images
images: ## Build the MCP server and agent client images and load them into kind
	$(DOCKER) build -f mcp-server/Dockerfile -t mcp-server:dev .
	$(DOCKER) build -t agent-client:dev agent-client
	$(KIND) load docker-image mcp-server:dev agent-client:dev --name $(CLUSTER)

.PHONY: attestor-src
attestor-src: ## Fetch Attestor at ATTESTOR_REF into .attestor/
	rm -rf .attestor
	git init -q .attestor
	git -C .attestor remote add origin $(ATTESTOR_REPO)
	git -C .attestor fetch -q --depth 1 origin $(ATTESTOR_REF)
	git -C .attestor checkout -q FETCH_HEAD
	@echo "Attestor at $$(git -C .attestor rev-parse --short HEAD) ($(ATTESTOR_REF))"

.PHONY: attestor
attestor: attestor-src ## Build Attestor from source, load it into kind and install it
	$(DOCKER) build -t attestor:dev .attestor/operator
	$(KIND) load docker-image attestor:dev --name $(CLUSTER)
	$(KUBECTL) apply -k deploy/attestor
	$(KUBECTL) wait --for condition=established --timeout=60s crd/agentcontracts.attestor.io
	$(KUBECTL) -n operator-system rollout restart deployment/operator-controller-manager
	$(KUBECTL) -n operator-system rollout status deployment/operator-controller-manager --timeout=180s

.PHONY: opa
opa: ## Install OPA with the demo policies and facts
	sed 's/OPA_VERSION/$(OPA_VERSION)/' deploy/opa.yaml | $(KUBECTL) apply -f -
	$(KUBECTL) -n opa-system create configmap opa-policies \
		--from-file=policies/pii_access.rego \
		--from-file=policies/data_freshness.rego \
		--from-file=policies/data.json \
		--dry-run=client -o yaml | $(KUBECTL) apply -f -
	$(KUBECTL) -n opa-system rollout restart deployment/opa
	$(KUBECTL) -n opa-system rollout status deployment/opa --timeout=120s

.PHONY: app
app: ## Deploy the MCP server (the agent's endpoint) and the agent client
	$(KUBECTL) apply -f deploy/app.yaml
	$(KUBECTL) -n demo rollout status deployment/mcp-server --timeout=180s
	$(KUBECTL) -n demo rollout status deployment/agent-client --timeout=180s

.PHONY: contract
contract: ## Apply the AgentContract and wait until it is valid
	$(KUBECTL) apply -f deploy/contract.yaml
	$(KUBECTL) -n demo wait agentcontract/sales-agent --for=condition=ContractValid=True --timeout=60s

.PHONY: status
status: ## Show the contract, its guarantees and the endpoint
	@scripts/status.sh

.PHONY: explain
explain: ## Show what OPA answers for each guarantee, with the input Attestor sends
	@scripts/explain.sh

.PHONY: logs
logs: ## Follow the agent client polling the endpoint
	$(KUBECTL) -n demo logs -f deployment/agent-client

.PHONY: watch
watch: ## Watch the contract and the endpoint replicas
	@scripts/watch.sh

.PHONY: break
break: ## Break a guarantee: SCENARIO=freshness|pii|opa|identity
	@scripts/break.sh $(SCENARIO)

.PHONY: restore
restore: ## Restore a guarantee: SCENARIO=freshness|pii|opa|identity
	@scripts/restore.sh $(SCENARIO)

.PHONY: reset
reset: ## Restore every scenario
	@scripts/restore.sh all

.PHONY: test-policies
test-policies: ## Run the Rego unit tests (needs the opa CLI)
	opa test policies -v

.PHONY: e2e
e2e: ## Run every scenario against the running demo and assert the outcome
	@scripts/e2e.sh

.PHONY: clean
clean: ## Delete the kind cluster and the Attestor checkout
	$(KIND) delete cluster --name $(CLUSTER)
	rm -rf .attestor

.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-14s %s\n", $$1, $$2}'
