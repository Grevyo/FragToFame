class_name DevSampleData
extends RefCounted
## DEVELOPMENT SAMPLE DATA ONLY.
##
## Fictional placeholder teams for the co-op networking proof ([method CareerWorld.create_dev_world]).
## This is NOT a career database, nothing here is persisted and no simulation produced these
## numbers. Goes when co-op shares the real career (Milestone 15).
## All names are fictional and original.

const NOTICE: String = "Development sample data — no career database exists yet."
const IS_SAMPLE: bool = true


static func teams() -> Array[Dictionary]:
	var list: Array[Dictionary] = [
		{"id": "org_sample_01", "name": "Northbridge Vortex", "region": "Europe North", "tier": "Professional · Tier 2", "ladder": 1712},
		{"id": "org_sample_02", "name": "Crimson Lantern Esports", "region": "Europe West", "tier": "Professional · Tier 1", "ladder": 1954},
		{"id": "org_sample_03", "name": "Atlas Ronin", "region": "Asia Pacific", "tier": "Professional · Tier 1", "ladder": 1890},
		{"id": "org_sample_04", "name": "Kestrel Gaming", "region": "North America", "tier": "Semi-pro · Tier 3", "ladder": 1488},
		{"id": "org_sample_05", "name": "Saltmarsh Union", "region": "Europe North", "tier": "Amateur", "ladder": 1206},
		{"id": "org_sample_06", "name": "Halcyon Drift", "region": "South America", "tier": "Semi-pro · Tier 3", "ladder": 1531},
	]
	return list
