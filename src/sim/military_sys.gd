class_name MilitarySys
extends RefCounted
## Defence of the city: companies quartered in camps, raids that are announced and then
## land, the movement of both sides and the fighting between them.
##
## Raiders walk over open land and along roads. Whatever stands in their way (walls,
## gates, houses) they break down; walls simply take much longer than going around.

const ROUND_TICKS := 5                 # a fighting round every half game day
const DAMAGE_SCALE := 0.11             # share of (men x attack) dealt per round
const SIGHT := 7.0                     # tiles at which a company notices the enemy
const TOWER_RANGE := 5.5
const TOWER_DAMAGE := 1.6
const LOOT_ROUNDS := 12
const LOOT_PER_MAN := 3                # coins per raider per looting round
const FLEE_SHARE := 0.3                # raiders run when this few are left standing
const WARN_MONTHS := 1                 # without a beacon the city hears this late
const BEACON_WARN_MONTHS := 6
const RAID_ETA := 6
const FIRST_RAID: Array[int] = [0, 40, 30, 22]      # months, by threat level
const RAID_GAP: Array[int] = [0, 48, 32, 22]
const SIZE_SCALE: Array[float] = [0.0, 0.8, 1.0, 1.3]
const MIN_POP_FOR_RAID := 80
const WALL_WEIGHT := 14.0
const BUILDING_WEIGHT := 8.0


# =======================================================================================
# World hooks
# =======================================================================================

static func tick(w: World) -> void:
	if w.squads.is_empty():
		return
	for s in w.squads:
		if not s.dead:
			_move(w, s)
	if w.tick % ROUND_TICKS == 0:
		_round(w)


static func daily(w: World) -> void:
	_train(w)


static func monthly(w: World) -> void:
	# Pay of the men under arms.
	var men := w.troops() + int(w.fleet.get("men", 0))
	if men > 0 and not w.sandbox:
		w.spend(men * Balance.SOLDIER_UPKEEP, "army")
	if w.threat <= 0:
		return
	if raid_active(w):
		return
	if w.raid.is_empty():
		w.raid_cd -= 1
		if w.raid_cd <= 0 and w.pop >= MIN_POP_FOR_RAID:
			schedule_raid(w)
		return
	w.raid["eta"] = int(w.raid["eta"]) - 1
	var eta := int(w.raid["eta"])
	var warn_at := BEACON_WARN_MONTHS if has_beacon(w) else WARN_MONTHS
	if not bool(w.raid.get("warned", false)) and eta <= warn_at and eta > 0:
		w.raid["warned"] = true
		w.post("bad", "notice.raid_warning", ["raid." + str(w.raid["kind"]), eta], w.raid["from"])
		w.log_chronicle("chron.raid_warning", ["raid." + str(w.raid["kind"])])
	if eta <= 0:
		start_raid(w)


static func first_raid_delay(w: World) -> int:
	var t := clampi(w.threat, 0, 3)
	return FIRST_RAID[t] + w.rng.randi_range(0, 8)


# =======================================================================================
# Counting
# =======================================================================================

static func troops(w: World) -> int:
	var n := 0
	for s in w.squads:
		if s.side == 0 and not s.dead:
			n += s.n
	return n


static func wall_count(w: World) -> int:
	var n := 0
	for b: Building in w.buildings.values():
		if b.def.is_defence():
			n += 1
	return n


static func has_beacon(w: World) -> bool:
	for b: Building in w.buildings.values():
		if b.def.effect == "beacon" and b.staff > 0 and not b.paused:
			return true
	return false


static func barracks_ratio(w: World) -> float:
	var best := 0.0
	for b: Building in w.buildings.values():
		if b.def.effect == "barracks" and b.has_road and not b.paused:
			best = maxf(best, b.staff_ratio())
	return best


static func raid_active(w: World) -> bool:
	return bool(w.raid.get("active", false))


