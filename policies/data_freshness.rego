# Guarantee "data-freshness": every semantic model in the contract must have
# fresh data behind it.
#
# Attestor evaluates it at POST /v1/data/attestor/data_freshness.
#
# Facts come from OPA data (see data.json):
#   data.attestor.freshness[<model>].age_seconds   age of the newest data load
# The allowed age defaults to 3600s and can be set per contract with
# spec.parameters.maxAgeSeconds.
package attestor.data_freshness

default freshness := {}

freshness := data.attestor.freshness

max_age := object.get(input, ["parameters", "maxAgeSeconds"], 3600)

models contains r.name if {
	some r in input.resources
	r.type == "semantic-model"
}

unknown contains m if {
	some m in models
	not freshness[m]
}

stale contains m if {
	some m in models
	freshness[m].age_seconds > max_age
}

default allow := false

allow if {
	count(models) > 0
	count(unknown) == 0
	count(stale) == 0
}

default reason := "all semantic models are fresh"

reason := "contract names no semantic model" if count(models) == 0

reason := sprintf("no freshness data for %v", [sort(unknown)]) if count(unknown) > 0

reason := sprintf("stale semantic models (max %vs): %v", [max_age, sort(stale)]) if {
	count(unknown) == 0
	count(stale) > 0
}
