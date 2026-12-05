class_name Roles
extends RefCounted
## Walker roles. The order is the row order of the walker sprite sheet, so the sprite
## generator and the game must agree on it.

enum {
	CITIZEN, WOMAN, FARMER, FISHER, VENDOR, PORTER, WORKER, PHYSICIAN, TEACHER, MONK,
	GUARD, FIREMAN, FOREIGNER, MIGRANT, WATER, OFFICIAL, SPEARMAN, ARCHER, RAIDER, CHILD,
	PERFORMER, GUNNER, REBEL, NOMAD,
	COUNT
}

const IDS: Array[String] = [
	"citizen", "woman", "farmer", "fisher", "vendor", "porter", "worker", "physician",
	"teacher", "monk", "guard", "fireman", "foreigner", "migrant", "water", "official",
	"spearman", "archer", "raider", "child", "performer", "gunner", "rebel", "nomad",
]


static func id_of(role: int) -> String:
	return IDS[role] if role >= 0 and role < IDS.size() else "citizen"