static func enemies(w: World) -> int:
	var n := 0
	for s in w.squads:
		if s.side == 1 and not s.dead:
			n += s.n
	return n


static func squad_by_id(w: World, id: int) -> Squad:
	if id == 0:
		return null
	for s in w.squads:
		if s.id == id and not s.dead:
			return s
	return null


static func squad_of(w: World, camp: Building) -> Squad:
	for s in w.squads:
		if s.side == 0 and s.home == camp.id and not s.dead:
			return s
	return null


static func building_hp(b: Building) -> float:
	if b.def.hp > 0:
		return float(b.def.hp)
	return 12.0 * b.def.size * b.def.size


# =======================================================================================
# Raising companies
# =======================================================================================

static func _add_squad(w: World, s: Squad) -> Squad:
	s.id = w.next_sid
	w.next_sid += 1
	if s.seed == 0:
		s.seed = w.rng.randi()
	w.squads.append(s)
	return s


## Where the company of a camp stands when it has no orders.
static func camp_post(w: World, camp: Building) -> Vector2i:
	if camp.access.x >= 0:
		return camp.access
	return Vector2i(camp.x + camp.def.size, camp.y)


static func _train(w: World) -> void:
	var drill := barracks_ratio(w)
	for b: Building in w.buildings.values():
		if b.def.effect != "camp":
			continue
		var s := squad_of(w, b)
		# A camp that was told to raise another kind of company sends the old one home.
		if s != null and s.kind != b.unit and UnitDB.has(b.unit):
			disband(w, s, true)
			s = null
		if s != null and s.state == Squad.State.IDLE:
			# Rested men recover.
			s.hp = minf(float(s.n) * float(s.unit()["hp"]), s.hp + 0.4 * s.n)
		if b.paused or not b.has_road or drill <= 0.0:
			continue
		var have := s.n if s != null else 0
		var away := int(w.fleet.get("camps", {}).get(b.id, 0))
		if have + away >= b.def.garrison or (s != null and s.state != Squad.State.IDLE):
			continue
		if w.weapons <= 0 or (not w.sandbox and w.money < Balance.SOLDIER_COST):
			continue
		b.prog += drill / float(Balance.RECRUIT_DAYS)
		if b.prog < 1.0:
			continue
		b.prog = 0.0
		w.weapons -= 1
		w.spend(Balance.SOLDIER_COST, "army")
		receive_company(w, b, 1)


## Both new recruits and returning travellers can refill an entirely empty camp.
static func receive_company(w: World, b: Building, count: int) -> int:
	var s := squad_of(w, b)
	var added := mini(count, b.def.garrison - (s.n if s != null else 0))
	if added <= 0:
		return 0
	if s == null:
		s = Squad.new()
		s.kind = b.unit if UnitDB.has(b.unit) else "spear"
		s.home = b.id
		s.post = camp_post(w, b)
		s.x = s.post.x
		s.y = s.post.y
		_add_squad(w, s)
	s.n += added
	s.n_max = maxi(s.n_max, s.n)
	s.hp += added * float(s.unit()["hp"])
	return added


static func disband(w: World, s: Squad, keep_weapons: bool = false) -> void:
	if keep_weapons:
		w.weapons = mini(Balance.WEAPONS_CAP, w.weapons + s.n / 2)
	s.dead = true
	s.n = 0
	w.squads.erase(s)
	w.squad_removed.emit(s)


## Adds or removes soldiers by decree (events): spread over the standing companies.
static func change_soldiers(w: World, delta: int) -> int:
	var done := 0
	for s in w.squads.duplicate():
		if s.side != 0 or delta == done:
			continue
		var camp := w.buildings.get(s.home) as Building
		var cap: int = camp.def.garrison if camp != null else s.n_max
		var per := float(s.unit()["hp"])
		if delta > 0:
			var add := mini(delta - done, cap - s.n)
			if add > 0:
				s.n += add
				s.n_max = maxi(s.n_max, s.n)
				s.hp += add * per
				done += add
		else:
			var cut := mini(done - delta, s.n)
			s.n -= cut
			s.hp = minf(s.hp, s.n * per)
			done -= cut
			if s.n <= 0:
				disband(w, s)
	return done


