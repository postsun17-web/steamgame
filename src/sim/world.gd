class_name World
extends RefCounted
## The whole simulation state plus construction rules. No rendering or node code here:
## the view listens to the signals and reads the public fields.

signal tile_changed(x: int, y: int)
signal building_added(b: Building)
signal building_removed(b: Building)
signal building_changed(b: Building)
signal walker_added(wk: Walker)
signal walker_removed(wk: Walker)
signal notice(kind: String, key: String, args: Array, tile: Vector2i)
signal day_passed
signal month_passed
signal year_passed

const SAVE_VERSION := 1

# ---- Setup ----------------------------------------------------------------------------
var setting_id: String = "korea_silla"
var mode: String = "free"            # campaign | free | sandbox | challenge
var difficulty: int = 1              # 0 easy, 1 normal, 2 hard
var city_name: String = ""
var map_kind: String = "harbor"
var map_seed: int = 0

# ---- Map ------------------------------------------------------------------------------
var w: int = 0
var h: int = 0
var terrain: PackedByteArray
var fert: PackedByteArray            # 0 poor, 1 normal, 2 fertile
var nat: PackedByteArray             # variant of the tree / peak drawn on the tile
var road: PackedByteArray            # Terrain.ROAD_*
var bmap: PackedInt32Array           # building id per tile, 0 = none
var des: PackedInt32Array            # desirability (land value)
var water_cov: PackedByteArray       # number of wells reaching the tile
var entry: Vector2i = Vector2i(-1, -1)
var start: Vector2i = Vector2i(-1, -1)

# ---- Entities -------------------------------------------------------------------------
var buildings: Dictionary = {}       # id -> Building
var walkers: Array[Walker] = []
var next_bid: int = 1
var next_wid: int = 1

# ---- Time -----------------------------------------------------------------------------
var tick: int = 0
var day: int = 1
var month: int = 4
var year: int = 828
var rng := RandomNumberGenerator.new()

# ---- City -----------------------------------------------------------------------------
var money: int = Balance.START_MONEY
var tax_rate: int = Balance.BASE_TAX_RATE
var wage: int = Balance.WAGE_DEFAULT
var sentiment: float = Balance.START_SENTIMENT
var labor_priority: Array[String] = ["food", "commerce", "public", "port", "industry", "culture", "housing"]

# Cached statistics, refreshed daily.
var pop: int = 0
var housing_cap: int = 0
var workforce: int = 0
var employed: int = 0
var jobs: int = 0

# Money book for the running month and the last finished one: category -> coins.
var ledger: Dictionary = {}
var last_ledger: Dictionary = {}
var history: Array[Dictionary] = []  # one snapshot per month
var chronicle: Array[Dictionary] = []

# ---- Internal -------------------------------------------------------------------------
var astar := AStarGrid2D.new()
var road_version: int = 0
var comp: PackedInt32Array           # road connected-component labels
var comp_version: int = -1
var layout_dirty: bool = true        # desirability / well coverage need a recompute
var labor_dirty: bool = true
var undo_stack: Array[Dictionary] = []
var sandbox: bool = false


# =======================================================================================
# Map basics
# =======================================================================================

func init_map(pw: int, ph: int) -> void:
	w = pw
	h = ph
	var n := w * h
	terrain = PackedByteArray()
	terrain.resize(n)
	fert = PackedByteArray()
	fert.resize(n)
	nat = PackedByteArray()
	nat.resize(n)
	road = PackedByteArray()
	road.resize(n)
	bmap = PackedInt32Array()
	bmap.resize(n)
	des = PackedInt32Array()
	des.resize(n)
	water_cov = PackedByteArray()
	water_cov.resize(n)
	_init_astar()


func _init_astar() -> void:
	astar = AStarGrid2D.new()
	astar.region = Rect2i(0, 0, w, h)
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	astar.fill_solid_region(Rect2i(0, 0, w, h), true)
	for i in w * h:
		if road[i] != 0:
			astar.set_point_solid(Vector2i(i % w, i / w), false)


