class_name PopulationSys
extends RefCounted
## Migration, births and deaths, and the ambient townsfolk seen on the streets.

const STROLL_ROLES: Array[int] = [
	Roles.CITIZEN, Roles.WOMAN, Roles.CITIZEN, Roles.WOMAN, Roles.CHILD, Roles.FARMER,
	Roles.WORKER, Roles.WATER, Roles.FISHER,
]


static func daily(w: World) -> void:
	var total := 0
	var cap := 0
	for b: Building in w.buildings.values():
		if b.def.is_house():
			total += b.pop
			cap += HousingDB.cap(maxi(1, b.tier))
	w.pop = total
	w.housing_cap = cap
	if w.day % Balance.IMMIGRATION_INTERVAL_DAYS == 0:
		_immigration(w)
	_strollers(w)


static func _immigration(w: World) -> void:
	if w.entry.x < 0 or w.sentiment < 35.0:
		return
	var open: Array[Building] = []
	for b: Building in w.buildings.values():
		if not b.def.is_house() or not b.has_road:
			continue
		if HousingDB.cap(maxi(1, b.tier)) - b.pop - b.incoming <= 0:
			continue
		if not w.linked_to_entry(b.access):
			continue
		open.append(b)
	if open.is_empty():
		return
	var groups := 1.0 + w.pop / 150.0
	if w.season() == 0:
		groups *= 1.5
	groups *= clampf(w.sentiment / 60.0, 0.4, 1.6)
	var n_groups := int(groups)
	if w.rng.randf() < groups - n_groups:
		n_groups += 1
	for i in n_groups:
		if open.is_empty():
			break
		var k := w.rng.randi() % open.size()
		var house := open[k]
		var room := HousingDB.cap(maxi(1, house.tier)) - house.pop - house.incoming
		var n := mini(Balance.IMMIGRANT_GROUP, room)
		if n > 0:
			WalkerSys.spawn_immigrants(w, house, n)
		if room - n <= 0:
			open.remove_at(k)


static func _strollers(w: World) -> void:
	var want := clampi(w.pop / 7, 3, Balance.MAX_VISIBLE_STROLLERS)
	var have := 0
	for wk in w.walkers:
		if wk.kind == Walker.Kind.STROLLER:
			have += 1
	if have >= want:
		return
	var homes: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.pop > 0 and b.access.x >= 0:
			homes.append(b)
	if homes.is_empty():
		return
	for i in mini(3, want - have):
		var house := homes[w.rng.randi() % homes.size()]
		WalkerSys.spawn_stroller(w, house, STROLL_ROLES[w.rng.randi() % STROLL_ROLES.size()])


static func monthly(w: World) -> void:
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		var room := HousingDB.cap(maxi(1, b.tier)) - b.pop - b.incoming
		if room > 0 and w.rng.randf() < b.pop * Balance.BIRTH_RATE_MONTH * (1.4 if b.hungry_days == 0 else 0.4):
			b.pop += 1
			w.pop += 1
		var death := Balance.DEATH_RATE_MONTH * (3.0 if b.hungry_days > 15 else 1.0)
		if b.pop > 1 and w.rng.randf() < b.pop * death:
			b.pop -= 1
			w.pop -= 1
		# Unhappy cities bleed people.
		if w.sentiment < 30.0 and w.rng.randf() < 0.12:
			HousingSys._evict(w, b, 1 + w.rng.randi() % 2)
	w.labor_dirty = true