## The player's order: stand there.
static func order_move(w: World, s: Squad, to: Vector2i) -> bool:
	if s.side != 0 or s.dead:
		return false
	_grids(w)
	var dest := _nearest_open(w, to)
	if dest.x < 0:
		return false
	var p := w.land_astar.get_id_path(s.tile(), dest)
	if p.is_empty():
		return false
	s.post = dest
	s.path = p
	s.pi = 0
	s.state = Squad.State.MOVE
	s.foe = 0
	return true


static func _nearest_open(w: World, t: Vector2i) -> Vector2i:
	for r in range(0, 4):
		for j in range(t.y - r, t.y + r + 1):
			for i in range(t.x - r, t.x + r + 1):
				if maxi(absi(i - t.x), absi(j - t.y)) != r or not w.inb(i, j):
					continue
				if not w.land_astar.is_point_solid(Vector2i(i, j)):
					return Vector2i(i, j)
	return Vector2i(-1, -1)


# =======================================================================================
# Paths
# =======================================================================================

static func _open_ground(w: World, i: int) -> bool:
	var t := w.terrain[i]
	return w.road[i] != 0 or (Terrain.is_land(t) and t != Terrain.ROCK)


## Two grids: one for the city's men (buildings are solid, gates are open) and one for
## raiders (buildings can be broken through, at a price).
static func _grids(w: World) -> void:
	if not w.mil_dirty and w.land_astar.region.size.x == w.w:
		return
	w.mil_dirty = false
	for g: AStarGrid2D in [w.land_astar, w.raid_astar]:
		g.region = Rect2i(0, 0, w.w, w.h)
		g.cell_size = Vector2(1, 1)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
		g.update()
		g.fill_solid_region(Rect2i(0, 0, w.w, w.h), false)
		g.fill_weight_scale_region(Rect2i(0, 0, w.w, w.h), 1.0)
	for i in w.w * w.h:
		var c := Vector2i(i % w.w, i / w.w)
		if not _open_ground(w, i):
			w.land_astar.set_point_solid(c, true)
			w.raid_astar.set_point_solid(c, true)
			continue
		if w.terrain[i] == Terrain.FOREST:
			w.land_astar.set_point_weight_scale(c, 1.6)
			w.raid_astar.set_point_weight_scale(c, 1.6)
		var id := w.bmap[i]
		if id == 0:
			continue
		var b := w.buildings.get(id) as Building
		if b == null or b.def.flat:
			continue
		if b.def.effect != "gate":
			w.land_astar.set_point_solid(c, true)
		w.raid_astar.set_point_weight_scale(c, WALL_WEIGHT if b.def.is_defence() else BUILDING_WEIGHT)


static func _blocker(w: World, s: Squad, t: Vector2i) -> Building:
	var b := w.building_at(t.x, t.y)
	if b == null or b.def.flat:
		return null
	if s.side == 0 and b.def.effect == "gate":
		return null
	return b


static func _move(w: World, s: Squad) -> void:
	if not s.moving():
		return
	var nxt := s.path[s.pi]
	var ahead := _blocker(w, s, nxt) if nxt != s.tile() else null
	if ahead != null:
		if s.side == 0:
			s.path = []
			s.state = Squad.State.IDLE
		elif s.state == Squad.State.FLEE:
			# Cut off from the boats: the band lays down its arms.
			if raid_active(w):
				w.raid["killed"] = int(w.raid.get("killed", 0)) + s.n
			s.dead = true
		else:
			s.prey = ahead.id
			s.state = Squad.State.FIGHT
		return
	var dx := nxt.x - s.x
	var dy := nxt.y - s.y
	var dist := absf(dx) + absf(dy)
	var step := float(s.unit()["speed"])
	if s.state == Squad.State.FLEE:
		step *= 1.25
	if dist > 0.01:
		if absf(dx) >= absf(dy):
			s.face = 0 if dx > 0 else 2
		else:
			s.face = 1 if dy > 0 else 3
	if dist <= step:
		s.x = nxt.x
		s.y = nxt.y
		s.pi += 1
		if s.pi >= s.path.size() and s.state == Squad.State.MOVE:
			s.state = Squad.State.IDLE
		return
	s.x += signf(dx) * minf(absf(dx), step) if absf(dx) > 0.001 else 0.0
	s.y += signf(dy) * minf(absf(dy), step) if absf(dx) <= 0.001 else 0.0


