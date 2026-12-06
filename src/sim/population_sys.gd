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
	var scores := EconomySys.LocalLabor.settlement_scores(w)
	var groups_by_access := [[],[],[],[]]
	for b: Building in w.buildings.values():
		if not b.def.is_house() or not b.has_road:
			continue
		if HousingDB.cap(maxi(1, b.tier)) - b.pop - b.incoming <= 0:
			continue
		if not w.linked_to_entry(b.access):
			continue
		groups_by_access[scores.get(b.id,0)].append(b)
	var groups := 1.0 + w.pop / 150.0
	if w.season() == 0:
		groups *= 1.5
	groups *= clampf(w.sentiment / 60.0, 0.4, 1.6)
	var n_groups := int(groups)
	if w.rng.randf() < groups - n_groups:
		n_groups += 1
	var rank := 3
	for i in n_groups:
		# Job and food, job only, food only, then any connected lot.
		while rank>=0 and groups_by_access[rank].is_empty():
			rank -= 1
		if rank<0:
			return
		var open: Array = groups_by_access[rank]
		var k := w.rng.randi() % open.size()
		var house: Building = open[k]
		var room := HousingDB.cap(maxi(1, house.tier)) - house.pop - house.incoming
		var n := mini(Balance.IMMIGRANT_GROUP, room)
		if n > 0:
			WalkerSys.spawn_immigrants(w, house, n)
		if room - n <= 0:
			open.remove_at(k)


static func _strollers(w: World) -> void:
	var want := clampi(w.pop / 7, 3, Balance.MAX_VISIBLE_STROLLERS)
	var have := 0
	var commuting := {}
	for wk in w.walkers:
		if wk.kind == Walker.Kind.STROLLER and not wk.dead:
			if wk.dest>0:
				var h := w.buildings.get(wk.home) as Building
				var job := w.buildings.get(wk.dest) as Building
				if h==null or job==null or job.paused or not h.ledger.get("jobs",{}).has(str(wk.dest)):
					WalkerSys.kill(w,wk)
					continue
				commuting[wk.home] = true
			have += 1
	if have >= want:
		return
	var homes: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.pop > 0 and b.access.x >= 0:
			homes.append(b)
	if homes.is_empty():
		return
	# Replace part of the ambient budget with workers following the real
	# path to their jobs. These trips never create wages, cargo or services.
	var budget := mini(3,want-have)
	var start := (w.months*Balance.DAYS_PER_MONTH+w.day)*2 % homes.size()
	for i in homes.size():
		if budget<=0 or commuting.size()>=maxi(1,want*2/3):
			break
		var h := homes[(start+i)%homes.size()]
		if not commuting.has(h.id) and _commute(w,h):
			commuting[h.id] = true
			budget -= 1
	for i in budget:
		var house := homes[w.rng.randi() % homes.size()]
		WalkerSys.spawn_stroller(w, house, STROLL_ROLES[w.rng.randi() % STROLL_ROLES.size()])


static func _commute(w: World, h: Building) -> bool:
	for id in h.ledger.get("jobs",{}):
		var job := w.buildings.get(int(id)) as Building
		if job==null or job.paused or job.access.x<0 or job.access==h.access:
			continue
		var role := job.def.roamer_role
		if role<0:
			role = Roles.FARMER if job.def.farm!="" else (Roles.FISHER if job.def.produce=="fish" else Roles.WORKER)
		var wk := WalkerSys._new_at(w,Walker.Kind.STROLLER,role,h.access,h.id)
		# BACK is the directed-path mode for a stroller. The destination
		# and house IDs identify this as a commute when saving or inspecting.
		wk.state = Walker.State.BACK
		wk.dest = job.id
		wk.seed = h.id*997+job.id
		if WalkerSys._set_path(w,wk,job.access):
			w.add_walker(wk)
			return true
	return false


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
