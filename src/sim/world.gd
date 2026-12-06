class_name World
extends RefCounted
## The whole simulation state plus construction rules. No rendering or node code here:
## the view listens to the signals and reads the public fields.

signal tile_changed(x: int, y: int)
signal building_added(b: Building)
signal building_removed(b: Building)
signal building_changed(b: Building)
## Player edits while paused cannot rely on the next day_passed notification.
signal trade_changed
signal walker_added(wk: Walker)
signal walker_removed(wk: Walker)
signal notice(kind: String, key: String, args: Array, tile: Vector2i)
signal day_passed
signal month_passed
signal year_passed
signal mission_ended(won: bool)
signal squad_removed(s: Squad)
signal fx(kind: String, a: Vector2, b: Vector2)
signal raid_started
signal raid_ended(repelled: bool)
signal decision_raised
signal weather_changed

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
var pol: PackedByteArray             # pollution 0..
var fast: PackedByteArray            # 1 = road kept by a road office
var irrig: PackedByteArray           # 1 = watered by a flowing canal
var near_house: PackedByteArray      # houses within service reach of the tile
var near_any: PackedByteArray        # buildings that can burn within service reach
var scan_mark: PackedInt32Array      # scratch stamps for short road searches
var scan_stamp: int = 0
var entry: Vector2i = Vector2i(-1, -1)
var start: Vector2i = Vector2i(-1, -1)

# ---- Entities -------------------------------------------------------------------------
var buildings: Dictionary = {}       # id -> Building
# Derived in building order, so equally distant stores keep the same tie-break on reload.
var depots: Array[Building] = []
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
var labor_priority: Array[String] = ["food", "commerce", "public", "defense", "port", "industry", "culture", "housing"]
var tools: int = 0                   # farm tools made by smithies
var materials: int = 0               # building materials made by carpenters
var loan: int = 0                    # principal owed
var festival_cd: int = 0             # months until the next festival may be held
var festivals: int = 0               # festivals held so far
var months: int = 0                  # months since the founding

# ---- Campaign -----------------------------------------------------------------------
var mission: String = ""             # CampaignDB mission id, "" outside the campaign
var legacy: Dictionary = {}          # run history and frozen chapter results
var civic: Dictionary = {}
var route_imports: Dictionary = {}
const District = preload("res://src/sim/district_sys.gd")
var districts: Dictionary = {}
var district_owner: Dictionary = {}
var district_grace := 0
var district_dirty := true
var mission_state: String = ""       # "" running | "won" | "lost"

# ---- Defence and trade (filled in by MilitarySys and TradeSys) -------------------------
var raids_repelled: int = 0
var trade_total: int = 0             # coins earned from overseas trade since the founding
var favor: float = 50.0              # standing with the court, 0..100

# ---- Defence ---------------------------------------------------------------------------
var squads: Array[Squad] = []
var next_sid: int = 1
var weapons: int = 0                 # arms made by the armouries
var threat: int = 1                  # 0 peace .. 3 constant raids
var raid: Dictionary = {}            # the raid that is coming or under way
var raid_cd: int = 0                 # months until the next raid is planned
var raid_count: int = 0
var mil_dirty: bool = true           # the soldiers' path grids need a rebuild
var land_astar := AStarGrid2D.new()
var raid_astar := AStarGrid2D.new()

# ---- Events, calamities and officials ---------------------------------------------------
var flags: Dictionary = {}           # story flags set by events
var decision: Dictionary = {}        # the question waiting for the player's answer
var event_cd: int = 8                # months until the next event
var event_seen: Dictionary = {}      # event id -> month it last happened
var disaster: Dictionary = {}        # the calamity that is brewing
var disaster_cd: int = 24
var effects: Dictionary = {}         # lingering troubles: name -> {m: months left, s: severity}
var weather: String = "clear"        # clear | rain | storm | snow
var weather_days: int = 0
var officers: Array[Dictionary] = []
var candidates: Array[Dictionary] = []
var posts: Dictionary = {}           # post -> officer id
var next_oid: int = 1

