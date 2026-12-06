class_name WalkerSys
extends RefCounted
const Home = preload("res://src/sim/household.gd")
## Moves walkers along the road grid and applies what they do when they arrive:
## service walkers roam and serve the houses they pass, porters and buyers haul goods,
## migrants move in and out.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]


static func tick(w: World) -> void:
	var any_dead := false
	for wk in w.walkers:
		if wk.dead:
			any_dead = true
			continue
		var k := wk.y * w.w + wk.x
		var sp := wk.speed
		if w.fast[k] != 0:
			sp *= Balance.ROAD_OFFICE_SPEED
		if w.road[k] == Terrain.ROAD_PAVED:
			sp *= Balance.PAVED_SPEED
		wk.prog += sp
		if wk.prog >= 1.0:
			wk.prog -= 1.0
			wk.px = wk.x
			wk.py = wk.y
			wk.x = wk.nx
			wk.y = wk.ny
			_arrive(w, wk)
			if wk.dead:
				any_dead = true
	if any_dead:
		var keep: Array[Walker] = []
		for wk in w.walkers:
			if not wk.dead:
				keep.append(wk)
		w.walkers = keep


static func kill(w: World, wk: Walker) -> void:
	if wk.dead:
		return
	wk.dead = true
	var home := w.buildings.get(wk.home) as Building
	if home != null:
		if wk.kind == Walker.Kind.BUYER:
			home.buyer_out = maxi(0, home.buyer_out - 1)
		elif wk.kind == Walker.Kind.ROAMER or wk.kind == Walker.Kind.PORTER:
			home.walkers_out = maxi(0, home.walkers_out - 1)
	if wk.kind == Walker.Kind.IMMIGRANT:
		var house := w.buildings.get(wk.dest) as Building
		if house != null:
			house.incoming = maxi(0, house.incoming - wk.count)
	w.walker_removed.emit(wk)


# =======================================================================================
# Arrival logic
# =======================================================================================

static func _arrive(w: World, wk: Walker) -> void:
	if w.road_at(wk.x, wk.y) == 0:
		# The road was removed under their feet.
		_stranded(w, wk)
		return
	match wk.kind:
		Walker.Kind.ROAMER:
			_serve(w, wk)
			if wk.state == Walker.State.OUT:
				wk.steps -= 1
				if wk.steps <= 0:
					_head_home(w, wk)
				else:
					_roam_next(w, wk)
			else:
				_follow(w, wk)
		Walker.Kind.STROLLER:
			if wk.state == Walker.State.OUT:
				wk.steps -= 1
				if wk.steps <= 0:
					_head_home(w, wk)
				else:
					_roam_next(w, wk)
			else:
				_follow(w, wk)
		_:
			_follow(w, wk)


static func _stranded(w: World, wk: Walker) -> void:
	if wk.dead: return
	if wk.kind == Walker.Kind.SHOPPER:
		Home.cancel(w, wk)
		return
	if wk.kind == Walker.Kind.BUYER and wk.state == Walker.State.BACK:
		# A paid shipment that cannot reach its shop stays on consignment.
		var depot := w.buildings.get(wk.dest) as Building
		var buyer := w.buildings.get(wk.home) as Building
		var goods := wk.cargo.duplicate()
		if wk.amount > 0: goods[wk.good] = wk.amount
		for g: String in goods:
			var remaining := int(goods[g])
			if buyer == null:
				Home.unclaimed(w,wk.home,g,remaining)
				continue
			if depot != null: remaining -= Home.deposit(depot,buyer,g,remaining)
			for other: Building in w.depots:
				if remaining <= 0: break
				remaining -= Home.deposit(other,buyer,g,remaining)
			if remaining > 0 and buyer != null:
				if buyer.def.consume == g: buyer.in_stock += remaining
				else: buyer.store[g] = buyer.stored(g)+remaining
	if wk.kind == Walker.Kind.PORTER and wk.amount > 0:
		var home := w.buildings.get(wk.home) as Building
		if home != null:
			home.out_stock += wk.amount
		else:
			Home.unclaimed(w,wk.home,wk.good,wk.amount)
	kill(w, wk)


