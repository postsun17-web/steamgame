class_name Scenario
extends RefCounted
## Creates a new game: generates the map and founds the starting village.

const START_MONEY: Array[int] = [8000, 5000, 3000]


## opts: setting, mode (free | sandbox | challenge | campaign), difficulty (0..2),
## map_kind, seed, size (tiles per side), city.
static func new_game(opts: Dictionary) -> World:
	var w := World.new()
	w.setting_id = opts.get("setting", "korea_silla")
	w.mode = opts.get("mode", "free")
	w.difficulty = int(opts.get("difficulty", 1))
	w.city_name = opts.get("city", "")
	w.sandbox = w.mode == "sandbox"
	var sd: int = int(opts.get("seed", 0))
	if sd == 0:
		sd = int(Time.get_unix_time_from_system()) % 1000000 + 1
	w.rng.seed = sd * 7919 + 13
	MapGen.generate(w, opts.get("map_kind", "harbor"), sd, int(opts.get("size", 120)))
	w.money = START_MONEY[clampi(w.difficulty, 0, 2)]
	if w.mode == "challenge":
		w.money = 2000
	if opts.has("money"):
		w.money = int(opts["money"])
	w.mission = opts.get("mission", "")
	var default_threat := 1
	if w.mode == "sandbox":
		default_threat = 0
	elif w.mode == "challenge":
		default_threat = 2
	w.threat = clampi(int(opts.get("threat", default_threat)), 0, 3)
	var st := SettingDB.get_setting(w.setting_id)
	w.setting_id = st["id"]
	w.year = int(opts.get("year", st["year"]))
	w.month = int(opts.get("month", 4))
	w.day = 1
	_found_village(w)
	w.recompute_layout()
	EconomySys.assign_labor(w)
	w.ledger = {}
	w.undo_stack.clear()
	w.raid_cd = MilitarySys.first_raid_delay(w)
	w.event_cd = EventSys.FIRST_MONTHS
	w.disaster_cd = DisasterSys.first_delay(w)
	OfficerSys.setup(w)
	TradeSys.setup(w)
	w.request_cd = CourtSys.FIRST_MONTHS + w.rng.randi_range(0, 8)
	w.log_chronicle("chron.founded", [w.city_name])
	LegacySys.begin(w, opts.get("legacy", {}))
	World.District.refresh(w)
	return w


