extends RefCounted
## Goal-directed mayor for economic campaigns. Uses the same actions and costs as a player.
var w: World
var targets := {}
var buildings := {}
var stock := {}
var foundation := {}
var plots: Array[Vector2i] = []
var built := {}
var radius := 0
var chapter: int
var centre: Vector2i
var nation: String
var ward := false
var lane := Vector2i.ZERO
var reserved := {}
var avenue := Vector2i.ZERO
var facing := Vector2i.ZERO


func _init(world: World) -> void:
	w = world
	centre = w.start
	nation = SettingDB.nation_of(w.setting_id)
	chapter = CampaignDB.number(w.mission)
	for goal: Array in MissionSys.goals(w):
		targets[str(goal[0])] = MissionSys.target(goal)
		match str(goal[0]):
			"build": buildings[str(goal[1])] = int(goal[2])
			"stock": stock[str(goal[1])] = int(goal[2])
			"tier": targets["level"] = int(goal[1])
	ward = targets.get("level", 0) == 4
	w.tax_rate = 0
	w.wage = 30
	while w.can_borrow():
		w.take_loan()
	for g in Goods.ALL:
		TradeSys.set_policy(w, g, TradeSys.MODE_NONE, 0)
	_grid(15 if ward else 12)
	if ward:
		_reserve()
	_count()
	if buildings.has("paddy"):
		_fill("paddy", buildings["paddy"])
	if buildings.has("fishery"):
		_fill("fishery", 2)
		_fill("warehouse", 3)
	if targets.has("ships"):
		_fill("shipyard", 1)
		if targets.ships > 2:
			_fill("dock", 2)
	if targets.has("festival") or (chapter == 3 and not ward and targets.has("sentiment")):
		_fill("plaza", 1)
	if targets.has("troops"):
		_fill("barracks", 1)
	if chapter in [3, 5]:
		var top := w.candidates.duplicate()
		top.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.charm > b.charm)
		for role in ["trade", "rites", "works"]:
			var oid := int(top.pop_front().id)
			if OfficerSys.hire(w, oid):
				OfficerSys.appoint(w, oid, role)
		if targets.has("repel") and not ward:
			_fill("tower", 3)
	for kind in ["market", "clinic", "guardpost", "firehouse", "well", "well", "well"]:
		_add(kind)
	if chapter == 1:
		for kind in buildings:
			_fill(kind, buildings[kind])
	if chapter > 1 or stock.has("rice"):
		_fill("tradepost", 3)
		_fill("lumber", 3)
		_fill("weaver", 6)
		TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, 0)
		TradeSys.set_policy(w, "wood", TradeSys.MODE_IMPORT, 90)
	_fill("house", 32 if chapter == 1 else 74)


func survey() -> void:
	var stats := {}
	for b: Building in w.buildings.values():
		if not b.def.is_house() or Vector2i(b.x, b.y).distance_to(centre) > 5:
			continue
		var key := str(b.tier)
		stats[key] = int(stats.get(key, 0))+1
		for need in b.missing:
			stats[need] = int(stats.get(need, 0))+1
	print("Core ", stats, " stock ", w.stock("cloth"), " buildings ", built)


func _count() -> void:
	built.clear()
	for b: Building in w.buildings.values():
		built[b.def_id] = int(built.get(b.def_id, 0)) + 1


func _grid(r: int) -> void:
	for j in range(-r, r+1):
		for i in range(-r, r+1):
			if maxi(absi(i), absi(j)) <= radius:
				continue
			var t := w.start + Vector2i(i, j)
			if reserved.has(t):
				continue
			if w.terrain_at(t.x, t.y) == Terrain.FOREST:
				w.clear_forest(t.x, t.y)
			if i % 5 == 0 or j % 5 == 0:
				w.place_road(t.x, t.y)
			if w.road_at(t.x, t.y) == 0 and w.building_at(t.x, t.y) == null:
				plots.append(t)
	plots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return centre.distance_squared_to(a) < centre.distance_squared_to(b))
	radius = r
	foundation.clear()