static func _dist(a: Squad, b: Squad) -> float:
	return Vector2(a.x - b.x, a.y - b.y).length()


static func _path_to(w: World, s: Squad, to: Vector2i) -> bool:
	_grids(w)
	var grid := w.land_astar if s.side == 0 else w.raid_astar
	var from := s.tile()
	if not w.inb(to.x, to.y) or grid.is_point_solid(to) or grid.is_point_solid(from):
		return false
	var p := grid.get_id_path(from, to)
	if p.size() < 2:
		return false
	s.path = p
	s.pi = 1
	return true


# =======================================================================================
# Raids
# =======================================================================================

static func raid_kind(w: World) -> String:
	var kinds: Array = SettingDB.get_setting(w.setting_id).get("threats", ["pirate"])
	if kinds.is_empty():
		return "pirate"
	return str(kinds[w.rng.randi() % kinds.size()])


static func raid_size(w: World) -> int:
	var base := 6.0 + w.pop / 50.0 + w.raid_count * 3.0
	base *= SIZE_SCALE[clampi(w.threat, 0, 3)]
	base *= [0.8, 1.0, 1.2][clampi(w.difficulty, 0, 2)]
	return clampi(int(roundf(base)), 5, 72)


## The treasury is what raiders are after.
static func raid_goal(w: World) -> Vector2i:
	for b: Building in w.buildings.values():
		if b.def_id == "office":
			return b.access if b.access.x >= 0 else Vector2i(b.x - 1, b.y)
	return w.start


static func schedule_raid(w: World, kind: String = "", size: int = 0, eta: int = RAID_ETA) -> bool:
	_grids(w)
	var k := kind if kind != "" else raid_kind(w)
	# With every lair in the home waters put down, no sea raiders come for a while.
	if kind == "" and k == "pirate" and TradeSys.pirates_quiet(w):
		w.raid_cd = 10
		return false
	var from := _landing(w, k)
	if from.x < 0:
		w.raid_cd = 12
		return false
	w.raid = {"kind": k, "size": size if size > 0 else raid_size(w), "eta": eta, "warned": false, "from": from}
	return true


## Sea raiders land on a beach some way from the town; others come over the map's edge.
static func _landing(w: World, kind: String) -> Vector2i:
	var goal := raid_goal(w)
	if w.raid_astar.is_point_solid(goal):
		return Vector2i(-1, -1)
	var spots: Array[Vector2i] = []
	var from_sea := kind == "pirate"
	for attempt in 2:
		for y in w.h:
			for x in w.w:
				var i := y * w.w + x
				if w.bmap[i] != 0 or not Terrain.is_buildable(w.terrain[i]):
					continue
				var d := maxi(absi(x - goal.x), absi(y - goal.y))
				if d < 14 or d > 48:
					continue
				var ok := false
				if from_sea:
					for dd in AtlasLayout.DIRS:
						var t := w.terrain_at(x + dd.x, y + dd.y)
						if t == Terrain.SHALLOW or t == Terrain.DEEP:
							ok = true
				else:
					ok = x == 0 or y == 0 or x == w.w - 1 or y == w.h - 1
				if ok:
					spots.append(Vector2i(x, y))
		if not spots.is_empty():
			break
		from_sea = not from_sea
	# A handful of tries is enough: most beaches connect to the town.
	for attempt in 12:
		if spots.is_empty():
			break
		var k := w.rng.randi() % spots.size()
		var s := spots[k]
		if w.raid_astar.get_id_path(s, goal).size() >= 2:
			return s
		spots.remove_at(k)
	return Vector2i(-1, -1)


