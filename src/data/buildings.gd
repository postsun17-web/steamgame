class_name BuildingDB
extends RefCounted
## All building types. Kept as plain dictionaries so balance changes are data edits.

const CATEGORIES: Array[String] = ["housing", "food", "industry", "commerce", "public", "culture", "port"]

const DATA: Array[Dictionary] = [
	# ---- Housing ----------------------------------------------------------------------
	{"id": "house", "cat": "housing", "size": 1, "sprite": "lot", "variants": 2, "cost": 10, "des": 0},
	# ---- Food -------------------------------------------------------------------------
	{"id": "paddy", "cat": "food", "size": 3, "sprite": "paddy", "flat": true, "cost": 80, "upkeep": 2,
		"workers": 4, "place": "fertile", "farm": "paddy", "produce": "rice", "yield_year": 210},
	{"id": "field", "cat": "food", "size": 3, "sprite": "field", "flat": true, "cost": 60, "upkeep": 2,
		"workers": 4, "place": "soil", "farm": "field", "produce": "rice", "yield_year": 130},
	{"id": "fishery", "cat": "food", "size": 2, "sprite": "fishery", "cost": 100, "wood": 10, "upkeep": 3,
		"workers": 4, "place": "shore", "produce": "fish", "cycle_days": 30, "batch": 26, "des": -1, "des_range": 2},
	{"id": "granary", "cat": "food", "size": 2, "sprite": "granary", "cost": 150, "wood": 20, "upkeep": 4,
		"workers": 2, "store_food": 1200, "des": -1, "des_range": 2, "fire": 2},
	# ---- Industry ---------------------------------------------------------------------
	{"id": "lumber", "cat": "industry", "size": 2, "sprite": "lumber", "cost": 80, "upkeep": 3,
		"workers": 4, "place": "near_forest", "produce": "wood", "cycle_days": 30, "batch": 18, "des": -2, "des_range": 3, "fire": 3},
	{"id": "quarry", "cat": "industry", "size": 2, "sprite": "quarry", "cost": 100, "upkeep": 4,
		"workers": 5, "place": "near_rock", "produce": "stone", "cycle_days": 30, "batch": 12, "des": -3, "des_range": 4},
	# ---- Commerce ---------------------------------------------------------------------
	{"id": "market", "cat": "commerce", "size": 2, "sprite": "market", "cost": 120, "wood": 10, "upkeep": 4,
		"workers": 3, "service": "food", "roamer_role": Roles.VENDOR, "store_food": 240, "des": 1, "des_range": 3, "fire": 2},
	{"id": "warehouse", "cat": "commerce", "size": 2, "sprite": "warehouse", "cost": 150, "wood": 20, "upkeep": 4,
		"workers": 2, "store_goods": 800, "des": -2, "des_range": 3, "fire": 2},
	# ---- Public -----------------------------------------------------------------------
	{"id": "well", "cat": "public", "size": 1, "sprite": "well", "cost": 30, "upkeep": 1,
		"radius_service": "water", "radius": Balance.WELL_RADIUS, "needs_road": false, "des": 1, "des_range": 2},
	{"id": "office", "cat": "public", "size": 3, "sprite": "office", "cost": 400, "wood": 40, "stone": 20, "upkeep": 10,
		"workers": 3, "unique": true, "menu": false, "store_food": 600, "store_goods": 600, "des": 5, "des_range": 5},
	# ---- Culture ----------------------------------------------------------------------
	{"id": "garden", "cat": "culture", "size": 1, "sprite": "garden", "variants": 2, "cost": 25, "upkeep": 1,
		"needs_road": false, "des": 3, "des_range": 3},
	# ---- Port -------------------------------------------------------------------------
	{"id": "dock", "cat": "port", "size": 2, "sprite": "dock", "cost": 250, "wood": 30, "upkeep": 6,
		"workers": 2, "place": "pier", "des": -1, "des_range": 2},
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
