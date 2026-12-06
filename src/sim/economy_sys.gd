class_name EconomySys
extends RefCounted
## Labour allocation, production, farming seasons and the walkers that move goods.

## Products that are not stocked in storehouses but kept as city-wide counters.
const COUNTER_GOODS: Array[String] = ["tools", "materials", "weapons"]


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
			if d.consume != "":
				_fetch_input(w, b)
		if b.out_stock > 0:
			_dispatch_porter(w, b)
		if d.service != "" and d.roamer_role >= 0:
			_dispatch_roamer(w, b)
		if d.is_vendor():
			_restock_vendor(w, b)


static func monthly(w: World) -> void:
	if w.festival_cd > 0:
		w.festival_cd -= 1
	for b: Building in w.buildings.values():
		var d := b.def
		if d.farm != "":
			_farm_month(w, b)
		if d.supply != "" and b.has_road and not b.paused:
			var got := w.take_stock(d.supply, d.supply_n)
			var closed := got < d.supply_n
			if closed != b.closed:
				b.closed = closed
				w.building_changed.emit(b)
				if closed:
					w.post("warn", "notice.no_supply", [d.name_key(), Goods.name_key(d.supply)], Vector2i(b.x, b.y))


# =======================================================================================
# Labour
# =======================================================================================

const LocalLabor = preload("res://src/sim/local_labor.gd")
const COMMUTE_LIMIT := LocalLabor.LIMIT


static func assign_labor(w: World) -> void:
	LocalLabor.assign(w)


## Returns the actual door-to-door road length, or -1 on a severed route.
static func commute(w: World, home: Building, job: Building) -> int:
	return LocalLabor.commute(w,home,job)


static func worker_count(home: Building) -> int:
	return LocalLabor.worker_count(home)


## Effective output per filled post. Health protects workdays, education raises yield.
static func productivity(site: Building) -> float:
	var trained := float(site.ledger.get("skill",0.0))
	var absence := float(site.ledger.get("absence",0.0))
	return (1.0+0.12*trained)*(1.0-absence)


# =======================================================================================
# Production
# =======================================================================================

static func _produce_day(w: World, b: Building) -> void:
	var d := b.def
	if b.staff <= 0:
		return
	if b.out_stock >= d.batch * 4:
		return
	if COUNTER_GOODS.has(d.produce) and _counter(w, d.produce) >= _counter_cap(d.produce):
		return
	if b.prog < 1.0:
		var rate := b.staff_ratio() * productivity(b) / float(d.cycle_days)
		if d.produce == "fish" and w.season() == 3:
			rate *= 0.6
		b.prog = minf(1.0, b.prog + rate)
	if b.prog < 1.0:
		return
	# A finished batch needs its raw material before it leaves the workshop.
	if d.consume != "":
		if b.in_stock < d.consume_n:
			return
		b.in_stock -= d.consume_n
	b.prog -= 1.0
	match d.produce:
		"tools":
			w.tools = mini(Balance.TOOLS_CAP, w.tools + d.batch)
		"materials":
			w.materials = mini(Balance.MATERIALS_CAP, w.materials + d.batch)
		"weapons":
			w.weapons = mini(Balance.WEAPONS_CAP, w.weapons + d.batch)
		_:
			b.out_stock += d.batch


static func _counter(w: World, good: String) -> int:
	match good:
		"tools":
			return w.tools
		"weapons":
			return w.weapons
	return w.materials


static func _counter_cap(good: String) -> int:
	match good:
		"tools":
			return Balance.TOOLS_CAP
		"weapons":
			return Balance.WEAPONS_CAP
	return Balance.MATERIALS_CAP