func _add(kind: String) -> bool:
	var d := BuildingDB.get_def(kind)
	if not w.can_afford(w.cost_of(d), d.wood, d.stone):
		return false
	var key := kind
	for i in range(int(foundation.get(key, 0)), plots.size()):
		var t := plots[i]
		foundation[key] = i+1
		# Reserve the nearby jobs for families on the new street. Otherwise
		# commuters fill the posts before the new households can move in.
		if ward and kind == "house" and avenue != Vector2i.ZERO and t.distance_to(avenue) < 14:
			continue
		if ward and kind not in ["market", "clinic", "guardpost", "temple", "school", "garden", "shop", "well"] and t.distance_to(centre) < 8:
			continue
		if not reserved.is_empty() and (reserved.has(t) or reserved.has(t + Vector2i(d.size-1, 0)) or reserved.has(t + Vector2i(0, d.size-1)) or reserved.has(t + Vector2i(d.size-1, d.size-1))):
			continue
		if w.can_place(d, t.x, t.y) != "":
			continue
		if d.needs_road and not Scenario._touches_road(w, t.x, t.y, d.size, 2 if d.is_house() else 1):
			continue
		if w.place(kind, t.x, t.y) != null:
			built[kind] = int(built.get(kind, 0))+1
			return true
	return false


func _fill(kind: String, count: int) -> void:
	if kind == "market" and lane != Vector2i.ZERO and w.setting_id in ["china_tang", "china_ming"]:
		return
	while int(built.get(kind, 0)) < count:
		if not _add(kind):
			return


# Revisit the construction and trade budget once a month.
func act(m: int) -> void:
	if preload("res://tests/second_chapters.gd").act(self,m) or preload("res://tests/port_chapters.gd").act(self,m):
		return
	# Hakata needs reserve goods, not a large export district. Once basic
	# services are in place, leave the visitor quota and cash for both stocks.
	if w.mission == "japan_heian_2" and m in [3, 4]:
		TradeSys.set_policy(w, "wood", TradeSys.MODE_IMPORT, stock.wood)
		TradeSys.set_policy(w, "iron", TradeSys.MODE_IMPORT, stock.iron)
		return
	if OS.get_cmdline_user_args().has("survey") and m % 10 == 0:
		survey()
	if int(w.civic.get("done", 0)) < chapter:
		CivicSys.order(w, 0)
	_count()
	if m >= 5 and chapter > 1:
		w.tax_rate = 4 if w.sentiment > 50 else 0
		if m > 20 and w.money > 4500:
			w.tax_rate = 0
	if m > 7 and w.money < 100:
		w.wage = 18 if w.sentiment >= 53 else 30
	else:
		w.wage = 30
	if chapter == 5 and m >= 3:
		# Keep a reserve for the festival and for periods between trade receipts.
		w.wage = Balance.WAGE_DEFAULT if w.money < 3500 else 20
		w.tax_rate = 4
	if w.mission == "japan_edo_3" and m == 4:
		_grid(27)
	if ward:
		_residential_chapter(m)
		return
	if m == 2 and chapter > 1:
		_grid(17)
	if m == 10 and chapter > 1:
		_grid(23)
	if m == 24 and chapter == 3:
		_grid(28)
	if m >= 1:
		for kind in buildings:
			_fill(kind, buildings[kind])
	if chapter == 1 and not stock.has("rice"):
		return
	if m < 2:
		return
	if m >= 3:
		_fill("weaver", min(7 + m, 22))
		_fill("tradepost", min(4 + m, 14))
		_fill("warehouse", 1)
		_fill("lumber", 5)
	if stock.has("rice"):
		_fill("granary", 2)
		_fill("paddy", 10)
		_fill("field", 7)
	if chapter > 1:
		_fill("market", 4)
		_fill("guardpost", 3)
		_fill("clinic", 3)
		_fill("well", 9)
		_fill("firehouse", 6)
		_fill("weaver", 7)
		if targets.has("tools"):
			_fill("smithy", 2)
		if targets.has("troops"):
			_fill("barracks", 1)
			_fill("armory", 2)
			_fill("camp", 4)
		if targets.has("ships"):
			_fill("shipyard", 1)
			if w.ships.size() < targets.ships:
				TradeSys.build_ship(w, "merchant")
		if targets.has("repel") or targets.has("favor"):
			_fill("tower", 8)
		if targets.has("wall") and m > 10:
			_fill("wall", int(targets.wall) - int(built.get("tower", 0)))
		if m > 5:
			_fill("house", 125 if w.mission == "japan_edo_3" else int(targets.get("pop", 300))/4 + 3)
			_fill("ranch", min(2*m, 12 if chapter == 2 else 20))
			_fill("foodstore", 2)
	if m >= 5:
		TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, stock.get("cloth", 0))
		TradeSys.set_policy(w, "wood", TradeSys.MODE_EXPORT, maxi(stock.get("wood", 0), 120))
		TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 50)
	for g in ["iron", "pottery", "paper"]:
		var amount := int(stock.get(g, 0))
		if g == "iron" and (targets.has("tools") or targets.has("troops")):
			amount = maxi(100, amount)
		if amount > 0 and m > 5:
			TradeSys.set_policy(w, g, TradeSys.MODE_IMPORT, amount)
	var supply := w.money > 2500 and m > 7
	if stock.has("pottery") and w.stock("pottery") < int(stock.pottery):
		supply = false
	if targets.has("wall") and w.wall_count() < targets.wall or targets.has("repel") and int(built.get("tower", 0)) < 8:
		supply = false
	if stock.has("paper"):
		TradeSys.set_policy(w, "paper", TradeSys.MODE_IMPORT, int(stock.paper)+20)
		if w.stock("paper") < int(stock.paper):
			supply = false
	if stock.has("iron") and w.stock("iron") < int(stock.iron):
		supply = false
	if supply or (chapter == 1 and m > 1):
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 990 if stock.has("rice") and (chapter < 3 or m > 30) else 340)
	else:
		TradeSys.set_policy(w, "rice", TradeSys.MODE_NONE, 0)
	if chapter == 3 and m >= 14:
		w.labor_priority.assign(["commerce", "public", "defense", "port", "culture", "industry", "food", "housing"])
	if m >= 17 and chapter == 3:
		_fill("weaver", 28)
		_fill("tradepost", 20)
		_fill("market", 7)
		_fill("firehouse", 10)
		_fill("granary", 2)
		_fill("field", 8)
		_fill("paddy", 10)
		_fill("ranch", 27)
	if targets.has("festival") and w.festivals < targets.festival or targets.has("sentiment") and m >= 20:
		w.hold_festival()
	if chapter in [3, 5]:
		if m >= 14 and targets.has("sentiment"):
			_fill("tavern", 5)
			_fill("theatre", 3)
			_fill("pagoda", 3)
		if m > 9 and targets.has("troops"):
			_fill("armory", 3)
		if w.money > 3000 and m > 10 and targets.has("repel"):
			_fill("tower", 14)
		if m >= 21 and w.money > 7000:
			_fill("weaver", 35)
		if targets.has("favor") and m >= 20:
			_fill("shipyard", 1)
			if w.ships.size() < 2:
				TradeSys.build_ship(w, "merchant")
			for ship in w.ships:
				if ship.state == "home":
					for port in TradeSys.ports(w):
						if not TradeSys.known(w, port.id):
							TradeSys.assign(w, ship.id, port.id)
							break
	if CourtSys.can_deliver(w):
		CourtSys.deliver(w)