static func _found_village(w: World) -> void:
	var s := MapGen.find_start(w)
	w.start = s
	# Open, decent farmland around the founding site.
	for j in range(s.y - 10, s.y + 11):
		for i in range(s.x - 10, s.x + 11):
			if not w.inb(i, j):
				continue
			var k := j * w.w + i
			var dist := Vector2(i - s.x, j - s.y).length()
			if dist > 10.5:
				continue
			if w.terrain[k] == Terrain.FOREST and dist < 9.0:
				w.terrain[k] = Terrain.GRASS
				w.nat[k] = (i * 31 + j * 17) % 251
			if w.terrain[k] == Terrain.ROCK and dist < 6.0:
				w.terrain[k] = Terrain.GRASS
				w.nat[k] = (i * 31 + j * 17) % 251
			if w.terrain[k] == Terrain.GRASS:
				w.fert[k] = 2 if dist < 8.5 else maxi(1, w.fert[k])
	if not Terrain.is_buildable(w.terrain_at(s.x, s.y)):
		w.terrain[w.idx(s.x, s.y)] = Terrain.GRASS

	var passable := func(x: int, y: int) -> bool:
		var k := y * w.w + x
		var t := w.terrain[k]
		return (t == Terrain.GRASS or t == Terrain.SAND or t == Terrain.FOREST) and w.bmap[k] == 0

	# Road to the outside world: nearest land tile on the map edge.
	var edge := func(x: int, y: int) -> bool:
		return (x == 0 or y == 0 or x == w.w - 1 or y == w.h - 1) and passable.call(x, y)
	var out_path := MapGen.bfs(w, s, passable, edge)
	_lay_road(w, out_path)
	if out_path.size() > 0:
		w.entry = out_path[out_path.size() - 1]

	# Pier: the closest spot where a dock fits in shallow water beside land.
	var dock_def := BuildingDB.get_def("dock")
	var best_site := Vector2i(-1, -1)
	var best_land := Vector2i(-1, -1)
	var best_d := 1 << 30
	for j in range(s.y - 26, s.y + 27):
		for i in range(s.x - 26, s.x + 27):
			if w.can_place(dock_def, i, j) != "":
				continue
			for t in _ring_tiles(i, j, dock_def.size):
				if not w.inb(t.x, t.y) or not passable.call(t.x, t.y):
					continue
				var dd := absi(t.x - s.x) + absi(t.y - s.y)
				if dd < best_d:
					best_d = dd
					best_site = Vector2i(i, j)
					best_land = t
	if best_site.x >= 0:
		var to_dock := MapGen.bfs(w, s, passable, func(x: int, y: int) -> bool: return x == best_land.x and y == best_land.y)
		_lay_road(w, to_dock)
		w.place("dock", best_site.x, best_site.y, true, false)
		if w.entry.x < 0:
			# Island: newcomers land at the pier.
			w.entry = best_land
	if w.entry.x < 0:
		w.place_road(s.x, s.y, Terrain.ROAD_DIRT, true)
		w.entry = s

	# A short cross street gives the village some depth.
	for k in range(-5, 6):
		w.place_road(s.x + k, s.y, Terrain.ROAD_DIRT, true)
		w.place_road(s.x, s.y + k, Terrain.ROAD_DIRT, true)

	var office := _place_near(w, "office", s, 8)
	var well := _place_near(w, "well", s, 5, false)
	var market := _place_near(w, "market", s, 7)
	var centre := Vector2i(well.x, well.y) if well != null else s
	var houses: Array[Building] = []
	for i in 5:
		var hb := _place_near(w, "house", centre, 4)
		if hb != null:
			houses.append(hb)
	var farms := 0
	for i in 2:
		if _place_near(w, "paddy", s, 14) != null:
			farms += 1
	for i in 2 - farms:
		_place_near(w, "field", s, 14)

	# Founders and their supplies.
	var per := Balance.START_POP / maxi(1, houses.size())
	var extra := Balance.START_POP - per * houses.size()
	for hb in houses:
		hb.tier = 2
		hb.pop = mini(per + (1 if extra > 0 else 0), HousingDB.cap(2))
		extra -= 1
		hb.variant = hb.id % int(HousingDB.tier(2)["variants"])
		hb.store["rice"] = hb.pop * 2
		hb.svc["market"] = Balance.SERVICE_DAYS
		w.pop += hb.pop
	if office != null:
		office.store["rice"] = Balance.START_FOOD
		office.store["wood"] = Balance.START_WOOD
		office.store["stone"] = Balance.START_STONE
	if market != null:
		market.store["rice"] = 60


static func _lay_road(w: World, path: Array[Vector2i]) -> void:
	for t in path:
		if w.terrain_at(t.x, t.y) == Terrain.FOREST:
			w.clear_forest(t.x, t.y, true)
		w.place_road(t.x, t.y, Terrain.ROAD_DIRT, true)


## Tiles orthogonally touching an n x n footprint at (x, y).
static func _ring_tiles(x: int, y: int, n: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in n:
		out.append(Vector2i(x + k, y - 1))
		out.append(Vector2i(x + k, y + n))
		out.append(Vector2i(x - 1, y + k))
		out.append(Vector2i(x + n, y + k))
	return out


## Places a building as close to `near` as possible; road-dependent buildings must end up
## beside a road.
static func _place_near(w: World, def_id: String, near: Vector2i, max_r: int, need_road: bool = true) -> Building:
	var def := BuildingDB.get_def(def_id)
	var reach := 2 if def.is_house() else 1
	for r in range(0, max_r + 1):
		for j in range(near.y - r, near.y + r + 1):
			for i in range(near.x - r, near.x + r + 1):
				if maxi(absi(i - near.x), absi(j - near.y)) != r:
					continue
				var ox := i - def.size / 2
				var oy := j - def.size / 2
				if w.can_place(def, ox, oy) != "":
					continue
				if need_road and def.needs_road and not _touches_road(w, ox, oy, def.size, reach):
					continue
				return w.place(def_id, ox, oy, true, false)
	return null


static func _touches_road(w: World, x: int, y: int, n: int, reach: int) -> bool:
	for j in range(y - reach, y + n + reach):
		for i in range(x - reach, x + n + reach):
			if i >= x and i < x + n and j >= y and j < y + n:
				continue
			if reach == 1 and (i < x or i >= x + n) and (j < y or j >= y + n):
				continue
			if w.road_at(i, j) != 0:
				return true
	return false