# ---- Trade, the fleet and the court ------------------------------------------------------
var ships: Array[Dictionary] = []    # see TradeSys
var next_ship: int = 1
var trade_policy: Dictionary = {}    # good -> {mode: 0 none / 1 export / 2 import, keep: units}
var known_ports: Array = []          # port ids the city's ships have found
var dens: Dictionary = {}            # pirate lair id -> {str: strength, quiet: months it lies low}
var fleet: Dictionary = {}           # the expedition at sea, if any
var voyage_log: Array = []           # [{y, m, key, args}], newest last
var comforts: float = 0.0            # imported comforts the well-off enjoy, 0..4
var dens_cleared: int = 0
var request: Dictionary = {}         # what the court has asked for
var request_cd: int = 30
var requests_met: int = 0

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
var life_milestones: Dictionary = {}

# ---- Internal -------------------------------------------------------------------------
var astar := AStarGrid2D.new()
var road_version: int = 0
var comp: PackedInt32Array           # road connected-component labels
var comp_version: int = -1
var layout_dirty: bool = true        # desirability / well coverage need a recompute
var relief: Dictionary = {}
var accounts: Dictionary = {}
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
	pol = PackedByteArray()
	pol.resize(n)
	fast = PackedByteArray()
	fast.resize(n)
	irrig = PackedByteArray()
	irrig.resize(n)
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
	for b in depots:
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
	for b in depots:
		if left <= 0:
			break
		left -= preload("res://src/sim/household.gd").withdraw(self, b, good, left)
	return amount - left


## Puts goods into any storage with room (used for start supplies and trade).
func give_stock(good: String, amount: int) -> int:
	var left := amount
	for b in depots:
		if left <= 0:
			break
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
	if int(accounts.get("unpaid_interest", 0)) > 0:
		accounts.unpaid_interest = mini(int(accounts.unpaid_interest), maxi(0, -money))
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
	if def.place == "road":
		# Gates stand on a road that keeps running under them.
		var k0 := y * w + x
		if bmap[k0] != 0:
			return "err.occupied"
		if road[k0] != Terrain.ROAD_DIRT and road[k0] != Terrain.ROAD_PAVED:
			return "err.need_road"
		return ""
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
	var q := float(s) / float(n * n * 2)
	if irrigated(b):
		q += Balance.IRRIGATION_BONUS
	return clampf(q, 0.25, 1.0)


func _register_building(b: Building) -> void:
	buildings[b.id] = b
	if b.def.is_depot():
		depots.append(b)
	for j in b.def.size:
		for i in b.def.size:
			bmap[(b.y + j) * w + b.x + i] = b.id


func place(def_id: String, x: int, y: int, free: bool = false, record_undo: bool = true) -> Building:
	var def := BuildingDB.get_def(def_id)
	if def == null or can_place(def, x, y) != "":
		return null
	var paid := 0
	if not free:
		paid = cost_of(def)
		if not can_afford(paid, def.wood, def.stone):
			return null
		if def.cost >= Balance.MATERIALS_PER_COINS and materials >= materials_for(def) and not sandbox:
			materials -= materials_for(def)
		spend(paid, "build", def.wood, def.stone)
	var b := Building.new()
	b.id = next_bid
	next_bid += 1
	b.def_id = def_id
	b.def = def
	b.x = x
	b.y = y
	b.built_tick = tick
	b.variant = rng.randi() % maxi(1, def.variants)
	if def.effect == "camp":
		b.unit = "spear"
	mil_dirty = true
	_register_building(b)
	if preload("res://src/sim/household.gd").private_firm(b):
		var address := "%s/%d/%d" % [def_id,x,y]
		var saved: Dictionary = accounts.get("proprietors",{})
		if saved.has(address):
			b.ledger = saved[address]
			saved.erase(address)
			preload("res://src/sim/household.gd").reopen(b)
		else:
			preload("res://src/sim/household.gd").open(b)
	refresh_access(b)
	layout_dirty = true
	labor_dirty = true
	building_added.emit(b)
	if record_undo and not free:
		_push_undo({"type": "build", "id": b.id, "cost": paid, "wood": def.wood, "stone": def.stone})
	return b