static func start_raid(w: World) -> void:
	_grids(w)
	var kind := str(w.raid.get("kind", "pirate"))
	var unit_id: String = UnitDB.THREAT_UNIT.get(kind, "pirate")
	var from: Vector2i = w.raid.get("from", Vector2i(-1, -1))
	var goal := raid_goal(w)
	if from.x < 0 or w.raid_astar.get_id_path(from, goal).size() < 2:
		from = _landing(w, kind)
	if from.x < 0:
		w.raid = {}
		w.raid_cd = 12
		return
	var left := int(w.raid.get("size", 8))
	var total := left
	var k := 0
	while left > 0:
		var s := Squad.new()
		s.side = 1
		s.kind = unit_id
		s.n = mini(left, Balance.SQUAD_SIZE)
		s.n_max = s.n
		s.hp = s.n * float(s.unit()["hp"])
		s.post = from
		s.goal = goal
		# Bands land a little apart so they do not stand on one tile.
		s.x = from.x
		s.y = from.y
		s.timer = -k * 4
		_add_squad(w, s)
		if _path_to(w, s, goal):
			s.state = Squad.State.MOVE
		left -= s.n
		k += 1
	w.raid["active"] = true
	w.raid["start_n"] = total
	w.raid["loot"] = 0
	w.raid["escaped"] = 0
	w.raid["razed"] = 0
	w.post("bad", "notice.raid_landed", ["raid." + kind, total], from)
	w.log_chronicle("chron.raid", ["raid." + kind, total])
	w.raid_started.emit()


static func _end_raid(w: World) -> void:
	var start_n := int(w.raid.get("start_n", 1))
	var escaped := int(w.raid.get("escaped", 0))
	var loot := int(w.raid.get("loot", 0))
	var kind := "raid." + str(w.raid.get("kind", "pirate"))
	var repelled := loot == 0 or escaped * 10 <= start_n * 4
	w.raid_count += 1
	if repelled:
		w.raids_repelled += 1
		w.sentiment = clampf(w.sentiment + 4.0, 0.0, 100.0)
		w.favor = clampf(w.favor + 4.0, 0.0, 100.0)
		w.post("good", "notice.raid_repelled", [kind], Vector2i(-1, -1))
		w.log_chronicle("chron.raid_repelled", [kind])
	else:
		w.sentiment = clampf(w.sentiment - 8.0, 0.0, 100.0)
		w.favor = clampf(w.favor - 3.0, 0.0, 100.0)
		w.post("bad", "notice.raid_looted", [kind, loot], Vector2i(-1, -1))
		w.log_chronicle("chron.raid_looted", [kind, loot])
	w.raid = {}
	var gap := RAID_GAP[clampi(w.threat, 0, 3)]
	w.raid_cd = maxi(6, gap - RAID_ETA + w.rng.randi_range(-gap / 4, gap / 4))
	w.raid_ended.emit(repelled)


# =======================================================================================
# Fighting
# =======================================================================================

static func _strike(w: World, s: Squad, target: Squad) -> void:
	var u := s.unit()
	var dmg := s.n * float(u["atk"]) * DAMAGE_SCALE * w.rng.randf_range(0.7, 1.3)
	if s.side == 0:
		dmg *= 1.0 + w.bonus("army")
	s.hit_tick = w.tick
	var dx := target.x - s.x
	var dy := target.y - s.y
	if absf(dx) >= absf(dy):
		s.face = 0 if dx > 0 else 2
	else:
		s.face = 1 if dy > 0 else 3
	var shot: String = u.get("shot", "")
	w.fx.emit(shot if shot != "" else "clash", Vector2(s.x, s.y), Vector2(target.x, target.y))
	_hurt(w, target, dmg)


