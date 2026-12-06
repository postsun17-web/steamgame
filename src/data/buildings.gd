class_name BuildingDB
extends RefCounted
## All building types. Kept as plain dictionaries so balance changes are data edits.

const CATEGORIES: Array[String] = ["housing", "food", "industry", "commerce", "public", "culture", "defense", "port"]

const DATA: Array[Dictionary] = [
	# ---- Housing ----------------------------------------------------------------------
	{"id": "house", "cat": "housing", "size": 1, "sprite": "lot", "variants": 2, "cost": 10, "house": true},
	{"id": "manor", "cat": "housing", "size": 2, "sprite": "house4", "variants": 2, "cost": 40, "house": true, "menu": false},
	# ---- Food -------------------------------------------------------------------------
	{"id": "paddy", "cat": "food", "size": 3, "sprite": "paddy", "flat": true, "cost": 80, "upkeep": 2,
		"workers": 4, "place": "fertile", "farm": "paddy", "produce": "rice", "yield_year": 210},
	{"id": "field", "cat": "food", "size": 3, "sprite": "field", "flat": true, "cost": 60, "upkeep": 2,
		"workers": 4, "place": "soil", "farm": "field", "produce": "rice", "yield_year": 130},
	{"id": "orchard", "cat": "food", "size": 2, "sprite": "orchard", "cost": 90, "upkeep": 2,
		"workers": 3, "place": "soil", "farm": "orchard", "produce": "fruit", "yield_year": 90, "des": 1, "des_range": 2},
	{"id": "ranch", "cat": "food", "size": 3, "sprite": "ranch", "cost": 140, "wood": 10, "upkeep": 3,
		"workers": 4, "produce": "meat", "cycle_days": 30, "batch": 14, "des": -1, "des_range": 2},
	{"id": "fishery", "cat": "food", "size": 2, "sprite": "fishery", "cost": 100, "wood": 10, "upkeep": 3,
		"workers": 4, "place": "shore", "produce": "fish", "cycle_days": 30, "batch": 26, "des": -1, "des_range": 2},
	{"id": "fishmarket", "cat": "food", "size": 2, "sprite": "fishmarket", "cost": 90, "wood": 8, "upkeep": 3,
		"workers": 2, "place": "shore", "service": "food", "roamer_role": Roles.VENDOR, "sells": ["fish"],
		"store_food": 160, "fire": 1},
	{"id": "granary", "cat": "food", "size": 2, "sprite": "granary", "cost": 150, "wood": 20, "upkeep": 4,
		"workers": 2, "store_food": 1600, "accept": ["rice"], "des": -1, "des_range": 2, "fire": 2},
	{"id": "foodstore", "cat": "food", "size": 2, "sprite": "foodstore", "cost": 180, "wood": 25, "upkeep": 4,
		"workers": 2, "store_food": 1000, "des": -1, "des_range": 2, "fire": 2},
	# ---- Industry ---------------------------------------------------------------------
	{"id": "lumber", "cat": "industry", "size": 2, "sprite": "lumber", "cost": 80, "upkeep": 3,
		"workers": 4, "place": "near_forest", "produce": "wood", "cycle_days": 30, "batch": 18, "des": -2, "des_range": 3, "fire": 3},
	{"id": "quarry", "cat": "industry", "size": 2, "sprite": "quarry", "cost": 100, "upkeep": 4,
		"workers": 5, "place": "near_rock", "produce": "stone", "cycle_days": 30, "batch": 12, "des": -3, "des_range": 4,
		"pollute": 3, "pollute_range": 3},
	{"id": "ironmine", "cat": "industry", "size": 2, "sprite": "ironmine", "cost": 160, "wood": 15, "upkeep": 5,
		"workers": 6, "place": "near_rock", "produce": "iron", "cycle_days": 30, "batch": 10, "des": -4, "des_range": 4,
		"pollute": 4, "pollute_range": 3},
	{"id": "smithy", "cat": "industry", "size": 2, "sprite": "smithy", "cost": 180, "stone": 10, "upkeep": 5,
		"workers": 4, "produce": "tools", "cycle_days": 30, "batch": 6, "consume": "iron", "consume_n": 6,
		"des": -3, "des_range": 3, "pollute": 5, "pollute_range": 3, "fire": 5},
	{"id": "carpentry", "cat": "industry", "size": 2, "sprite": "carpentry", "cost": 120, "upkeep": 4,
		"workers": 4, "produce": "materials", "cycle_days": 30, "batch": 10, "consume": "wood", "consume_n": 8,
		"des": -1, "des_range": 2, "fire": 3},
	{"id": "pottery", "cat": "industry", "size": 2, "sprite": "pottery", "cost": 150, "stone": 5, "upkeep": 4,
		"workers": 4, "produce": "pottery", "cycle_days": 30, "batch": 8, "consume": "wood", "consume_n": 4,
		"des": -2, "des_range": 3, "pollute": 3, "pollute_range": 2, "fire": 5},
	{"id": "weaver", "cat": "industry", "size": 2, "sprite": "weaver", "cost": 150, "wood": 10, "upkeep": 4,
		"workers": 5, "produce": "cloth", "cycle_days": 30, "batch": 8, "des": -2, "des_range": 2, "fire": 2},
	{"id": "papermill", "cat": "industry", "size": 2, "sprite": "papermill", "cost": 140, "wood": 10, "upkeep": 4,
		"workers": 4, "place": "shore", "produce": "paper", "cycle_days": 30, "batch": 8, "consume": "wood", "consume_n": 4,
		"des": -1, "des_range": 2, "fire": 2},
	# ---- Commerce ---------------------------------------------------------------------
	{"id": "market", "cat": "commerce", "size": 2, "sprite": "market", "cost": 120, "wood": 10, "upkeep": 4,
		"workers": 3, "service": "food", "roamer_role": Roles.VENDOR, "sells": ["rice", "fish", "meat", "fruit"],
		"store_food": 240, "des": -3, "des_range": 2, "fire": 2},
	{"id": "shop", "cat": "commerce", "size": 1, "sprite": "shop", "cost": 60, "wood": 5, "upkeep": 2,
		"workers": 2, "service": "goods", "roamer_role": Roles.VENDOR, "sells": ["cloth", "pottery"],
		"store_goods": 60, "des": 1, "des_range": 2, "fire": 2},
	{"id": "tavern", "cat": "commerce", "size": 2, "sprite": "tavern", "cost": 100, "wood": 10, "upkeep": 3,
		"workers": 3, "service": "fun", "roamer_role": Roles.WOMAN, "des": 1, "des_range": 2, "fire": 3},
	{"id": "warehouse", "cat": "commerce", "size": 2, "sprite": "warehouse", "cost": 150, "wood": 20, "upkeep": 4,
		"workers": 2, "store_goods": 800, "des": -2, "des_range": 3, "fire": 2},
	{"id": "depot", "cat": "commerce", "size": 3, "sprite": "depot", "cost": 320, "wood": 40, "stone": 10, "upkeep": 8,
		"workers": 4, "store_goods": 2400, "des": -3, "des_range": 3, "fire": 3},
	# ---- Public -----------------------------------------------------------------------
	{"id": "well", "cat": "public", "size": 1, "sprite": "well", "cost": 30, "upkeep": 1,
		"radius_service": "water", "radius": Balance.WELL_RADIUS, "needs_road": false, "des": 1, "des_range": 2},
	{"id": "reservoir", "cat": "public", "size": 3, "sprite": "reservoir", "cost": 220, "stone": 25, "upkeep": 5,
		"radius_service": "water", "radius": Balance.RESERVOIR_RADIUS, "needs_road": false, "des": 2, "des_range": 3},
	{"id": "canal", "cat": "public", "size": 1, "sprite": "canal", "variants": 3, "flat": true, "cost": 12, "stone": 1,
		"needs_road": false, "effect": "canal"},
	{"id": "clinic", "cat": "public", "size": 2, "sprite": "clinic", "cost": 160, "wood": 10, "upkeep": 5,
		"workers": 3, "service": "health", "roamer_role": Roles.PHYSICIAN, "des": 1, "des_range": 2, "fire": 1},
	{"id": "firehouse", "cat": "public", "size": 1, "sprite": "firehouse", "cost": 70, "wood": 5, "upkeep": 3,
		"workers": 3, "service": "fire", "roamer_role": Roles.FIREMAN},
	{"id": "guardpost", "cat": "public", "size": 1, "sprite": "guardpost", "cost": 80, "wood": 5, "upkeep": 3,
		"workers": 3, "service": "safety", "roamer_role": Roles.GUARD, "fire": 1},
	{"id": "office", "cat": "public", "size": 3, "sprite": "office", "cost": 400, "wood": 40, "stone": 20, "upkeep": 10,
		"workers": 3, "unique": true, "menu": false, "store_food": 600, "store_goods": 600, "des": 5, "des_range": 5},
	{"id": "taxoffice", "cat": "public", "size": 2, "sprite": "taxoffice", "cost": 200, "wood": 15, "stone": 5, "upkeep": 5,
		"workers": 3, "service": "tax", "roamer_role": Roles.OFFICIAL, "des": 1, "des_range": 2, "fire": 1},
	{"id": "roadoffice", "cat": "public", "size": 1, "sprite": "roadoffice", "cost": 90, "wood": 5, "upkeep": 3,
		"workers": 2, "radius_service": "roads", "radius": Balance.ROAD_OFFICE_RADIUS, "fire": 1},
	# ---- Culture ----------------------------------------------------------------------
	{"id": "school", "cat": "culture", "size": 2, "sprite": "school", "cost": 150, "wood": 15, "upkeep": 4,
		"workers": 2, "service": "edu", "roamer_role": Roles.TEACHER, "des": 2, "des_range": 3, "fire": 1},
	{"id": "library", "cat": "culture", "size": 2, "sprite": "library", "cost": 220, "wood": 25, "upkeep": 6,
		"workers": 2, "service": "book", "roamer_role": Roles.TEACHER, "supply": "paper", "supply_n": 2,
		"des": 3, "des_range": 3, "fire": 3},
	{"id": "temple", "cat": "culture", "size": 3, "sprite": "temple", "cost": 380, "wood": 40, "stone": 20, "upkeep": 8,
		"workers": 3, "service": "religion", "roamer_role": Roles.MONK, "des": 4, "des_range": 5, "fire": 2},
	{"id": "pagoda", "cat": "culture", "size": 1, "sprite": "pagoda", "cost": 200, "stone": 30, "upkeep": 2,
		"needs_road": false, "effect": "monument", "des": 8, "des_range": 6},
	{"id": "garden", "cat": "culture", "size": 1, "sprite": "garden", "variants": 2, "cost": 25, "upkeep": 1,
		"needs_road": false, "des": 3, "des_range": 3},
	{"id": "park", "cat": "culture", "size": 2, "sprite": "park", "cost": 80, "upkeep": 2,
		"needs_road": false, "des": 5, "des_range": 4},
	{"id": "theatre", "cat": "culture", "size": 2, "sprite": "theatre", "cost": 240, "wood": 30, "upkeep": 7,
		"workers": 4, "service": "culture", "roamer_role": Roles.PERFORMER, "des": 3, "des_range": 3, "fire": 3},
	{"id": "plaza", "cat": "culture", "size": 3, "sprite": "plaza", "cost": 300, "stone": 20, "upkeep": 4,
		"effect": "festival", "des": 4, "des_range": 4},
	# ---- Defence ----------------------------------------------------------------------
	{"id": "wall", "cat": "defense", "size": 1, "sprite": "wall", "cost": 14, "stone": 2,
		"needs_road": false, "effect": "wall", "hp": 90},
	{"id": "gate", "cat": "defense", "size": 1, "sprite": "gate", "cost": 60, "wood": 4, "stone": 6,
		"place": "road", "needs_road": false, "effect": "gate", "hp": 70},
	{"id": "tower", "cat": "defense", "size": 1, "sprite": "tower", "cost": 120, "wood": 6, "stone": 12, "upkeep": 3,
		"workers": 2, "needs_road": false, "effect": "tower", "hp": 110},
	{"id": "beacon", "cat": "defense", "size": 1, "sprite": "beacon", "cost": 90, "stone": 8, "upkeep": 2,
		"workers": 1, "needs_road": false, "effect": "beacon", "hp": 60},
	{"id": "barracks", "cat": "defense", "size": 3, "sprite": "barracks", "cost": 360, "wood": 30, "stone": 10, "upkeep": 8,
		"workers": 4, "effect": "barracks", "des": -2, "des_range": 3, "fire": 1},
	{"id": "armory", "cat": "defense", "size": 2, "sprite": "armory", "cost": 200, "wood": 10, "stone": 10, "upkeep": 5,
		"workers": 4, "produce": "weapons", "cycle_days": 30, "batch": 6, "consume": "iron", "consume_n": 4,
		"des": -3, "des_range": 3, "pollute": 4, "pollute_range": 3, "fire": 5},
	{"id": "camp", "cat": "defense", "size": 2, "sprite": "camp", "cost": 140, "wood": 10, "upkeep": 3,
		"effect": "camp", "garrison": 12, "des": -1, "des_range": 2},
	# ---- Port -------------------------------------------------------------------------
	{"id": "dock", "cat": "port", "size": 2, "sprite": "dock", "cost": 250, "wood": 30, "upkeep": 6,
		"workers": 2, "place": "pier", "des": -3, "des_range": 2},
	{"id": "shipyard", "cat": "port", "size": 3, "sprite": "shipyard", "cost": 400, "wood": 40, "upkeep": 8,
		"workers": 6, "place": "shore", "effect": "shipyard", "des": -2, "des_range": 3, "fire": 2},
	{"id": "tradepost", "cat": "port", "size": 2, "sprite": "tradepost", "cost": 220, "wood": 20, "upkeep": 5,
		"workers": 3, "effect": "tradepost", "des": 1, "des_range": 2, "fire": 1},
]

static var _defs: Dictionary = {}
static var _order: Array[String] = []


static func _load() -> void:
	if not _defs.is_empty():
		return
	for d in DATA:
		var def := BuildingDef.new()
		for k in d:
			def.set(k, d[k])
		_defs[def.id] = def
		_order.append(def.id)


static func get_def(id: String) -> BuildingDef:
	_load()
	return _defs.get(id) as BuildingDef


static func has(id: String) -> bool:
	_load()
	return _defs.has(id)


static func ids() -> Array[String]:
	_load()
	return _order


static func in_category(cat: String) -> Array[BuildingDef]:
	_load()
	var out: Array[BuildingDef] = []
	for id in _order:
		var def: BuildingDef = _defs[id]
		if def.cat == cat and def.menu:
			out.append(def)
	return out
