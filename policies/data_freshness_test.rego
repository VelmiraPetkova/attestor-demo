package tests.data_freshness

import data.attestor.data_freshness

contract(models, params) := {
	"resources": [{"type": "semantic-model", "name": m} | some m in models],
	"parameters": params,
}

fresh := {"sales-v3": {"age_seconds": 120}}

test_allows_fresh_model if {
	data_freshness.allow with input as contract(["sales-v3"], {}) with data.attestor.freshness as fresh
}

test_denies_stale_model if {
	stale := {"sales-v3": {"age_seconds": 7200}}
	not data_freshness.allow with input as contract(["sales-v3"], {}) with data.attestor.freshness as stale
	r := data_freshness.reason with input as contract(["sales-v3"], {}) with data.attestor.freshness as stale
	contains(r, "stale semantic models")
}

test_denies_model_without_freshness_data if {
	not data_freshness.allow with input as contract(["orders-v1"], {}) with data.attestor.freshness as fresh
	r := data_freshness.reason with input as contract(["orders-v1"], {}) with data.attestor.freshness as fresh
	contains(r, "no freshness data")
}

test_contract_can_tighten_max_age if {
	not data_freshness.allow with input as contract(["sales-v3"], {"maxAgeSeconds": 60}) with data.attestor.freshness as fresh
}

test_denies_contract_without_models if {
	not data_freshness.allow with input as contract([], {}) with data.attestor.freshness as fresh
}
