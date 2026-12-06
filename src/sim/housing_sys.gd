class_name HousingSys
extends RefCounted
## Houses eat, lose services over time, and climb or fall through the tiers. Four tiled
## houses standing in a square grow together into a manor; a manor that falls back to
## tier 3 splits into four houses again.

const BLOCK_OFFSETS: Array[Vector2i] = [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1)]


static func daily(w: World) -> void:
	for b: Building in w.buildings.values():
		if not b.def.is_house() or not w.buildings.has(b.id):
			continue
		# Services wear off unless a walker keeps visiting.
		if not b.svc.is_empty():
			for k in b.svc.keys():
				var left := int(b.svc[k]) - 1
				if left <= 0:
					b.svc.erase(k)
				else:
					b.svc[k] = left
		if b.pop > 0:
			_eat(b)
		if (w.day + b.id) % Balance.EVOLVE_CHECK_DAYS == 0:
			_evolve(w, b)


## Household goods wear out.
static func monthly(w: World) -> void:
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		_use(b, "cloth", Balance.CLOTH_PER_PERSON_MONTH)
		_use(b, "pottery", Balance.POTTERY_PER_PERSON_MONTH)


static func _use(b: Building, good: String, per_person: float) -> void:
	var have := b.stored(good)
	if have > 0:
		b.store[good] = maxi(0, have - int(ceil(b.pop * per_person)))


static func _eat(b: Building) -> void:
	b.prog += b.pop * Balance.FOOD_PER_PERSON_MONTH / float(Balance.DAYS_PER_MONTH)
	var want := int(b.prog)
	if want <= 0:
		return
	b.prog -= want
	var left := want
	while left > 0:
		# Eat from the fullest larder shelf first so variety lasts.
		var best := ""
		var best_n := 0
		for g in Goods.FOODS:
			var n := b.stored(g)
			if n > best_n:
				best_n = n
				best = g
		if best == "":
			break
		var take := mini(left, best_n)
		b.store[best] = best_n - take
		left -= take
	if left > 0:
		b.hungry_days += 1
	else:
		b.hungry_days = maxi(0, b.hungry_days - 2)


static func watered(w: World, b: Building) -> bool:
	var n := b.def.size
	for j in n:
		for i in n:
			if w.water_cov[(b.y + j) * w.w + b.x + i] > 0:
				return true
	return false


static func land_value(w: World, b: Building) -> int:
	var best := -999
	var n := b.def.size
	for j in n:
		for i in n:
			best = maxi(best, w.des[(b.y + j) * w.w + b.x + i])
	return best


## Is one requirement of tier `t` met by this house?
static func met(w: World, b: Building, need: String, t: int = 0) -> bool:
	match need:
		"road":
			return b.has_road
		"water":
			return watered(w, b)
		"food":
			return b.stored_food() > 0 and b.hungry_days < 10
		"variety":
			return b.food_kinds() >= 2
		"comforts":
			# Imported goods continue to qualify established estates from older saves.
			if w.comforts >= 2.0:
				return true
			match SettingDB.nation_of(w.setting_id):
				"china":
					return w.favor >= 60 and int(w.civic.get("a2",0)) >= 3
				"japan":
					var partners := 0
					for district in 3:
						if int(w.civic.get("trust%d" % district,50)) >= 70:
							partners += 1
					return partners >= 2
			return false
		"cloth", "pottery":
			return b.stored(need) > 0
		"des":
			return land_value(w, b) >= HousingDB.des_need(t)
		"block":
			return b.def.size > 1 or not find_block(w, b, false).is_empty()
	# Everything else is a service brought by a walker.
	return b.svc.has(need)


## Highest tier whose needs (and those of every tier below) are all met.
static func target_tier(w: World, b: Building) -> int:
	if b.pop <= 0:
		return 0
	var t := 0
	for i in range(1, HousingDB.MAX_TIER + 1):
		var ok := true
		for need: String in HousingDB.tier(i)["needs"]:
			if not met(w, b, need, i):
				ok = false
				break
		if not ok:
			break
		t = i
	return t


## The four houses of a 2x2 square containing `b` that could become a manor: all lived-in
## tier-3 plots. With `ready` every one of them must also meet the other tier-4 needs.
static func find_block(w: World, b: Building, ready: bool) -> Array[Building]:
	for o in BLOCK_OFFSETS:
		var x0 := b.x + o.x
		var y0 := b.y + o.y
		var group: Array[Building] = []
		for j in 2:
			for i in 2:
				var h := w.building_at(x0 + i, y0 + j)
				if h == null or h.def_id != "house" or h.tier != 3 or h.pop <= 0:
					break
				if ready and target_tier(w, h) < HousingDB.BIG_TIER:
					break
				group.append(h)
		if group.size() == 4:
			return group
	return []


static func _missing(w: World, b: Building) -> Array[String]:
	var miss: Array[String] = []
	if b.tier >= HousingDB.MAX_TIER:
		return miss
	if b.tier == 0 and not b.has_road:
		return ["road"]
	var next := maxi(1, b.tier + 1)
	for need: String in HousingDB.tier(next)["needs"]:
		if not met(w, b, need, next):
			miss.append(need)
	return miss