func inb(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func idx(x: int, y: int) -> int:
	return y * w + x


func terrain_at(x: int, y: int) -> int:
	return terrain[y * w + x] if inb(x, y) else Terrain.DEEP


func road_at(x: int, y: int) -> int:
	return road[y * w + x] if inb(x, y) else 0


func building_at(x: int, y: int) -> Building:
	if not inb(x, y):
		return null
	var id := bmap[y * w + x]
	return buildings.get(id) as Building if id != 0 else null


func is_free_land(x: int, y: int) -> bool:
	if not inb(x, y):
		return false
	var i := y * w + x
	return Terrain.is_buildable(terrain[i]) and road[i] == 0 and bmap[i] == 0


## Connected-component id of a road tile (0 = not a road). Recomputed lazily after the
## road network changes.
func road_comp(x: int, y: int) -> int:
	if not inb(x, y):
		return 0
	if comp_version != road_version:
		_label_components()
	return comp[y * w + x]


func connected(a: Vector2i, b: Vector2i) -> bool:
	var ca := road_comp(a.x, a.y)
	return ca != 0 and ca == road_comp(b.x, b.y)


## True when the tile's road network reaches the city entry.
func linked_to_entry(t: Vector2i) -> bool:
	return entry.x >= 0 and connected(t, entry)


func _label_components() -> void:
	comp_version = road_version
	comp = PackedInt32Array()
	comp.resize(w * h)
	var label := 0
	var stack: Array[int] = []
	for start_i in w * h:
		if road[start_i] == 0 or comp[start_i] != 0:
			continue
		label += 1
		comp[start_i] = label
		stack.append(start_i)
		while not stack.is_empty():
			var i: int = stack.pop_back()
			var x := i % w
			var y := i / w
			if x > 0 and road[i - 1] != 0 and comp[i - 1] == 0:
				comp[i - 1] = label
				stack.append(i - 1)
			if x < w - 1 and road[i + 1] != 0 and comp[i + 1] == 0:
				comp[i + 1] = label
				stack.append(i + 1)
			if y > 0 and road[i - w] != 0 and comp[i - w] == 0:
				comp[i - w] = label
				stack.append(i - w)
			if y < h - 1 and road[i + w] != 0 and comp[i + w] == 0:
				comp[i + w] = label
				stack.append(i + w)


## Road path between two road tiles (inclusive). Empty when unreachable.
func road_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not inb(from.x, from.y) or not inb(to.x, to.y):
		return []
	if road[idx(from.x, from.y)] == 0 or road[idx(to.x, to.y)] == 0:
		return []
	return astar.get_id_path(from, to)


# =======================================================================================
# Stock
# =======================================================================================

func stock(good: String) -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.def.is_storage() and not b.def.service == "food":
			n += b.stored(good)
	return n


func food_total() -> int:
	var n := 0
	for b: Building in buildings.values():
		if b.def.store_food > 0:
			n += b.stored_food()
	return n


## Removes up to `amount` of a good from the city's storages; returns what was taken.
func take_stock(good: String, amount: int) -> int:
	var left := amount
	for b: Building in buildings.values():
		if left <= 0:
			break
		if b.def.is_storage() and b.def.service != "food":
			left -= b.take(good, left)
	return amount - left


## Puts goods into any storage with room (used for start supplies and trade).
func give_stock(good: String, amount: int) -> int:
	var left := amount
	for b: Building in buildings.values():
		if left <= 0:
			break
		if b.def.is_storage() and b.def.service != "food":
			left -= b.add(good, left)
	return amount - left


func can_afford(coins: int, wood: int = 0, stone: int = 0) -> bool:
	if sandbox:
		return true
	if coins > 0 and money - coins < Balance.DEBT_LIMIT:
		return false
	if wood > 0 and stock("wood") < wood:
		return false
	if stone > 0 and stock("stone") < stone:
		return false
	return true


func spend(coins: int, category: String, wood: int = 0, stone: int = 0) -> void:
	if sandbox:
		return
	if coins != 0:
		money -= coins
		ledger[category] = int(ledger.get(category, 0)) - coins
	if wood > 0:
		take_stock("wood", wood)
	if stone > 0:
		take_stock("stone", stone)


func earn(coins: int, category: String) -> void:
	if coins == 0:
		return
	money += coins
	ledger[category] = int(ledger.get(category, 0)) + coins


# =======================================================================================
# Construction
# =======================================================================================

## Returns "" when the building may be placed with its top corner at (x, y), otherwise
## the translation key of the reason.
func can_place(def: BuildingDef, x: int, y: int) -> String:
	var n := def.size
	if not inb(x, y) or not inb(x + n - 1, y + n - 1):
		return "err.out_of_map"
	if def.unique:
		for b: Building in buildings.values():
			if b.def_id == def.id:
				return "err.unique"
	var fert_sum := 0
	for j in n:
		for i in n:
			var k := (y + j) * w + x + i
			if bmap[k] != 0 or road[k] != 0:
				return "err.occupied"
			var t := terrain[k]
			if def.place == "pier":
				if t != Terrain.SHALLOW and t != Terrain.RIVER:
					return "err.need_shallow"
			elif def.place == "fertile" or def.place == "soil":
				if t != Terrain.GRASS:
					return "err.need_grass" if not Terrain.is_water(t) and t != Terrain.FOREST else ("err.water" if Terrain.is_water(t) else "err.forest")
				fert_sum += fert[k]
			else:
				if t == Terrain.FOREST:
					return "err.forest"
				if not Terrain.is_buildable(t):
					return "err.water" if Terrain.is_water(t) else "err.rock"
	match def.place:
		"fertile":
			if fert_sum < n * n * 1.3:
				return "err.need_fertile"
		"shore":
			if not _ring_has(x, y, n, 1, func(t: int) -> bool: return Terrain.is_water(t), 1):
				return "err.need_shore"
		"pier":
			if not _ring_has(x, y, n, 1, func(t: int) -> bool: return Terrain.is_land(t), 1):
				return "err.need_coast"
		"near_forest":
			if not _ring_has(x, y, n, 3, func(t: int) -> bool: return t == Terrain.FOREST, 3):
				return "err.need_forest"
		"near_rock":
			if not _ring_has(x, y, n, 2, func(t: int) -> bool: return t == Terrain.ROCK, 1):
				return "err.need_rock"
	return ""


## True when at least `need` tiles within `r` tiles of the footprint satisfy `test`.
func _ring_has(x: int, y: int, n: int, r: int, test: Callable, need: int) -> bool:
	var found := 0
	for j in range(y - r, y + n + r):
		for i in range(x - r, x + n + r):
			if i >= x and i < x + n and j >= y and j < y + n:
				continue
			if not inb(i, j):
				continue
			# Orthogonal reach only for r == 1 so corners do not count as "touching".
			if r == 1 and (i < x or i >= x + n) and (j < y or j >= y + n):
				continue
			if test.call(terrain[j * w + i]):
				found += 1
				if found >= need:
					return true
	return false


## Soil quality 0..1 of a farm footprint, used to scale harvests.
func soil_quality(b: Building) -> float:
	var s := 0
	var n := b.def.size
	for j in n:
		for i in n:
			s += fert[(b.y + j) * w + b.x + i]
	return clampf(float(s) / float(n * n * 2), 0.25, 1.0)


func place(def_id: String, x: int, y: int, free: bool = false, record_undo: bool = true) -> Building:
	var def := BuildingDB.get_def(def_id)
	if def == null or can_place(def, x, y) != "":
		return null
	if not free:
		if not can_afford(def.cost, def.wood, def.stone):
			return null
		spend(def.cost, "build", def.wood, def.stone)
	var b := Building.new()
	b.id = next_bid
	next_bid += 1
	b.def_id = def_id
	b.def = def
	b.x = x
	b.y = y
	b.built_tick = tick
	b.variant = rng.randi() % maxi(1, def.variants)
	buildings[b.id] = b
	for j in def.size:
		for i in def.size:
			bmap[(y + j) * w + x + i] = b.id
	refresh_access(b)
	layout_dirty = true
	labor_dirty = true
	building_added.emit(b)
	if record_undo and not free:
		_push_undo({"type": "build", "id": b.id, "cost": def.cost, "wood": def.wood, "stone": def.stone})
	return b


func remove_building(b: Building, refund: float = Balance.REFUND_RATIO) -> void:
	if b == null or not buildings.has(b.id):
		return
	for j in b.def.size:
		for i in b.def.size:
			bmap[(b.y + j) * w + b.x + i] = 0
	buildings.erase(b.id)
	if refund > 0.0 and not sandbox:
		earn(int(b.def.cost * refund), "build")
	layout_dirty = true
	labor_dirty = true
	building_removed.emit(b)


func can_road(x: int, y: int) -> bool:
	if not inb(x, y):
		return false
	var i := y * w + x
	return Terrain.is_buildable(terrain[i]) and bmap[i] == 0 and road[i] == 0


func can_bridge(x: int, y: int) -> bool:
	if not inb(x, y):
		return false
	var i := y * w + x
	var t := terrain[i]
	return (t == Terrain.SHALLOW or t == Terrain.RIVER) and bmap[i] == 0 and road[i] == 0


## Lays one road tile. kind is a Terrain.ROAD_* code. Returns true when something changed.
func place_road(x: int, y: int, kind: int = Terrain.ROAD_DIRT, free: bool = false) -> bool:
	if not inb(x, y):
		return false
	var i := y * w + x
	var cur := road[i]
	if kind == Terrain.ROAD_BRIDGE:
		if not can_bridge(x, y):
			return false
		if not free:
			if not can_afford(Balance.BRIDGE_COST, Balance.BRIDGE_WOOD):
				return false
			spend(Balance.BRIDGE_COST, "build", Balance.BRIDGE_WOOD)
	elif kind == Terrain.ROAD_PAVED:
		if cur != Terrain.ROAD_DIRT and not can_road(x, y):
			return false
		if not free:
			if not can_afford(Balance.PAVED_ROAD_COST, 0, Balance.PAVED_ROAD_STONE):
				return false
			spend(Balance.PAVED_ROAD_COST, "build", 0, Balance.PAVED_ROAD_STONE)
	else:
		if not can_road(x, y):
			return false
		if not free:
			if not can_afford(Balance.ROAD_COST):
				return false
			spend(Balance.ROAD_COST, "build")
	road[i] = kind
	astar.set_point_solid(Vector2i(x, y), false)
	_road_changed(x, y)
	return true


func remove_road(x: int, y: int) -> void:
	if not inb(x, y):
		return
	var i := y * w + x
	if road[i] == 0:
		return
	road[i] = 0
	astar.set_point_solid(Vector2i(x, y), true)
	_road_changed(x, y)


func _road_changed(x: int, y: int) -> void:
	road_version += 1
	labor_dirty = true
	for d in AtlasLayout.DIRS:
		tile_changed.emit(x + d.x, y + d.y)
	tile_changed.emit(x, y)
	# Buildings within reach may gain or lose their road access.
	var seen := {}
	for j in range(y - 2, y + 3):
		for i in range(x - 2, x + 3):
			if not inb(i, j):
				continue
			var id := bmap[j * w + i]
			if id != 0 and not seen.has(id):
				seen[id] = true
				refresh_access(buildings[id])


## Finds the road tile a building is served from. Houses may be up to two tiles from a road.
func refresh_access(b: Building) -> void:
	var reach := 2 if b.def.is_house() else 1
	var n := b.def.size
	var best := Vector2i(-1, -1)
	var best_d := 99
	for j in range(b.y - reach, b.y + n + reach):
		for i in range(b.x - reach, b.x + n + reach):
			if i >= b.x and i < b.x + n and j >= b.y and j < b.y + n:
				continue
			if not inb(i, j) or road[j * w + i] == 0:
				continue
			var dx := 0 if (i >= b.x and i < b.x + n) else (b.x - i if i < b.x else i - (b.x + n - 1))
			var dy := 0 if (j >= b.y and j < b.y + n) else (b.y - j if j < b.y else j - (b.y + n - 1))
			if reach == 1 and dx > 0 and dy > 0:
				continue
			var d := dx + dy
			if d < best_d:
				best_d = d
				best = Vector2i(i, j)
	var had := b.has_road
	b.access = best
	b.has_road = best.x >= 0 or not b.def.needs_road
	if had != b.has_road:
		labor_dirty = true
		building_changed.emit(b)


## Clears trees from a tile so it can be built on.
func clear_forest(x: int, y: int, free: bool = false) -> bool:
	if not inb(x, y) or terrain[idx(x, y)] != Terrain.FOREST:
		return false
	if not free:
		if not can_afford(Balance.CLEAR_COST):
			return false
		spend(Balance.CLEAR_COST, "build")
	terrain[idx(x, y)] = Terrain.GRASS
	nat[idx(x, y)] = 0
	tile_changed.emit(x, y)
	return true


## Demolish tool: removes whatever is on the tile. Returns what it removed, "" if nothing.
func demolish(x: int, y: int) -> String:
	if not inb(x, y):
		return ""
	var b := building_at(x, y)
	if b != null:
		if b.def.unique:
			return ""
		if b.def.is_house() and b.pop > 0:
			pop -= b.pop
		remove_building(b)
		return "building"
	if road[idx(x, y)] != 0:
		remove_road(x, y)
		return "road"
	if clear_forest(x, y):
		return "forest"
	return ""


func _push_undo(a: Dictionary) -> void:
	a["tick"] = tick
	undo_stack.append(a)
	if undo_stack.size() > 40:
		undo_stack.pop_front()


## Records a batch of road tiles laid in one drag so undo removes them together.
func push_road_undo(tiles: Array[Vector2i], cost: int) -> void:
	if tiles.is_empty():
		return
	_push_undo({"type": "road", "tiles": tiles, "cost": cost})


## Reverts the most recent build action. Returns true when something was undone.
func undo() -> bool:
	if undo_stack.is_empty():
		return false
	var a: Dictionary = undo_stack.pop_back()
	var full: bool = tick - int(a["tick"]) <= Balance.UNDO_WINDOW_TICKS
	var ratio := Balance.UNDO_REFUND_RATIO if full else Balance.REFUND_RATIO
	match a["type"]:
		"build":
			var b := buildings.get(a["id"]) as Building
			if b == null:
				return undo()
			if b.def.is_house() and b.pop > 0:
				pop -= b.pop
			remove_building(b, 0.0)
			if not sandbox:
				earn(int(int(a["cost"]) * ratio), "build")
				if full:
					give_stock("wood", int(a["wood"]))
					give_stock("stone", int(a["stone"]))
		"road":
			for t: Vector2i in a["tiles"]:
				remove_road(t.x, t.y)
			if not sandbox:
				earn(int(int(a["cost"]) * ratio), "build")
	return true


# =======================================================================================
# Layout-derived maps
# =======================================================================================

## Recomputes desirability and well coverage from scratch. Cheap enough to run once per
## game day when something was built or removed.
func recompute_layout() -> void:
	layout_dirty = false
	des.fill(0)
	water_cov.fill(0)
	for b: Building in buildings.values():
		var d := b.def
		if d.des != 0 and d.des_range > 0:
			_spread(b, d.des, d.des_range)
		if d.is_house() and b.tier >= 3:
			_spread(b, b.tier - 2, 2)
		if d.radius_service == "water":
			var r := d.radius
			for j in range(maxi(0, b.y - r), mini(h, b.y + d.size + r)):
				for i in range(maxi(0, b.x - r), mini(w, b.x + d.size + r)):
					var k := j * w + i
					if water_cov[k] < 250:
						water_cov[k] += 1


func _spread(b: Building, value: int, r: int) -> void:
	var n := b.def.size
	for j in range(maxi(0, b.y - r), mini(h, b.y + n + r)):
		for i in range(maxi(0, b.x - r), mini(w, b.x + n + r)):
			var dx := 0 if (i >= b.x and i < b.x + n) else (b.x - i if i < b.x else i - (b.x + n - 1))
			var dy := 0 if (j >= b.y and j < b.y + n) else (b.y - j if j < b.y else j - (b.y + n - 1))
			var dist := maxi(dx, dy)
			var f := 1.0 - float(dist) / float(r + 1)
			des[j * w + i] += int(roundf(value * f))


# =======================================================================================
# Time
# =======================================================================================

func season() -> int:
	# 0 spring (3-5), 1 summer (6-8), 2 autumn (9-11), 3 winter (12-2)
	return ((month + 9) % 12) / 3


func step() -> void:
	tick += 1
	WalkerSys.tick(self)
	if tick % Balance.TICKS_PER_DAY == 0:
		_new_day()


func _new_day() -> void:
	day += 1
	if layout_dirty:
		recompute_layout()
	EconomySys.daily(self)
	HousingSys.daily(self)
	PopulationSys.daily(self)
	day_passed.emit()
	if day > Balance.DAYS_PER_MONTH:
		day = 1
		month += 1
		var new_year := false
		if month > Balance.MONTHS_PER_YEAR:
			month = 1
			year += 1
			new_year = true
		EconomySys.monthly(self)
		PopulationSys.monthly(self)
		FinanceSys.monthly(self)
		month_passed.emit()
		if new_year:
			year_passed.emit()


func post(kind: String, key: String, args: Array = [], tile: Vector2i = Vector2i(-1, -1)) -> void:
	notice.emit(kind, key, args, tile)


func log_chronicle(key: String, args: Array = []) -> void:
	chronicle.append({"y": year, "m": month, "key": key, "args": args})
	if chronicle.size() > 600:
		chronicle.pop_front()


# =======================================================================================
# Walkers
# =======================================================================================

func add_walker(wk: Walker) -> Walker:
	wk.id = next_wid
	next_wid += 1
	if wk.seed == 0:
		wk.seed = rng.randi()
	walkers.append(wk)
	walker_added.emit(wk)
	return wk


# =======================================================================================
# Save / load
# =======================================================================================

func to_dict() -> Dictionary:
	var bl: Array = []
	for b: Building in buildings.values():
		bl.append(b.to_dict())
	var wl: Array = []
	for wk in walkers:
		if not wk.dead:
			wl.append(wk.to_dict())
	return {
		"version": SAVE_VERSION,
		"setting": setting_id, "mode": mode, "difficulty": difficulty, "city": city_name,
		"map_kind": map_kind, "map_seed": map_seed, "sandbox": sandbox,
		"w": w, "h": h, "terrain": terrain, "fert": fert, "nat": nat, "road": road,
		"entry": entry, "start": start,
		"buildings": bl, "walkers": wl, "next_bid": next_bid, "next_wid": next_wid,
		"tick": tick, "day": day, "month": month, "year": year,
		"rng_seed": rng.seed, "rng_state": rng.state,
		"money": money, "tax": tax_rate, "wage": wage, "sentiment": sentiment,
		"labor_priority": labor_priority, "pop": pop,
		"ledger": ledger, "last_ledger": last_ledger, "history": history, "chronicle": chronicle,
	}


static func from_dict(d: Dictionary) -> World:
	d = SaveMigrate.upgrade(d)
	var wd := World.new()
	wd.setting_id = d.get("setting", "korea_silla")
	wd.mode = d.get("mode", "free")
	wd.difficulty = d.get("difficulty", 1)
	wd.city_name = d.get("city", "")
	wd.map_kind = d.get("map_kind", "harbor")
	wd.map_seed = d.get("map_seed", 0)
	wd.sandbox = d.get("sandbox", false)
	wd.w = d["w"]
	wd.h = d["h"]
	var n := wd.w * wd.h
	wd.terrain = d["terrain"]
	wd.fert = d["fert"]
	wd.nat = d["nat"]
	wd.road = d["road"]
	wd.bmap = PackedInt32Array()
	wd.bmap.resize(n)
	wd.des = PackedInt32Array()
	wd.des.resize(n)
	wd.water_cov = PackedByteArray()
	wd.water_cov.resize(n)
	wd.entry = d.get("entry", Vector2i(-1, -1))
	wd.start = d.get("start", Vector2i(-1, -1))
	wd._init_astar()
	for bd: Dictionary in d["buildings"]:
		if not BuildingDB.has(bd["def"]):
			continue
		var b := Building.from_dict(bd)
		wd.buildings[b.id] = b
		for j in b.def.size:
			for i in b.def.size:
				wd.bmap[(b.y + j) * wd.w + b.x + i] = b.id
	for wdict: Dictionary in d.get("walkers", []):
		wd.walkers.append(Walker.from_dict(wdict))
	wd.next_bid = d.get("next_bid", 1)
	wd.next_wid = d.get("next_wid", 1)
	wd.tick = d.get("tick", 0)
	wd.day = d.get("day", 1)
	wd.month = d.get("month", 4)
	wd.year = d.get("year", 828)
	wd.rng.seed = d.get("rng_seed", 1)
	wd.rng.state = d.get("rng_state", 1)
	wd.money = d.get("money", 0)
	wd.tax_rate = d.get("tax", Balance.BASE_TAX_RATE)
	wd.wage = d.get("wage", Balance.WAGE_DEFAULT)
	wd.sentiment = d.get("sentiment", 50.0)
	var lp: Array[String] = []
	for s in d.get("labor_priority", []):
		lp.append(str(s))
	if lp.size() > 0:
		wd.labor_priority = lp
	wd.pop = d.get("pop", 0)
	wd.ledger = d.get("ledger", {})
	wd.last_ledger = d.get("last_ledger", {})
	var hist: Array[Dictionary] = []
	for e in d.get("history", []):
		hist.append(e as Dictionary)
	wd.history = hist
	var chron: Array[Dictionary] = []
	for e in d.get("chronicle", []):
		chron.append(e as Dictionary)
	wd.chronicle = chron
	wd.layout_dirty = true
	wd.labor_dirty = true
	wd.recompute_layout()
	return wd