static func _hurt(w: World, s: Squad, dmg: float) -> void:
	s.hp -= dmg
	var per := float(s.unit()["hp"])
	var left := maxi(0, int(ceilf(s.hp / per)))
	if left < s.n:
		w.fx.emit("fall", Vector2(s.x, s.y), Vector2(s.x, s.y))
		if s.side == 1 and raid_active(w):
			w.raid["killed"] = int(w.raid.get("killed", 0)) + (s.n - left)
	s.n = left
	if s.n <= 0:
		s.dead = true


static func _nearest_foe(w: World, s: Squad, reach: float) -> Squad:
	var best: Squad = null
	var best_d := reach
	for o in w.squads:
		if o.dead or o.side == s.side:
			continue
		var d := _dist(s, o)
		if d < best_d:
			best_d = d
			best = o
	return best


static func _round(w: World) -> void:
	var any_raider := false
	for s in w.squads.duplicate():
		if s.dead:
			continue
		if s.side == 1:
			any_raider = true
			_raider_round(w, s)
		else:
			_city_round(w, s)
	if any_raider:
		_towers(w)
	# Clear the fallen.
	for s in w.squads.duplicate():
		if s.dead:
			w.squads.erase(s)
			w.squad_removed.emit(s)
	if raid_active(w) and enemies(w) == 0:
		_end_raid(w)


static func _approach(w: World, s: Squad, foe: Squad) -> void:
	# Re-plan only when the enemy has moved away from where the path ends.
	var dest := foe.tile()
	if s.moving() and not s.path.is_empty() and (s.path[s.path.size() - 1] - dest).length() <= 1.5:
		return
	_grids(w)
	var grid := w.land_astar if s.side == 0 else w.raid_astar
	var target := dest
	if grid.is_point_solid(target):
		target = _nearest_open(w, dest) if s.side == 0 else Vector2i(-1, -1)
	if target.x >= 0 and _path_to(w, s, target):
		s.state = Squad.State.MOVE


static func _raider_round(w: World, s: Squad) -> void:
	var u := s.unit()
	if s.timer < 0:
		# Still wading ashore.
		s.timer += 1
		return
	if s.state == Squad.State.FLEE:
		if not s.moving():
			w.raid["escaped"] = int(w.raid.get("escaped", 0)) + s.n
			s.dead = true
		return
	if s.strength() <= FLEE_SHARE:
		_flee(w, s)
		return
	var foe := _nearest_foe(w, s, SIGHT)
	if foe != null:
		if _dist(s, foe) <= float(u["range"]):
			s.state = Squad.State.FIGHT
			s.path = []
			_strike(w, s, foe)
			return
		# Melee bands go for the defenders; archers keep to their errand unless pressed.
		if s.prey == 0 and (float(u["range"]) < 2.0 or _dist(s, foe) < 3.0):
			_approach(w, s, foe)
			return
	if s.prey != 0:
		var b := w.buildings.get(s.prey) as Building
		if b == null:
			s.prey = 0
		else:
			s.state = Squad.State.FIGHT
			s.hit_tick = w.tick
			b.dmg += s.n * float(u["atk"]) * DAMAGE_SCALE
			w.fx.emit("ram", Vector2(s.x, s.y), b.centre() - Vector2(0.5, 0.5))
			if b.dmg >= building_hp(b):
				_raze(w, b)
				s.prey = 0
			return
	if s.state == Squad.State.LOOT:
		s.timer += 1
		var take := mini(maxi(0, w.money), s.n * LOOT_PER_MAN)
		if take > 0:
			w.money -= take
			w.ledger["theft"] = int(w.ledger.get("theft", 0)) - take
			s.loot += take
			w.raid["loot"] = int(w.raid.get("loot", 0)) + take
		if s.timer == LOOT_ROUNDS / 2:
			_torch_near(w, s)
		if s.timer >= LOOT_ROUNDS:
			_flee(w, s)
		return
	if (Vector2(s.goal) - Vector2(s.x, s.y)).length() <= 1.6:
		s.state = Squad.State.LOOT
		s.path = []
		s.timer = 0
		return
	if not s.moving():
		if _path_to(w, s, s.goal):
			s.state = Squad.State.MOVE
		else:
			_flee(w, s)


