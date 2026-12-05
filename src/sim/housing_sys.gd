class_name HousingSys
extends RefCounted
## Houses eat, lose services over time, and climb or fall through the tiers.


static func daily(w: World) -> void:
	for b: Building in w.buildings.values():
		if not b.def.is_house():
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


static func met(w: World, b: Building, need: String) -> bool:
	match need:
		"road":
			return b.has_road
		"water":
			return w.water_cov[b.y * w.w + b.x] > 0
		"food":
			return b.stored_food() > 0 and b.hungry_days < 10
		"market":
			return b.svc.has("market")
		"health":
			return b.svc.has("health")
		"safety":
			return b.svc.has("safety")
		"edu":
			return b.svc.has("edu")
		"religion":
			return b.svc.has("religion")
		"culture":
			return b.svc.has("culture")
	return false


## Highest tier whose needs (and those of every tier below) are all met.
static func target_tier(w: World, b: Building) -> int:
	if b.pop <= 0:
		return 0
	var t := 0
	for i in range(1, HousingDB.MAX_TIER + 1):
		var ok := true
		for need: String in HousingDB.tier(i)["needs"]:
			if not met(w, b, need):
				ok = false
				break
		if not ok:
			break
		t = i
	return t


static func _evolve(w: World, b: Building) -> void:
	# What stands between this house and the next tier (shown in the info panel).
	var miss: Array[String] = []
	if b.tier < HousingDB.MAX_TIER:
		for need: String in HousingDB.tier(maxi(1, b.tier + 1))["needs"]:
			if not met(w, b, need):
				miss.append(need)
		if b.tier == 0 and not b.has_road:
			miss = ["road"]
	b.missing = miss
	if b.pop <= 0:
		if b.tier != 0 and b.incoming <= 0:
			b.tier = 0
			b.variant = b.id % int(HousingDB.tier(0)["variants"])
			b.devolve_days = 0
			w.layout_dirty = true
			w.building_changed.emit(b)
		return
	var target := target_tier(w, b)
	if target > b.tier:
		b.tier += 1
		b.devolve_days = 0
		b.variant = (b.id + b.tier) % int(HousingDB.tier(b.tier)["variants"])
		w.layout_dirty = true
		w.building_changed.emit(b)
	elif target < b.tier:
		b.devolve_days += Balance.EVOLVE_CHECK_DAYS
		if b.devolve_days >= Balance.DEVOLVE_GRACE_DAYS:
			b.devolve_days = 0
			if target == 0 and b.tier <= 1:
				# No road for a long time: the household gives up and leaves.
				_evict(w, b, b.pop)
				return
			b.tier = maxi(1, b.tier - 1)
			b.variant = (b.id + b.tier) % int(HousingDB.tier(b.tier)["variants"])
			var excess := b.pop - HousingDB.cap(b.tier)
			if excess > 0:
				_evict(w, b, excess)
			w.layout_dirty = true
			w.building_changed.emit(b)
			w.post("warn", "notice.house_declined", [], Vector2i(b.x, b.y))
	else:
		b.devolve_days = 0


static func _evict(w: World, b: Building, n: int) -> void:
	n = mini(n, b.pop)
	if n <= 0:
		return
	b.pop -= n
	w.pop -= n
	w.labor_dirty = true
	WalkerSys.spawn_emigrants(w, b, n)
	if b.pop <= 0:
		b.tier = 0
		b.store.clear()
		b.svc.clear()
		b.variant = b.id % int(HousingDB.tier(0)["variants"])
	w.building_changed.emit(b)