## Sends a hand to the nearest storehouse when the raw material runs low.
static func _fetch_input(w: World, b: Building) -> void:
	if b.buyer_out > 0 or b.staff <= 0 or b.in_stock >= b.def.consume_n:
		return
	var st := WalkerSys.nearest_storage(w, b.access, [b.def.consume], false)
	if st == null:
		b.idle_days += 1
		if b.idle_days % 120 == 10:
			w.post("warn", "notice.no_input", [b.def.name_key(), Goods.name_key(b.def.consume)], Vector2i(b.x, b.y))
		return
	if WalkerSys.spawn_buyer(w, b, st) != null:
		b.idle_days = 0


static func farm_stage(kind: String, month: int) -> int:
	match kind:
		"paddy":
			return paddy_stage(month)
		"orchard":
			if month >= 3 and month <= 7:
				return 1
			return 2 if month == 8 or month == 9 else 0
	return field_stage(month)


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
	var kind := b.def.farm
	var st := farm_stage(kind, w.month)
	if st > 0 and b.staff > 0:
		var season_days := 90.0 if kind == "field" else 180.0
		var rate := b.staff_ratio() * productivity(b) / season_days
		if w.effects.has("drought") and not w.irrigated(b):
			rate *= DisasterSys.DROUGHT_GROWTH
		b.grow = minf(1.0, b.grow + rate)
	var shown := st if (b.grow > 0.02 or kind == "orchard") else 0
	if shown != b.stage:
		b.stage = shown
		w.building_changed.emit(b)


static func _farm_month(w: World, b: Building) -> void:
	var kind := b.def.farm
	var harvest := false
	var share := 1.0
	match kind:
		"paddy":
			harvest = w.month == Balance.PADDY_HARVEST_MONTH
		"orchard":
			harvest = w.month == Balance.ORCHARD_HARVEST_MONTH + 1
		_:
			harvest = Balance.FIELD_HARVEST_MONTHS.has(w.month)
			share = 0.5
	if harvest and b.grow > 0.0:
		var bonus := _farm_bonus(w)
		if w.tools >= Balance.TOOLS_PER_HARVEST:
			w.tools -= Balance.TOOLS_PER_HARVEST
			bonus *= Balance.TOOLS_BONUS
		var amount := int(roundf(b.def.yield_year * share * b.grow * w.soil_quality(b) * bonus))
		b.out_stock += amount
		b.grow = 0.0
		if amount > 0:
			w.post("good", "notice.harvest", [b.def.name_key(), amount], Vector2i(b.x, b.y))
	var st := farm_stage(kind, w.month)
	var shown := st if (b.grow > 0.02 or kind == "orchard") else 0
	if shown != b.stage:
		b.stage = shown
		w.building_changed.emit(b)


static func _farm_bonus(w: World) -> float:
	return [1.15, 1.0, 0.88][clampi(w.difficulty, 0, 2)] * (1.0 + w.bonus("farm"))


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
	var st := WalkerSys.nearest_storage(w, b.access, [b.def.produce], true)
	if st == null:
		b.idle_days += 1
		if b.idle_days % 90 == 5:
			w.post("warn", "notice.no_storage", [b.def.name_key()], Vector2i(b.x, b.y))
		return
	var amount := mini(b.out_stock, Balance.PORTER_LOAD)
	if WalkerSys.spawn_porter(w, b, st, amount) != null:
		b.idle_days = 0


static func _dispatch_roamer(w: World, b: Building) -> void:
	if b.cooldown > 0 or b.walkers_out > 0 or b.closed:
		return
	if b.def.workers > 0 and b.staff_ratio() < 0.2:
		return
	if WalkerSys.spawn_roamer(w, b) != null:
		b.cooldown = int(ceil(Balance.ROAMER_COOLDOWN_DAYS / maxf(0.34, b.staff_ratio()*productivity(b))))


## Markets and shops send a buyer to the storehouses when their shelves run low.
static func _restock_vendor(w: World, b: Building) -> void:
	if b.buyer_out > 0 or b.staff <= 0:
		return
	if b.shelf() > b.shelf_cap() * 0.5:
		return
	var st := WalkerSys.nearest_storage(w, b.access, b.def.sells, false)
	if st != null:
		WalkerSys.spawn_buyer(w, b, st)