## Units of carpenters' building materials a building of this type would use.
func materials_for(def: BuildingDef) -> int:
	return maxi(1, def.cost / Balance.MATERIALS_PER_COINS)


## Coins a new building costs right now: cheaper while carpenters' materials are in stock.
func cost_of(def: BuildingDef) -> int:
	if def.cost >= Balance.MATERIALS_PER_COINS and materials >= materials_for(def):
		return int(roundf(def.cost * (1.0 - Balance.MATERIALS_DISCOUNT) * (1.0 - bonus("works") * 0.5)))
	return int(roundf(def.cost * (1.0 - bonus("works") * 0.5)))


func irrigated(b: Building) -> bool:
	var n := b.def.size
	for j in n:
		for i in n:
			if irrig[(b.y + j) * w + b.x + i] != 0:
				return true
	return false


## A building is lost to fire or another disaster: no refund, residents flee.
func destroy(b: Building) -> void:
	if b == null or not buildings.has(b.id):
		return
	if b.def.is_house() and b.pop > 0:
		pop -= b.pop
	remove_building(b, 0.0)


# =======================================================================================
# City actions
# =======================================================================================

func can_borrow() -> bool:
	return loan < Balance.LOAN_UNIT * Balance.LOAN_MAX_UNITS


func take_loan() -> bool:
	if not can_borrow():
		return false
	loan += Balance.LOAN_UNIT
	earn(Balance.LOAN_UNIT, "loan")
	return true


func repay_loan() -> bool:
	if loan <= 0 or money < Balance.LOAN_UNIT:
		return false
	var part := mini(loan, Balance.LOAN_UNIT)
	loan -= part
	money -= part
	ledger["loan"] = int(ledger.get("loan", 0)) - part
	return true


func has_festival_ground() -> bool:
	for b: Building in buildings.values():
		if b.def.effect == "festival" and b.has_road and not b.paused:
			return true
	return false


## "" when a festival may be held now, otherwise the translation key of the reason.
func festival_block() -> String:
	if not has_festival_ground():
		return "festival.no_plaza"
	if festival_cd > 0:
		return "festival.cooldown"
	if not can_afford(Balance.FESTIVAL_COST):
		return "err.no_funds"
	if food_stock() < Balance.FESTIVAL_FOOD:
		return "festival.no_food"
	return ""


func hold_festival() -> bool:
	if festival_block() != "":
		return false
	spend(Balance.FESTIVAL_COST, "festival")
	var left := Balance.FESTIVAL_FOOD
	for b in depots:
		if left <= 0:
			break
		for g in Goods.FOODS:
			left -= preload("res://src/sim/household.gd").withdraw(self, b, g, left)
	sentiment = clampf(sentiment + Balance.FESTIVAL_SENTIMENT, 0.0, 100.0)
	festival_cd = Balance.FESTIVAL_COOLDOWN_MONTHS
	festivals += 1
	post("good", "notice.festival", [], Vector2i(-1, -1))
	log_chronicle("chron.festival")
	return true


## Soldiers under arms.
func troops() -> int:
	return MilitarySys.troops(self)


## Sections of wall, gates and towers standing.
func wall_count() -> int:
	return MilitarySys.wall_count(self)


## Trade ships owned.
func ship_count() -> int:
	return TradeSys.afloat(self)


## Food held in storehouses (not on market shelves or in homes).
func food_stock() -> int:
	var n := 0
	for b in depots:
		n += b.stored_food()
	return n


