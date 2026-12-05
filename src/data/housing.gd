class_name HousingDB
extends RefCounted
## House tiers. A plot starts as an empty lot (tier 0) and climbs when its needs are met.
## `needs` are checked by HousingSys; each entry is a requirement id that the UI can
## explain to the player ("need.<id>").

const TIERS: Array[Dictionary] = [
	{"key": "house.t0", "sprite": "lot", "variants": 2, "cap": 0, "tax": 0.0, "needs": []},
	{"key": "house.t1", "sprite": "house1", "variants": 3, "cap": 4, "tax": 0.5, "needs": ["road"]},
	{"key": "house.t2", "sprite": "house2", "variants": 3, "cap": 7, "tax": 1.0, "needs": ["water", "food"]},
	{"key": "house.t3", "sprite": "house3", "variants": 3, "cap": 10, "tax": 1.8, "needs": ["market", "health", "safety"]},
]

## Highest tier that currently has art and rules; raised as later tiers are added.
const MAX_TIER := 3


static func tier(t: int) -> Dictionary:
	return TIERS[clampi(t, 0, TIERS.size() - 1)]


static func cap(t: int) -> int:
	return int(tier(t)["cap"])


static func tax(t: int) -> float:
	return float(tier(t)["tax"])