# Let the textile workshops finance a granary and compact residential street.
# Hold back cloth for the shops once the high-tier households move in.
func _residential_chapter(m: int) -> void:
	var joseon := w.setting_id == "korea_joseon2"
	var tang := w.setting_id == "china_tang"
	var hakata := w.setting_id == "japan_muromachi"
	w.wage = 30 if joseon or hakata else 27
	w.tax_rate = 0 if joseon else 1
	if m >= 2 and radius < 17:
		_grid(17)
	if m >= 4:
		TradeSys.set_policy(w, "wood", TradeSys.MODE_EXPORT, 235 if joseon or w.setting_id == "korea_goryeo" else 170)
		TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 40)
	if m >= 1:
		_fill("lumber", 5)
		_fill("weaver", mini(32, m*2 + 5))
		_fill("tradepost", mini(18, m + 3))
		_fill("house", mini(160, 80 + m*9) if joseon else mini(235, 80 + m*12))
	if w.money > (3450 if hakata else 3300) and m >= 5 and radius < 23:
		_grid(23)
	if w.money > (2350 if hakata else 2200) and m >= 5:
		_fill("granary", 2)
		_fill("well", 10)
		_fill("ranch", 10)
		_fill("field", 8)
		_fill("firehouse", 4)
		_fill("guardpost", 3)
		_fill("clinic", 2)
	# Stage the larger investments so they do not crowd out the textile trade.
	if m >= 14 and w.money > 3200 and targets.has("wall"):
		TradeSys.set_policy(w, "stone", TradeSys.MODE_IMPORT, 200)
		_fill("tower", 20)
		_fill("wall", targets.wall - int(built.get("tower", 0)))
		w.labor_priority.assign(["commerce", "public", "defense", "culture", "industry", "port", "food", "housing"])
		_fill("house", 260)
		if w.wall_count() >= targets.wall and w.stock("stone") > 60:
			TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 990)
	if hakata:
		if w.ships.size() < 3 and w.stock("wood") >= 80 and w.money > 2350:
			TradeSys.build_ship(w, "merchant")
		if w.festivals < 3:
			w.hold_festival()
	if joseon and m >= 9 and w.money > 2400:
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 990)
		_fill("plaza", 1)
		_fill("tavern", 5)
		_fill("temple", 2)
		_fill("school", 3)
		_fill("clinic", 5)
		_fill("firehouse", 9)
		_fill("guardpost", 6)
		_fill("well", 16)
		if lane == Vector2i.ZERO:
			_fill("market", 5)
		_fill("theatre", 3)
	var ready := m >= (24 if hakata else 23 if joseon else 5)
	ready = ready and w.raids_repelled >= int(targets.get("repel", 0))
	if w.setting_id == "korea_goryeo":
		ready = ready and w.stock("rice") >= 200
	if ready and lane == Vector2i.ZERO and w.money > (2000 if tang else 2600) and w.stock("wood") >= (125 if tang else 160) and w.stock("stone") >= 20:
		_lane()
	if not tang and m >= 16 and w.money > 4000 and lane != Vector2i.ZERO:
		for kind in buildings:
			_fill(kind, buildings[kind])
		if targets.has("wall"):
			_fill("tower", 20)
			_fill("wall", targets.wall - int(built.get("tower", 0)))
		if targets.has("festival") or targets.has("sentiment"):
			_fill("plaza", 1)
			w.hold_festival()
		if targets.has("ships"):
			_fill("dock", 2)
			_fill("shipyard", 1)
			if w.ships.size() < 3:
				TradeSys.build_ship(w, "merchant")
	if hakata and m >= 12 and w.money > 2400:
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 600)
	if m >= 17 and w.money > 3500:
		_fill("house", 178 if joseon else 305)
	if lane != Vector2i.ZERO:
		for b: Building in w.buildings.values():
			if b.def_id in ["market", "shop"] and not reserved.has(Vector2i(b.x, b.y)):
				w.demolish(b.x, b.y)
		w.labor_priority.assign(["commerce", "public", "culture", "industry", "port", "food", "defense", "housing"])
		TradeSys.set_policy(w, "cloth", TradeSys.MODE_EXPORT, 60)
		TradeSys.set_policy(w, "rice", TradeSys.MODE_IMPORT, 990)