func remove_building(b: Building, refund: float = Balance.REFUND_RATIO) -> void:
	if b == null or not buildings.has(b.id):
		return
	for j in b.def.size:
		for i in b.def.size:
			bmap[(b.y + j) * w + b.x + i] = 0
	if preload("res://src/sim/household.gd").private_firm(b):
		preload("res://src/sim/household.gd").close_firm(self,b)
	buildings.erase(b.id)
	District.remove(self,b)
	if b.def.is_depot():
		depots.erase(b)
	mil_dirty = true
	if b.def.effect == "camp":
		var sq := MilitarySys.squad_of(self, b)
		if sq != null:
			MilitarySys.disband(self, sq, true)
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
	layout_dirty = true
	road_version += 1
	district_dirty = true
	mil_dirty = true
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
	mil_dirty = true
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
	district_dirty = true
	des.fill(0)
	water_cov.fill(0)
	pol.fill(0)
	fast.fill(0)
	irrig.fill(0)
	if near_house.size() != w * h:
		near_house.resize(w * h)
		near_any.resize(w * h)
		scan_mark.resize(w * h)
	near_house.fill(0)
	near_any.fill(0)
	var canals: Array[Building] = []
	for b: Building in buildings.values():
		var d := b.def
		if d.is_house():
			_cover(b.x, b.y, d.size, Balance.SERVICE_REACH, near_house, false)
			_cover(b.x, b.y, d.size, Balance.SERVICE_REACH, near_any, false)
		elif d.fire > 0 and not d.unique:
			_cover(b.x, b.y, d.size, Balance.SERVICE_REACH, near_any, false)
		if d.des != 0 and d.des_range > 0:
			_spread(b, d.des, d.des_range)
		if d.is_house() and b.tier >= 3:
			_spread(b, b.tier - 2, 2)
		if d.pollute > 0 and not b.paused:
			_spread_pollution(b, d.pollute, d.pollute_range)
		if d.effect == "canal":
			canals.append(b)
		if d.radius_service == "water":
			_cover(b.x, b.y, d.size, d.radius, water_cov, false)
		elif d.radius_service == "roads" and b.has_road and not b.paused:
			_cover(b.x, b.y, d.size, d.radius, fast, true)
	if not canals.is_empty():
		_flow_canals(canals)
	for k in w * h:
		if pol[k] != 0:
			des[k] -= pol[k]
	HousingSys.apply_market_access(self)


## Adds one (or sets a flag) on every tile within `r` of a footprint.
func _cover(x: int, y: int, n: int, r: int, into: PackedByteArray, flag: bool) -> void:
	for j in range(maxi(0, y - r), mini(h, y + n + r)):
		for i in range(maxi(0, x - r), mini(w, x + n + r)):
			var k := j * w + i
			if flag:
				into[k] = 1
			elif into[k] < 250:
				into[k] += 1


## Canals carry water from a reservoir or a river; tiles near a flowing canal are watered.
func _flow_canals(canals: Array[Building]) -> void:
	var live := {}
	var stack: Array[Building] = []
	for c in canals:
		if _canal_source(c.x, c.y):
			live[c.id] = true
			stack.append(c)
	while not stack.is_empty():
		var c: Building = stack.pop_back()
		for d in AtlasLayout.DIRS:
			var o := building_at(c.x + d.x, c.y + d.y)
			if o != null and o.def.effect == "canal" and not live.has(o.id):
				live[o.id] = true
				stack.append(o)
	for c in canals:
		var flowing := 1 if live.has(c.id) else 0
		if c.stage != flowing:
			c.stage = flowing
			building_changed.emit(c)
		if flowing == 1:
			_cover(c.x, c.y, 1, Balance.CANAL_REACH, water_cov, false)
			_cover(c.x, c.y, 1, Balance.CANAL_REACH, irrig, true)


func _canal_source(x: int, y: int) -> bool:
	for d in AtlasLayout.DIRS:
		var i := x + d.x
		var j := y + d.y
		if not inb(i, j):
			continue
		if terrain[j * w + i] == Terrain.RIVER:
			return true
		var o := building_at(i, j)
		if o != null and o.def_id == "reservoir":
			return true
	return false


func _spread_pollution(b: Building, value: int, r: int) -> void:
	var n := b.def.size
	for j in range(maxi(0, b.y - r), mini(h, b.y + n + r)):
		for i in range(maxi(0, b.x - r), mini(w, b.x + n + r)):
			var dx := 0 if (i >= b.x and i < b.x + n) else (b.x - i if i < b.x else i - (b.x + n - 1))
			var dy := 0 if (j >= b.y and j < b.y + n) else (b.y - j if j < b.y else j - (b.y + n - 1))
			var f := 1.0 - float(maxi(dx, dy)) / float(r + 1)
			var k := j * w + i
			pol[k] = mini(250, pol[k] + int(roundf(value * f)))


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
	MilitarySys.tick(self)
	if tick % Balance.TICKS_PER_DAY == 0:
		_new_day()


