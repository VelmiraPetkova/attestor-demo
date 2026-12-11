# Guarantee "pii-access": only approved agents may use semantic models that
# contain personal data.
#
# Attestor evaluates it at POST /v1/data/attestor/pii_access with the contract as
# input. It must evaluate to {"allow": bool, "reason": string}.
#
# Facts come from OPA data (see data.json), so the demo can change them at runtime:
#   data.attestor.pii_models    semantic models that contain personal data
#   data.attestor.pii_approved  agents (ServiceAccounts) approved for personal data
package attestor.pii_access

default pii_models := []

pii_models := data.attestor.pii_models

default approved := []

approved := data.attestor.pii_approved

# The agent's identity: the ServiceAccount if set, otherwise the SPIFFE ID.
# Empty or missing identities fall back to "", which is never approved.
default agent := ""

agent := input.subject.serviceAccountName if input.subject.serviceAccountName != ""

agent := input.subject.id if {
	object.get(input.subject, "serviceAccountName", "") == ""
	input.subject.id != ""
}

# Semantic models in the contract that contain personal data.
touched contains r.name if {
	some r in input.resources
	r.type == "semantic-model"
	r.name in pii_models
}

default allow := false

allow if count(touched) == 0

allow if {
	count(touched) > 0
	agent != ""
	agent in approved
}

default reason := "denied"

reason := "contract touches no personal data" if count(touched) == 0

reason := sprintf("%s is approved for personal data in %v", [agent, sort(touched)]) if {
	count(touched) > 0
	allow
}

reason := sprintf("%s may not access personal data in %v", [agent, sort(touched)]) if {
	count(touched) > 0
	not allow
}