# Orders are delivered over time. The store must actually hold the grain used.
func supplies() -> void:
	if preload("res://tests/second_chapters.gd").supplies(self) or preload("res://tests/port_chapters.gd").supplies(self):
		return
	# In Yangzhou, place the second order as soon as the first one clears.
	# Waiting for month-end leaves the granary empty after the market opens.
	if w.mission == "china_tang_2" and int(w.civic.get("done", 0)) < chapter:
		CivicSys.order(w, 0)
		return
	if chapter == 1 and stock.has("rice") and w.money > 60 or chapter == 2 and targets.has("favor") and w.favor < 60:
		for b in w.depots:
			if b.stored("rice") >= 20:
				CivicSys.order(w, 2 if chapter == 2 else 0, b.id)
		return
	if lane != Vector2i.ZERO and nation == "china":
		for b in w.depots:
			if b.stored("rice") >= 20:
				var reserve := w.setting_id == "china_tang" and w.stock("rice") < 1900 and (b.def_id == "granary" or w.stock("rice") >= 900)
				CivicSys.order(w, 0 if reserve else 1, b.id, 1 if b.stored("rice") >= 40 else 0)
		return
	if w.mission == "japan_muromachi_3" and (w.months < 12 or w.stock("rice") > 500):
		return
	if chapter < 3 or w.money < 1200:
		return
	match nation:
		"korea":
			CivicSys.order(w, 0)
		"japan":
			for j in 3:
				CivicSys.order(w, 0, j)
		"china":
			for b in w.depots:
				if b.stored("rice") >= 20:
					CivicSys.order(w, 2 if targets.has("favor") and w.favor < 65 else 0, b.id)