func _new_day() -> void:
	day += 1
	if layout_dirty:
		recompute_layout()
	EconomySys.daily(self)
	if district_dirty:
		District.refresh(self)
	preload("res://src/sim/household.gd").daily(self)
	HousingSys.daily(self)
	PopulationSys.daily(self)
	MilitarySys.daily(self)
	DisasterSys.daily(self)
	preload("res://src/sim/relief_sys.gd").daily(self)
	EventSys.daily(self)
	TradeSys.daily(self)
	CivicSys.daily(self)
	LegacySys.ask_pending(self)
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
		HousingSys.monthly(self)
		HazardSys.monthly(self)
		PopulationSys.monthly(self)
		MilitarySys.monthly(self)
		OfficerSys.monthly(self)
		TradeSys.monthly(self)
		CourtSys.monthly(self)
		DisasterSys.monthly(self)
		EventSys.monthly(self)
		District.monthly(self)
		FinanceSys.monthly(self)
		months += 1
		MissionSys.monthly(self)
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
	var sl: Array = []
	for s in squads:
		if not s.dead:
			sl.append(s.to_dict())
	return {
		"version": SAVE_VERSION, "relief": relief.duplicate(true), "accounts": accounts.duplicate(true),
		"setting": setting_id, "mode": mode, "difficulty": difficulty, "city": city_name,
		"map_kind": map_kind, "map_seed": map_seed, "sandbox": sandbox,
		"w": w, "h": h, "terrain": terrain, "fert": fert, "nat": nat, "road": road,
		"entry": entry, "start": start,
		"buildings": bl, "walkers": wl, "next_bid": next_bid, "next_wid": next_wid,
		"tick": tick, "day": day, "month": month, "year": year,
		"rng_seed": rng.seed, "rng_state": rng.state,
		"money": money, "tax": tax_rate, "wage": wage, "sentiment": sentiment,
		"labor_priority": labor_priority, "pop": pop,
		"tools": tools, "materials": materials, "loan": loan, "festival_cd": festival_cd,
		"festivals": festivals, "months": months, "mission": mission, "mission_state": mission_state,
		"legacy": legacy.duplicate(true),
		"raids_repelled": raids_repelled, "trade_total": trade_total, "favor": favor,
		"civic": civic.duplicate(true), "route_imports": route_imports.duplicate(),
		"districts": District.save(self), "district_grace": district_grace,
		"squads": sl, "next_sid": next_sid, "weapons": weapons, "threat": threat, "raid": raid,
		"raid_cd": raid_cd, "raid_count": raid_count,
		"flags": flags, "decision": decision, "event_cd": event_cd, "event_seen": event_seen,
		"disaster": disaster, "disaster_cd": disaster_cd, "effects": effects,
		"weather": weather, "weather_days": weather_days,
		"officers": officers, "candidates": candidates, "posts": posts, "next_oid": next_oid,
		"ships": ships, "next_ship": next_ship, "trade_policy": trade_policy, "known_ports": known_ports,
		"dens": dens, "fleet": fleet, "voyage_log": voyage_log, "comforts": comforts,
		"dens_cleared": dens_cleared, "request": request, "request_cd": request_cd, "requests_met": requests_met,
		"ledger": ledger, "last_ledger": last_ledger, "history": history, "chronicle": chronicle,
		"life_milestones": life_milestones.duplicate(true),
	}