static func _evolve(w: World, b: Building) -> void:
	# What stands between this house and the next tier (shown in the info panel).
	b.missing = _missing(w, b)
	if b.pop <= 0:
		if b.def.size > 1 and b.incoming <= 0:
			_split(w, b)
		elif b.tier != 0 and b.incoming <= 0:
			b.tier = 0
			b.variant = b.id % int(HousingDB.tier(0)["variants"])
			b.devolve_days = 0
			w.layout_dirty = true
			w.building_changed.emit(b)
		return
	var target := target_tier(w, b)
	if target > b.tier:
		if b.tier == 3 and b.def.size == 1:
			var group := find_block(w, b, true)
			if not group.is_empty():
				_merge(w, group)
			return
		b.tier += 1
		b.devolve_days = 0
		b.variant = (b.id + b.tier) % int(HousingDB.tier(b.tier)["variants"])
		w.layout_dirty = true
		w.building_changed.emit(b)
		if b.tier == HousingDB.MAX_TIER:
			w.post("good", "notice.house_top", [], Vector2i(b.x, b.y))
	elif target < b.tier:
		b.devolve_days += Balance.EVOLVE_CHECK_DAYS
		if b.devolve_days >= Balance.DEVOLVE_GRACE_DAYS:
			b.devolve_days = 0
			if target == 0 and b.tier <= 1:
				# No road for a long time: the household gives up and leaves.
				_evict(w, b, b.pop)
				return
			w.post("warn", "notice.house_declined", [], Vector2i(b.x, b.y))
			if b.def.size > 1 and b.tier == HousingDB.BIG_TIER:
				_split(w, b)
				return
			b.tier = maxi(1, b.tier - 1)
			b.variant = (b.id + b.tier) % int(HousingDB.tier(b.tier)["variants"])
			var excess := b.pop - HousingDB.cap(b.tier)
			if excess > 0:
				_evict(w, b, excess)
			w.layout_dirty = true
			w.building_changed.emit(b)
	else:
		b.devolve_days = 0


## Four houses become one manor that keeps their people, larders and services.
static func _merge(w: World, group: Array[Building]) -> void:
	var x0 := group[0].x
	var y0 := group[0].y
	var total := 0
	var incoming := 0
	var store := {}
	var svc := {}
	for h in group:
		x0 = mini(x0, h.x)
		y0 = mini(y0, h.y)
		total += h.pop
		incoming += h.incoming
		for g in h.store:
			store[g] = int(store.get(g, 0)) + int(h.store[g])
		for s in h.svc:
			svc[s] = maxi(int(svc.get(s, 0)), int(h.svc[s]))
	var old_ids: Array[int] = []
	for h in group:
		old_ids.append(h.id)
		w.remove_building(h, 0.0)
	var m := w.place("manor", x0, y0, true, false)
	if m == null:
		# Should not happen (the four tiles were just freed); do not lose the people silently.
		w.pop -= total
		return
	m.tier = HousingDB.BIG_TIER
	m.pop = total
	m.store = store
	m.svc = svc
	m.incoming = incoming
	_retarget(w, old_ids, m.id)
	m.variant = m.id % int(HousingDB.tier(m.tier)["variants"])
	m.missing = _missing(w, m)
	w.layout_dirty = true
	w.labor_dirty = true
	w.building_changed.emit(m)
	w.post("good", "notice.house_merged", [], Vector2i(x0, y0))


## A manor falls apart into four tier-3 houses (or empty plots when nobody is left).
static func _split(w: World, m: Building) -> void:
	var x0 := m.x
	var y0 := m.y
	var people := m.pop
	var store := m.store
	var svc := m.svc
	w.remove_building(m, 0.0)
	var room := HousingDB.cap(3)
	var parts: Array[Building] = []
	for j in 2:
		for i in 2:
			var h := w.place("house", x0 + i, y0 + j, true, false)
			if h != null:
				parts.append(h)
	var left := people
	for k in parts.size():
		var h := parts[k]
		var n := mini(room, int(ceil(float(left) / float(parts.size() - k))))
		left -= n
		h.pop = n
		h.tier = 3 if n > 0 else 0
		h.variant = (h.id + h.tier) % int(HousingDB.tier(h.tier)["variants"])
		h.svc = svc.duplicate()
		for g in store:
			h.store[g] = int(store[g]) / parts.size()
		w.building_changed.emit(h)
	if left > 0:
		# More people than four houses hold: the rest leave town.
		w.pop -= left
		if not parts.is_empty():
			WalkerSys.spawn_emigrants(w, parts[0], left)
	if not parts.is_empty():
		parts[0].incoming = m.incoming
		_retarget(w, [m.id], parts[0].id)
	w.layout_dirty = true
	w.labor_dirty = true


## Newcomers already on the road to a house that merged or split go to its successor.
static func _retarget(w: World, old_ids: Array[int], new_id: int) -> void:
	for wk in w.walkers:
		if wk.kind == Walker.Kind.IMMIGRANT and old_ids.has(wk.dest):
			wk.dest = new_id


static func _evict(w: World, b: Building, n: int) -> void:
	n = mini(n, b.pop)
	if n <= 0:
		return
	b.pop -= n
	w.pop -= n
	w.labor_dirty = true
	WalkerSys.spawn_emigrants(w, b, n)
	if b.pop <= 0 and b.def.size == 1:
		b.tier = 0
		b.store.clear()
		b.svc.clear()
		b.variant = b.id % int(HousingDB.tier(0)["variants"])
	w.building_changed.emit(b)
