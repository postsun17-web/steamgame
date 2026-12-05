class_name EconomySys
extends RefCounted
## Labour allocation, production, farming seasons and the walkers that move goods.


static func daily(w: World) -> void:
	if w.labor_dirty or w.day % 5 == 0:
		assign_labor(w)
	for b: Building in w.buildings.values():
		var d := b.def
		if b.cooldown > 0:
			b.cooldown -= 1
		if d.is_house() or b.paused:
			continue
		if not b.has_road:
			continue
		if d.farm != "":
			_farm_day(w, b)
		elif d.produce != "" and d.cycle_days > 0:
			_produce_day(w, b)
		if b.out_stock > 0:
			_dispatch_porter(w, b)
		if d.service != "" and d.roamer_role >= 0:
			_dispatch_roamer(w, b)
		if d.service == "food":
			_restock_market(w, b)


static func monthly(w: World) -> void:
	for b: Building in w.buildings.values():
		if b.def.farm != "":
			_farm_month(w, b)


# =======================================================================================
# Labour
# =======================================================================================

## Hands the workforce out by category priority; within a category every workplace gets
## the same share when there are not enough hands.
static func assign_labor(w: World) -> void:
	w.labor_dirty = false
	var total_pop := 0
	for b: Building in w.buildings.values():
		if b.def.is_house():
			total_pop += b.pop
	w.pop = total_pop
	w.workforce = int(total_pop * Balance.WORKER_RATIO)
	var remaining := w.workforce
	var jobs := 0
	var by_cat := {}
	for b: Building in w.buildings.values():
		if b.def.workers <= 0:
			continue
		jobs += b.def.workers
		if b.paused or not b.has_road:
			b.staff = 0
			continue
		if not by_cat.has(b.def.cat):
			by_cat[b.def.cat] = []
		(by_cat[b.def.cat] as Array).append(b)
	var cats: Array = w.labor_priority.duplicate()
	for c in by_cat:
		if not cats.has(c):
			cats.append(c)
	for cat in cats:
		if not by_cat.has(cat):
			continue
		var list: Array = by_cat[cat]
		var need := 0
		for b: Building in list:
			need += b.def.workers
		if remaining >= need:
			for b: Building in list:
				b.staff = b.def.workers
			remaining -= need
		else:
			var ratio := float(remaining) / float(maxi(1, need))
			var given := 0
			for b: Building in list:
				b.staff = int(floor(b.def.workers * ratio))
				given += b.staff
			var spare := remaining - given
			for b: Building in list:
				if spare <= 0:
					break
				if b.staff < b.def.workers:
					b.staff += 1
					spare -= 1
			remaining = 0
	w.jobs = jobs
	w.employed = w.workforce - remaining


# =======================================================================================
# Production
# =======================================================================================

static func _produce_day(w: World, b: Building) -> void:
	if b.staff <= 0:
		return
	if b.out_stock >= b.def.batch * 4:
		return
	var rate := b.staff_ratio() / float(b.def.cycle_days)
	if b.def.produce == "fish" and w.season() == 3:
		rate *= 0.6
	b.prog += rate
	if b.prog >= 1.0:
		b.prog -= 1.0
		b.out_stock += b.def.batch


static func paddy_stage(month: int) -> int:
	if month == 4 or month == 5:
		return 1
	if month >= 6 and month <= 8:
		return 2
	if month == 9:
		return 3
	return 0


static func field_stage(month: int) -> int:
	match month:
		3, 4, 6, 7:
			return 1
		8:
			return 2
		5, 9:
			return 3
	return 0


static func _farm_day(w: World, b: Building) -> void:
	var st := paddy_stage(w.month) if b.def.farm == "paddy" else field_stage(w.month)
	if st > 0 and b.staff > 0:
		var season_days := 180.0 if b.def.farm == "paddy" else 90.0
		b.grow = minf(1.0, b.grow + b.staff_ratio() / season_days)
	var shown := st if b.grow > 0.02 else 0
	if shown != b.stage:
		b.stage = shown
		w.building_changed.emit(b)


static func _farm_month(w: World, b: Building) -> void:
	var harvest := false
	var share := 1.0
	if b.def.farm == "paddy":
		harvest = w.month == Balance.PADDY_HARVEST_MONTH
	else:
		harvest = Balance.FIELD_HARVEST_MONTHS.has(w.month)
		share = 0.5
	if harvest and b.grow > 0.0:
		var amount := int(roundf(b.def.yield_year * share * b.grow * w.soil_quality(b) * _farm_bonus(w)))
		b.out_stock += amount
		b.grow = 0.0
		if amount > 0:
			w.post("good", "notice.harvest", [b.def.name_key(), amount], Vector2i(b.x, b.y))
	var st := paddy_stage(w.month) if b.def.farm == "paddy" else field_stage(w.month)
	var shown := st if b.grow > 0.02 else 0
	if shown != b.stage:
		b.stage = shown
		w.building_changed.emit(b)


static func _farm_bonus(w: World) -> float:
	return [1.15, 1.0, 0.88][clampi(w.difficulty, 0, 2)]


# =======================================================================================
# Walker dispatch
# =======================================================================================

static func _dispatch_porter(w: World, b: Building) -> void:
	var allowed := mini(3, 1 + b.out_stock / 80)
	if b.walkers_out >= allowed:
		return
	if b.out_stock < Balance.PORTER_LOAD and b.idle_days < 2 and b.def.farm == "":
		b.idle_days += 1
		return
	var st := WalkerSys.nearest_storage(w, b.access, b.def.produce, true)
	if st == null:
		b.idle_days += 1
		if b.idle_days % 90 == 5:
			w.post("warn", "notice.no_storage", [b.def.name_key()], Vector2i(b.x, b.y))
		return
	var amount := mini(b.out_stock, Balance.PORTER_LOAD)
	if WalkerSys.spawn_porter(w, b, st, amount) != null:
		b.idle_days = 0


static func _dispatch_roamer(w: World, b: Building) -> void:
	if b.cooldown > 0 or b.walkers_out > 0:
		return
	if b.def.workers > 0 and b.staff_ratio() < 0.2:
		return
	if WalkerSys.spawn_roamer(w, b) != null:
		b.cooldown = int(ceil(Balance.ROAMER_COOLDOWN_DAYS / maxf(0.34, b.staff_ratio())))


static func _restock_market(w: World, b: Building) -> void:
	if b.buyer_out > 0 or b.staff <= 0:
		return
	if b.stored_food() > b.def.store_food * 0.5:
		return
	var st := WalkerSys.nearest_storage(w, b.access, "", false)
	if st != null:
		WalkerSys.spawn_buyer(w, b, st)