# A quiet cul-de-sac gives the vendors and teachers a short, predictable route.
func _reserve() -> void:
	# Leave one extra tile beside the highway so outer homes take their
	# entrance from the shop street, not the equally distant highway.
	var clearance := 4 if w.setting_id == "korea_goryeo" else 3
	for dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
		var side := Vector2i(-dir.y, dir.x)
		for d in range(-15, 16):
			var base := w.start + dir * 15 + side * d
			if not w.linked_to_entry(base):
				continue
			var good := true
			for i in range(1, 15):
				for j in range(-clearance, clearance + 1):
					var tile := base + dir*i + side*j
					if not w.is_free_land(tile.x, tile.y) and w.terrain_at(tile.x, tile.y) != Terrain.FOREST:
						good = false
						break
				if not good:
					break
			if not good:
				continue
			avenue = base
			facing = dir
			for i in range(1, 16):
				for j in range(-3, 4):
					reserved[base + dir*i + side*j] = true
			return


func _lane() -> void:
	if avenue == Vector2i.ZERO:
		return
	var base := avenue
	var dir := facing
	var side := Vector2i(-dir.y, dir.x)
	for i in range(1, 15):
		for j in range(-3, 4):
			var tile := base + dir*i + side*j
			if w.terrain_at(tile.x, tile.y) == Terrain.FOREST:
				w.clear_forest(tile.x, tile.y)
			if j == 0:
				w.place_road(tile.x, tile.y)
	lane = base
	# Each order names a building, distance along the street and side offset.
	var divided := w.setting_id in ["china_song", "korea_joseon2", "japan_muromachi"]
	var shops := 12 if divided else 10
	var orders := [["temple", 7, 1], ["clinic", 4, -1], ["guardpost", shops, -1], ["school", 6, -1],
		["market", 8, -1], ["shop", shops, 1], ["well", 12, -3], ["well", 12, 3],
		["theatre", 5, 1], ["theatre", 3, 1], ["tradepost", 1, 1], ["tradepost", 1, -1], ["firehouse", 3, -1]]
	var small := w.setting_id in ["china_tang", "korea_goryeo"]
	if small:
		orders = [["temple", 12, -1], ["clinic", 4, -1], ["guardpost", 8, -1], ["school", 6, -1],
			["market", 13, 1], ["shop", 11, 1], ["well", 10, -3], ["well", 10, 3],
			["theatre", 7, 1], ["tavern", 5, 1], ["guardpost", 4, 1], ["firehouse", 3, 1],
			["tradepost", 1, 1], ["tradepost", 1, -1]]
		if w.setting_id == "korea_goryeo":
			orders[8] = ["temple", 6, 1]
			orders[9] = ["tavern", 4, 1]
			orders[10] = ["guardpost", 11, -1]
	if w.setting_id == "china_ming":
		orders = [["temple", 12, 1], ["clinic", 12, -1], ["guardpost", 8, -1], ["school", 6, -1], ["market", 7, 1], ["shop", 9, 1], ["well", 9, -1], ["market", 3, -1], ["market", 3, 1], ["market", 1, 1], ["market", 1, -1]]
	for order in orders:
		var n := BuildingDB.get_def(order[0]).size
		var a := base + dir*int(order[1]) + side*int(order[2])
		var b := a + (dir+side*int(order[2]))*(n-1)
		w.place(order[0], mini(a.x, b.x), mini(a.y, b.y))
	var gardens := range(8, 14) if small else range(10, 15)
	var homes := range(9, 11) if small else range(11, 15)
	# Two separated pairs prevent a central 2x2 merger that would leave
	# edge plots stranded. Reserve one corner for a shop or workplace.
	if divided:
		gardens = range(9, 15)
		homes = [10, 11, 13, 14]
	if w.setting_id == "china_ming":
		gardens = range(8, 12)
		homes = range(10, 12)
	for i in gardens:
		for j in [-3, 3]:
			var t: Vector2i = base + dir*i + side*j
			w.place("garden", t.x, t.y)
	for i in homes:
		for j in [-2, -1, 1, 2]:
			var t: Vector2i = base + dir*i + side*j
			if divided and i >= 13 and j < 0:
				if i == 13 and j == -1:
					var end := t + dir - side
					var amenity := "tradepost" if w.setting_id == "china_song" else "market"
					w.place(amenity, mini(t.x, end.x), mini(t.y, end.y))
				continue
			w.place("house", t.x, t.y)
	centre = base + dir*12