static func _flee(w: World, s: Squad) -> void:
	s.prey = 0
	s.foe = 0
	s.state = Squad.State.FLEE
	if not _path_to(w, s, s.post):
		w.raid["escaped"] = int(w.raid.get("escaped", 0)) + s.n
		s.dead = true


static func _raze(w: World, b: Building) -> void:
	if not w.buildings.has(b.id) or b.def.unique:
		b.dmg = 0.0
		return
	w.raid["razed"] = int(w.raid.get("razed", 0)) + 1
	w.fx.emit("raze", b.centre() - Vector2(0.5, 0.5), b.centre() - Vector2(0.5, 0.5))
	w.post("bad", "notice.razed", [HazardSys._name_key(b)], Vector2i(b.x, b.y))
	w.destroy(b)


## Looters set fire to something close by before they leave.
static func _torch_near(w: World, s: Squad) -> void:
	var t := s.tile()
	for r in range(1, 7):
		for j in range(t.y - r, t.y + r + 1):
			for i in range(t.x - r, t.x + r + 1):
				var b := w.building_at(i, j)
				if b != null and not b.def.unique and not b.def.flat and (b.def.fire > 0 or b.def.is_house()):
					w.fx.emit("fire", b.centre() - Vector2(0.5, 0.5), b.centre() - Vector2(0.5, 0.5))
					w.post("bad", "notice.torched", [HazardSys._name_key(b)], Vector2i(b.x, b.y))
					w.destroy(b)
					return


static func _city_round(w: World, s: Squad) -> void:
	var u := s.unit()
	var rng := float(u["range"])
	var reach := SIGHT
	if s.stance == Squad.Stance.HOLD:
		reach = rng
	elif s.stance == Squad.Stance.ATTACK:
		reach = 400.0
	var foe := _nearest_foe(w, s, reach)
	if foe == null:
		s.foe = 0
		if s.state == Squad.State.FIGHT:
			s.state = Squad.State.IDLE
		# Back to the post once the field is clear.
		if not s.moving() and s.post.x >= 0 and (Vector2(s.post) - Vector2(s.x, s.y)).length() > 0.6:
			if _path_to(w, s, s.post):
				s.state = Squad.State.MOVE
		elif not s.moving():
			s.state = Squad.State.IDLE
		return
	s.foe = foe.id
	if _dist(s, foe) <= rng:
		s.state = Squad.State.FIGHT
		s.path = []
		_strike(w, s, foe)
		return
	if s.stance == Squad.Stance.HOLD:
		return
	# Defenders do not chase far from where they were posted.
	if s.stance == Squad.Stance.DEFEND and s.post.x >= 0 and (Vector2(foe.x, foe.y) - Vector2(s.post)).length() > SIGHT + 3.0:
		return
	_approach(w, s, foe)


static func _towers(w: World) -> void:
	for b: Building in w.buildings.values():
		if b.def.effect != "tower" or b.staff <= 0 or b.paused:
			continue
		var c := b.centre() - Vector2(0.5, 0.5)
		var best: Squad = null
		var best_d := TOWER_RANGE
		for s in w.squads:
			if s.dead or s.side != 1:
				continue
			var d := (Vector2(s.x, s.y) - c).length()
			if d < best_d:
				best_d = d
				best = s
		if best != null:
			w.fx.emit("arrow", c, Vector2(best.x, best.y))
			_hurt(w, best, TOWER_DAMAGE * b.staff_ratio() * (1.0 + w.bonus("army")))