static func _roam_next(w: World, wk: Walker) -> void:
	var options: Array[Vector2i] = []
	for d in DIRS:
		var tx := wk.x + d.x
		var ty := wk.y + d.y
		if tx == wk.px and ty == wk.py:
			continue
		if w.road_at(tx, ty) != 0:
			options.append(Vector2i(tx, ty))
	if options.is_empty():
		if w.road_at(wk.px, wk.py) != 0:
			wk.nx = wk.px
			wk.ny = wk.py
		else:
			wk.nx = wk.x
			wk.ny = wk.y
		return
	var pick := options[w.rng.randi() % options.size()]
	if wk.kind == Walker.Kind.ROAMER:
		pick = _roamer_choice(w, wk, options, pick)
	wk.nx = pick.x
	wk.ny = pick.y


## Service walkers favour streets that lead to the buildings they serve, so they do not
## wander out along an empty country road while the neighbourhood waits. The choice stays
## random among the streets that do lead somewhere.
static func _roamer_choice(w: World, wk: Walker, options: Array[Vector2i], fallback: Vector2i) -> Vector2i:
	var near := w.near_any if wk.svc == "fire" else w.near_house
	if near.size() != w.w * w.h:
		return fallback
	if options.size() == 1 and near[options[0].y * w.w + options[0].x] != 0:
		return fallback
	var here := Vector2i(wk.x, wk.y)
	var scores: Array[int] = []
	var total := 0
	for o in options:
		var s := _street_score(w, near, o, here)
		scores.append(s)
		total += s
	if total <= 0:
		# Nothing ahead: turn round if the way back still leads to someone.
		var back := Vector2i(wk.px, wk.py)
		if back != here and w.road_at(back.x, back.y) != 0 and _street_score(w, near, back, here) > 0:
			return back
		return fallback
	var roll := w.rng.randi() % total
	for i in options.size():
		roll -= scores[i]
		if roll < 0:
			return options[i]
	return fallback


## How many served buildings lie along the roads within a short walk of `from`,
## without passing through `blocked`.
static func _street_score(w: World, near: PackedByteArray, from: Vector2i, blocked: Vector2i) -> int:
	w.scan_stamp += 1
	var stamp := w.scan_stamp
	var mark := w.scan_mark
	var width := w.w
	mark[blocked.y * width + blocked.x] = stamp
	mark[from.y * width + from.x] = stamp
	var frontier := PackedInt32Array([from.y * width + from.x])
	var score := 0
	for depth in Balance.ROAM_LOOKAHEAD:
		var next := PackedInt32Array()
		for k in frontier:
			score += near[k]
			var x := k % width
			var y := k / width
			for d in DIRS:
				var tx := x + d.x
				var ty := y + d.y
				if w.road_at(tx, ty) == 0:
					continue
				var nk := ty * width + tx
				if mark[nk] == stamp:
					continue
				mark[nk] = stamp
				next.append(nk)
		if next.is_empty():
			break
		frontier = next
	w.scan_mark = mark
	return score


static func _head_home(w: World, wk: Walker) -> void:
	var home := w.buildings.get(wk.home) as Building
	if home == null or home.access.x < 0:
		kill(w, wk)
		return
	wk.state = Walker.State.BACK
	if not _set_path(w, wk, home.access):
		kill(w, wk)


## Starts walking the road path from the current tile to `to`. False when unreachable.
static func _set_path(w: World, wk: Walker, to: Vector2i) -> bool:
	var path := w.road_path(Vector2i(wk.x, wk.y), to)
	if path.is_empty():
		return false
	wk.path = path
	wk.pi = 1
	if path.size() > 1:
		wk.nx = path[1].x
		wk.ny = path[1].y
		wk.pi = 2
	else:
		wk.nx = wk.x
		wk.ny = wk.y
	return true


static func _follow(w: World, wk: Walker) -> void:
	if wk.pi >= wk.path.size():
		_on_destination(w, wk)
		return
	var nxt := wk.path[wk.pi]
	if w.road_at(nxt.x, nxt.y) == 0:
		# Path was cut: try again toward the same goal.
		var goal := wk.path[wk.path.size() - 1]
		if not _set_path(w, wk, goal):
			_stranded(w, wk)
		return
	wk.nx = nxt.x
	wk.ny = nxt.y
	wk.pi += 1


