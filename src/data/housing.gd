class_name HousingDB
extends RefCounted
## House tiers. A plot starts as an empty lot (tier 0) and climbs when its needs are met.
## `needs` are checked by HousingSys; each entry is a requirement id that the UI can
## explain to the player ("need.<id>"). Tiers from BIG_TIER up are 2x2 manors made by
## four neighbouring houses growing together; `cap` is for the whole building.

const TIERS: Array[Dictionary] = [
	{"key": "house.t0", "sprite": "lot", "variants": 2, "cap": 0, "tax": 0.0, "needs": []},
	{"key": "house.t1", "sprite": "house1", "variants": 3, "cap": 4, "tax": 0.5, "needs": ["road"]},
	{"key": "house.t2", "sprite": "house2", "variants": 3, "cap": 7, "tax": 1.0, "needs": ["water", "food"]},
	{"key": "house.t3", "sprite": "house3", "variants": 3, "cap": 10, "tax": 1.8, "needs": ["market", "health", "safety"]},
	{"key": "house.t4", "sprite": "house4", "variants": 2, "cap": 48, "tax": 2.7, "des": 8,
		"needs": ["edu", "cloth", "religion", "des", "block"]},
	{"key": "house.t5", "sprite": "house5", "variants": 2, "cap": 60, "tax": 3.8, "des": 16,
		"needs": ["variety", "pottery", "culture", "book", "des"]},
	{"key": "house.t6", "sprite": "house6", "variants": 2, "cap": 72, "tax": 5.0,
		"needs": ["comforts"]},
]

## The final two estates have distinct drawings on the same footprint.
const MAX_TIER := 6
const BIG_TIER := 4


static func tier(t: int) -> Dictionary:
	return TIERS[clampi(t, 0, TIERS.size() - 1)]


static func cap(t: int) -> int:
	return int(tier(t)["cap"])


static func tax(t: int) -> float:
	return float(tier(t)["tax"])


static func des_need(t: int) -> int:
	return int(tier(t).get("des", 0))