static func from_dict(d: Dictionary) -> World:
	d = SaveMigrate.upgrade(d)
	var wd := World.new()
	wd.relief = d.get("relief", {}).duplicate(true)
	wd.accounts = d.get("accounts", {}).duplicate(true)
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
	wd.pol = PackedByteArray()
	wd.pol.resize(n)
	wd.fast = PackedByteArray()
	wd.fast.resize(n)
	wd.irrig = PackedByteArray()
	wd.irrig.resize(n)
	wd.entry = d.get("entry", Vector2i(-1, -1))
	wd.start = d.get("start", Vector2i(-1, -1))
	wd._init_astar()
	for bd: Dictionary in d["buildings"]:
		if not BuildingDB.has(bd["def"]):
			continue
		var restored := Building.from_dict(bd)
		if not d.has("life_milestones"):
			preload("res://src/sim/house_life.gd").seed_old(restored)
		wd._register_building(restored)
	wd.life_milestones = d.get("life_milestones",{}).duplicate(true)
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
		if not wd.labor_priority.has("defense"):
			wd.labor_priority.append("defense")
	wd.pop = d.get("pop", 0)
	wd.tools = d.get("tools", 0)
	wd.materials = d.get("materials", 0)
	wd.loan = d.get("loan", 0)
	wd.festival_cd = d.get("festival_cd", 0)
	wd.festivals = d.get("festivals", 0)
	wd.months = d.get("months", 0)
	wd.mission = d.get("mission", "")
	wd.mission_state = d.get("mission_state", "")
	wd.legacy = d.get("legacy", {}).duplicate(true)
	wd.raids_repelled = d.get("raids_repelled", 0)
	wd.civic = d.get("civic", {}).duplicate(true)
	wd.trade_total = d.get("trade_total", 0)
	wd.favor = d.get("favor", 50.0)
	for sd: Dictionary in d.get("squads", []):
		wd.squads.append(Squad.from_dict(sd))
	wd.next_sid = d.get("next_sid", 1)
	wd.weapons = d.get("weapons", 0)
	wd.threat = d.get("threat", 1)
	wd.raid = d.get("raid", {})
	wd.raid_cd = d.get("raid_cd", 24)
	wd.raid_count = d.get("raid_count", 0)
	wd.flags = d.get("flags", {})
	wd.decision = d.get("decision", {})
	wd.event_cd = d.get("event_cd", 8)
	wd.event_seen = d.get("event_seen", {})
	wd.disaster = d.get("disaster", {})
	wd.disaster_cd = d.get("disaster_cd", 24)
	wd.effects = d.get("effects", {})
	wd.weather = d.get("weather", "clear")
	wd.weather_days = d.get("weather_days", 0)
	for od in d.get("officers", []):
		wd.officers.append(od as Dictionary)
	for od in d.get("candidates", []):
		wd.candidates.append(od as Dictionary)
	for person: Dictionary in wd.officers + wd.candidates:
		OfficerSys.assign_portrait(wd,person)
	wd.posts = d.get("posts", {})
	wd.next_oid = d.get("next_oid", 1)
	for sd in d.get("ships", []):
		wd.ships.append(sd as Dictionary)
	wd.next_ship = d.get("next_ship", 1)
	wd.trade_policy = d.get("trade_policy", {})
	wd.known_ports = d.get("known_ports", [])
	wd.dens = d.get("dens", {})
	wd.fleet = d.get("fleet", {})
	wd.voyage_log = d.get("voyage_log", [])
	wd.comforts = d.get("comforts", 0.0)
	wd.dens_cleared = d.get("dens_cleared", 0)
	wd.request = d.get("request", {})
	wd.request_cd = d.get("request_cd", 30)
	wd.requests_met = d.get("requests_met", 0)
	if not d.has("ships"):
		# Pre-chart saves have no trade data. Generate the missing chart without
		# changing the city's next random event, and never reset a player's orders.
		var saved_state := wd.rng.state
		TradeSys.setup(wd)
		wd.rng.state = saved_state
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
	wd.route_imports = d.get("route_imports",{}).duplicate()
	wd.districts = d.get("districts",{}).duplicate(true)
	wd.district_grace = int(d.get("district_grace",0 if d.has("districts") else 3))
	District.refresh(wd)
	return wd


## Share (0.25 = +25%) an appointed official adds to the work of a post.
func bonus(post: String) -> float:
	return OfficerSys.bonus(self, post)