static func _on_destination(w: World, wk: Walker) -> void:
	match wk.kind:
		Walker.Kind.SHOPPER:
			Home.arrived(w, wk)
		Walker.Kind.ROAMER, Walker.Kind.STROLLER, Walker.Kind.EMIGRANT:
			kill(w, wk)
		Walker.Kind.IMMIGRANT:
			var house := w.buildings.get(wk.dest) as Building
			if house != null and house.def.is_house():
				var space := HousingDB.cap(maxi(1, house.tier)) - house.pop
				var n := mini(wk.count, maxi(0, space))
				if n > 0:
					Home.open(house)
					Home.add(house.ledger, "cash", n * Home.SAVINGS)
					house.pop += n
					w.pop += n
					if house.tier == 0:
						house.tier = 1
						house.variant = w.rng.randi() % int(HousingDB.tier(1)["variants"])
					w.labor_dirty = true
					w.building_changed.emit(house)
			kill(w, wk)
		Walker.Kind.PORTER:
			_porter_arrived(w, wk)
		Walker.Kind.BUYER:
			_buyer_arrived(w, wk)


static func _porter_arrived(w: World, wk: Walker) -> void:
	var home := w.buildings.get(wk.home) as Building
	if home == null:
		_stranded(w,wk)
		return
	if wk.state == Walker.State.OUT:
		var st := w.buildings.get(wk.dest) as Building
		if st != null:
			wk.amount -= Home.deposit(st, home, wk.good, wk.amount)
		if wk.amount > 0:
			# Storage filled up meanwhile: look for another one from here.
			var other := nearest_storage(w, Vector2i(wk.x, wk.y), [wk.good], true, wk.dest)
			if other != null and _set_path(w, wk, other.access):
				wk.dest = other.id
				return
		wk.state = Walker.State.BACK
		if home == null or not _set_path(w, wk, home.access):
			_stranded(w, wk)
	else:
		if home != null and wk.amount > 0:
			home.out_stock += wk.amount
		kill(w, wk)


static func _buyer_arrived(w: World, wk: Walker) -> void:
	var shop := w.buildings.get(wk.home) as Building
	if wk.state == Walker.State.OUT:
		var st := w.buildings.get(wk.dest) as Building
		if st != null and shop != null:
			if shop.def.consume != "":
				# Workshop hand fetching raw material.
				var need := shop.def.consume_n * Balance.INPUT_BATCHES - shop.in_stock
				wk.amount = Home.withdraw(w, st, shop.def.consume, maxi(0, need), shop if Home.private_firm(shop) else null)
			else:
				var want := mini(Balance.VENDOR_BUY, shop.shelf_cap() - shop.shelf())
				var total := 0
				for g: String in shop.def.sells:
					total += st.stored(g)
				if total > 0 and want > 0:
					for g: String in shop.def.sells:
						var share := int(ceil(float(want) * st.stored(g) / float(total)))
						var got := Home.withdraw(w, st, g, share, shop)
						if got > 0:
							wk.cargo[g] = int(wk.cargo.get(g, 0)) + got
		wk.state = Walker.State.BACK
		if shop == null or not _set_path(w, wk, shop.access):
			_stranded(w, wk)
	else:
		if shop == null:
			_stranded(w, wk)
			return
		if shop != null:
			shop.in_stock += wk.amount
			for g in wk.cargo:
				shop.store[g] = shop.stored(g) + int(wk.cargo[g])
			preload("res://src/sim/relief_sys.gd").delivered(w, wk, shop)
		kill(w, wk)


static func _serve(w: World, wk: Walker) -> void:
	var r := Balance.SERVICE_REACH
	var home := w.buildings.get(wk.home) as Building
	var last := 0
	for j in range(wk.y - r, wk.y + r + 1):
		for i in range(wk.x - r, wk.x + r + 1):
			if not w.inb(i, j):
				continue
			var id := w.bmap[j * w.w + i]
			if id == 0 or id == last:
				continue
			last = id
			var b := w.buildings.get(id) as Building
			if b == null:
				continue
			if wk.svc == "fire":
				# Firemen look after every building they pass.
				b.fire_risk = 0.0
				continue
			if not b.def.is_house() or b.pop <= 0:
				continue
			var service := "market" if wk.svc == "food" else wk.svc
			if service in ["market", "goods"]:
				if home == null or home.access.distance_squared_to(b.access) > Home.SHOP_LIMIT * Home.SHOP_LIMIT:
					continue
				var distance := Home.walk_distance(w,b,home)
				if distance < 0 or distance > Home.SHOP_LIMIT: continue
			b.svc[service] = World.District.service_days(w,wk.home,b.id,service)


