extends SceneTree
## Regression for the Tang III residential goal only. No sandbox, grants or direct
## resident, stock, service, ledger or tier edits. The layout follows seed 83003.
## godot --headless --path . -s res://tests/tang_neighborhood_test.gd
## Append -- extended verbose for the two-year trade and recovery scenario.
var w: World
var lots: Array[Vector2i] = []
var failed := false
var avenue: Vector2i


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", message)


func _place(kind: String, offset: Vector2i) -> void:
	var at := avenue + offset
	_check(w.place(kind, at.x, at.y) != null, "cannot build %s at %s" % [kind, at])


func _grid() -> void:
	for j in range(-15, 16):
		for i in range(-15, 16):
			if i == 0 and j == 0:
				continue
			var t := w.start + Vector2i(i,j)
			if w.terrain_at(t.x,t.y) == Terrain.FOREST:
				w.clear_forest(t.x,t.y)
			if i % 5 == 0 or j % 5 == 0:
				w.place_road(t.x,t.y)
			if w.road_at(t.x,t.y) == 0 and w.building_at(t.x,t.y) == null:
				lots.append(t)
	lots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return w.start.distance_squared_to(a) < w.start.distance_squared_to(b))


func _street() -> void:
	avenue = w.start + Vector2i(-15,-6)
	_check(w.linked_to_entry(avenue), "west street must connect to the city")
	for i in range(1,15):
		for j in range(-3,4):
			var t := avenue + Vector2i(-i,j)
			if w.terrain_at(t.x,t.y) == Terrain.FOREST:
				w.clear_forest(t.x,t.y)
			if j == 0:
				_check(w.place_road(t.x,t.y), "cannot extend the west street")
	_place("temple", Vector2i(-8,-3))
	_place("clinic", Vector2i(-5,1))
	_place("guardpost", Vector2i(-8,1))
	_place("school", Vector2i(-7,1))
	_place("market", Vector2i(-14,-2))
	_place("shop", Vector2i(-11,-1))
	_place("well", Vector2i(-10,3))
	_place("well", Vector2i(-10,-3))
	for i in range(8,14):
		for j in [-3,3]:
			var t := Vector2i(-i,-j)
			if w.building_at(avenue.x+t.x, avenue.y+t.y) == null:
				_place("garden", t)
	for i in [9,10]:
		for j in [2,1,-1,-2]:
			_place("house", Vector2i(-i,j))
	_place("weaver", Vector2i(1,-2))
	var fields := 0
	for t in lots:
		if Scenario._touches_road(w,t.x,t.y,3,1) and w.can_place(BuildingDB.get_def("field"),t.x,t.y) == "":
			if w.place("field",t.x,t.y) != null:
				fields += 1
				if fields == 9:
					break
	_check(fields == 9, "nine paid fields")


func _settle(rect: Rect2i) -> void:
	for t in lots:
		if not rect.has_point(t) or not Scenario._touches_road(w,t.x,t.y,1,1):
			continue
		if w.can_place(BuildingDB.get_def("house"),t.x,t.y) == "":
			_check(w.place("house",t.x,t.y) != null, "cannot build housing near the fields")


func _expand(month: int) -> void:
	# Hire woodcutters before ordering the second market. The two trading
	# posts import rice and finance the recovery with timber and textiles.
	match month:
		4:
			_settle(Rect2i(w.start + Vector2i(-5,-5), Vector2i(7,5)))
			_place("lumber",Vector2i(2,7))
			_check(w.take_loan(), "one normal loan")
		6:
			w.wage = 8
			w.tax_rate = 10
			TradeSys.set_policy(w,"rice",TradeSys.MODE_IMPORT,250)
		8:
			_place("tradepost",Vector2i(-3,-2))
			_place("weaver",Vector2i(-5,-2))
			_place("market",Vector2i(-3,1))
			_settle(Rect2i(w.start + Vector2i(-1,-5), Vector2i(4,6)))
			TradeSys.set_policy(w,"wood",TradeSys.MODE_EXPORT,35)
			TradeSys.set_policy(w,"cloth",TradeSys.MODE_EXPORT,12)
			w.labor_priority.assign(["commerce","public","culture","industry","port","food","housing","defense"])
		10:
			_place("tradepost",Vector2i(3,2))
			_place("weaver",Vector2i(1,2))


func _init() -> void:
	w = Scenario.new_game(CampaignDB.start_opts("china_tang_3","Campaign"))
	_check(not w.sandbox and w.mission == "china_tang_3", "real campaign rules")
	var original: Building
	for b: Building in w.buildings.values():
		if b.def_id == "market":
			original = b
	_grid()
	_street()
	for g in Goods.ALL:
		TradeSys.set_policy(w,g,TradeSys.MODE_NONE,0)
	_check(original != null and w.demolish(original.x,original.y) == "building", "relocate the original market")
	w.labor_priority.assign(["commerce","public","culture","industry","food","port","defense","housing"])
	var first := 0
	var longest := 0
	var streak := 0
	var extended := OS.get_cmdline_user_args().has("extended")
	for month in (24 if extended else 15):
		if extended:
			_expand(month)
		for tick in Balance.DAYS_PER_MONTH * Balance.TICKS_PER_DAY:
			if not w.decision.is_empty():
				EventSys.choose(w,0 if w.decision.kind == "court" else EventSys.default_choice(w))
			w.step()
		var plots := MissionSys.value(w,["tier",4,8])
		if plots >= 8:
			if first == 0:
				first = w.months
			streak += 1
			longest = maxi(longest,streak)
		else:
			streak = 0
		if OS.get_cmdline_user_args().has("verbose"):
			print("month ",w.months," plots ",plots," pop ",w.pop," food ",w.food_total()," treasury ",w.money)
	_check(first > 0 and first <= 6, "eight tier-four plots by the sixth month")
	_check(longest >= 6, "both manors stay at tier four for at least six consecutive months")
	_check(w.money >= 0, "non-negative closing treasury")
	if extended:
		_check(streak >= 6, "both manors maintained for the last six months")
		_check(w.trade_total >= 4000, "trade goal reached using actual sales")
	print("Tang III neighbourhood: first goal month ",first,", longest streak ",longest,
		", final streak ",streak,", treasury ",w.money,", debt ",w.loan,", trade ",w.trade_total)
	quit(1 if failed else 0)
