package tests.pii_access

import data.attestor.pii_access

models := ["customers-v1"]

approved := ["compliance-agent"]

contract(sa, models) := {
	"subject": {"serviceAccountName": sa},
	"resources": [{"type": "semantic-model", "name": m} | some m in models],
}

test_allows_contract_without_personal_data if {
	pii_access.allow with input as contract("agent-07", ["sales-v3"]) with data.attestor.pii_models as models with data.attestor.pii_approved as approved
}

test_denies_unapproved_agent_on_personal_data if {
	not pii_access.allow with input as contract("agent-07", ["sales-v3", "customers-v1"]) with data.attestor.pii_models as models with data.attestor.pii_approved as approved
	r := pii_access.reason with input as contract("agent-07", ["customers-v1"]) with data.attestor.pii_models as models with data.attestor.pii_approved as approved
	contains(r, "agent-07 may not access personal data")
}

test_allows_approved_agent_on_personal_data if {
	pii_access.allow with input as contract("compliance-agent", ["customers-v1"]) with data.attestor.pii_models as models with data.attestor.pii_approved as approved
}

test_uses_spiffe_id_when_no_service_account if {
	contract_with_id := {
		"subject": {"id": "compliance-agent"},
		"resources": [{"type": "semantic-model", "name": "customers-v1"}],
	}
	pii_access.allow with input as contract_with_id with data.attestor.pii_models as models with data.attestor.pii_approved as approved
}

test_denies_empty_identity_on_personal_data if {
	not pii_access.allow with input as contract("", ["customers-v1"]) with data.attestor.pii_models as models with data.attestor.pii_approved as approved
}

test_marking_a_model_as_personal_data_denies if {
	not pii_access.allow with input as contract("agent-07", ["sales-v3"]) with data.attestor.pii_models as ["sales-v3"] with data.attestor.pii_approved as []
}