# =======================================================================================
# Spawning
# =======================================================================================

static func _new_at(w: World, kind: int, role: int, at: Vector2i, home: int) -> Walker:
	var wk := Walker.new()
	wk.kind = kind
	wk.role = role
	wk.x = at.x
	wk.y = at.y
	wk.nx = at.x
	wk.ny = at.y
	wk.px = at.x
	wk.py = at.y
	wk.home = home
	wk.speed = Balance.WALK_SPEED
	return wk


static func spawn_roamer(w: World, b: Building) -> Walker:
	if b.access.x < 0:
		return null
	var wk := _new_at(w, Walker.Kind.ROAMER, b.def.roamer_role, b.access, b.id)
	wk.svc = b.def.service
	wk.steps = Balance.ROAM_STEPS
	_roam_next(w, wk)
	b.walkers_out += 1
	return w.add_walker(wk)


static func spawn_stroller(w: World, house: Building, role: int) -> Walker:
	if house.access.x < 0:
		return null
	var wk := _new_at(w, Walker.Kind.STROLLER, role, house.access, house.id)
	wk.steps = 10 + w.rng.randi() % 18
	wk.speed = Balance.WALK_SPEED * w.rng.randf_range(0.75, 1.0)
	_roam_next(w, wk)
	return w.add_walker(wk)


static func spawn_immigrants(w: World, house: Building, n: int) -> Walker:
	if house.access.x < 0 or w.entry.x < 0:
		return null
	var wk := _new_at(w, Walker.Kind.IMMIGRANT, Roles.MIGRANT, w.entry, 0)
	wk.dest = house.id
	wk.count = n
	if not _set_path(w, wk, house.access):
		return null
	house.incoming += n
	return w.add_walker(wk)


static func spawn_emigrants(w: World, house: Building, n: int) -> Walker:
	if house.access.x < 0 or w.entry.x < 0:
		return null
	var wk := _new_at(w, Walker.Kind.EMIGRANT, Roles.MIGRANT, house.access, 0)
	wk.count = n
	if not _set_path(w, wk, w.entry):
		return null
	return w.add_walker(wk)


static func spawn_porter(w: World, b: Building, storage: Building, amount: int) -> Walker:
	var wk := _new_at(w, Walker.Kind.PORTER, Roles.PORTER, b.access, b.id)
	wk.dest = storage.id
	wk.good = b.def.produce
	wk.amount = amount
	wk.speed = Balance.PORTER_SPEED
	if not _set_path(w, wk, storage.access):
		return null
	b.out_stock -= amount
	b.walkers_out += 1
	return w.add_walker(wk)


static func spawn_buyer(w: World, market: Building, storage: Building) -> Walker:
	var wk := _new_at(w, Walker.Kind.BUYER, Roles.PORTER, market.access, market.id)
	wk.dest = storage.id
	wk.good = market.def.consume
	wk.speed = Balance.PORTER_SPEED
	if not _set_path(w, wk, storage.access):
		return null
	market.buyer_out += 1
	return w.add_walker(wk)


static func nearest_storage(w: World, from: Vector2i, goods: Array, want_space: bool, skip_id: int = 0) -> Building:
	var best: Building = null
	var best_d := 1 << 30
	for b in w.depots:
		if b.id == skip_id:
			continue
		if b.access.x < 0 or b.paused:
			continue
		var ok := false
		for g: String in goods:
			if want_space:
				ok = b.free_space(g) > 0
			else:
				ok = b.stored(g) > 0
			if ok:
				break
		if not ok:
			continue
		if not w.connected(from, b.access):
			continue
		var d := absi(b.access.x - from.x) + absi(b.access.y - from.y)
		# Prefer purpose-built stores over the government office stockpile.
		if b.def.unique:
			d += 6
		if d < best_d:
			best_d = d
			best = b
	return best

