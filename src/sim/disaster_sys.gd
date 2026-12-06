class_name DisasterSys
extends RefCounted
## Calamities that announce themselves: first an omen and a question (what will the city
## do about it?), then, some days later, the blow, softened by whatever was prepared.
## Also keeps the weather, which is mostly for show.

## seasons the calamity comes in, days between omen and blow, and the preparations on
## offer: [coins, {good: units}, share of the damage that still gets through].
const KINDS := {
	"typhoon": {"seasons": [1, 2], "days": 12, "prep": [[160, {"wood": 10}, 0.3], [50, {}, 0.65]]},
	"flood": {"seasons": [1], "days": 10, "prep": [[200, {"stone": 10}, 0.3], [60, {}, 0.65]]},
	"drought": {"seasons": [0, 1], "days": 20, "prep": [[220, {}, 0.4], [80, {}, 1.0]]},
	"epidemic": {"seasons": [0, 1, 2, 3], "days": 15, "prep": [[300, {}, 0.3], [120, {}, 0.6]], "pop_min": 150},
	"quake": {"seasons": [0, 1, 2, 3], "days": 6, "prep": [[100, {}, 0.5]]},
	"fire": {"seasons": [3, 0], "days": 12, "prep": [[140, {}, 0.3], [40, {}, 0.65]]},
}
const ORDER: Array[String] = ["typhoon", "flood", "drought", "epidemic", "quake", "fire"]

const FIRST_MONTHS := 20
const GAP_MIN := 20
const GAP_MAX := 36
const MIN_POP := 60
const DROUGHT_GROWTH := 0.4        # share of normal growth on fields no canal reaches


static func first_delay(w: World) -> int:
	return FIRST_MONTHS + w.rng.randi_range(0, 10)


static func daily(w: World) -> void:
	_weather(w)
	if w.disaster.is_empty():
		return
	w.disaster["eta"] = int(w.disaster["eta"]) - 1
	if int(w.disaster["eta"]) <= 0:
		strike(w)


static func monthly(w: World) -> void:
	_lingering(w)
	if w.sandbox or not w.disaster.is_empty():
		return
	w.disaster_cd -= 1
	if w.disaster_cd > 0 or w.pop < MIN_POP or not w.decision.is_empty():
		return
	var kind := pick(w)
	if kind != "":
		start(w, kind)


static func pick(w: World) -> String:
	var pool: Array[String] = []
	for k in ORDER:
		var d: Dictionary = KINDS[k]
		if not (d["seasons"] as Array).has(w.season()):
			continue
		if w.pop < int(d.get("pop_min", 0)):
			continue
		if w.effects.has(k):
			continue
		pool.append(k)
	if pool.is_empty():
		return ""
	return pool[w.rng.randi() % pool.size()]


static func start(w: World, kind: String) -> void:
	if not KINDS.has(kind):
		return
	var gap := w.rng.randi_range(GAP_MIN, GAP_MAX)
	w.disaster_cd = int(roundf(gap * [1.3, 1.0, 0.8][clampi(w.difficulty, 0, 2)]))
	w.disaster = {"kind": kind, "eta": int(KINDS[kind]["days"]), "factor": 1.0}
	w.post("warn", "notice.omen", ["dis." + kind], Vector2i(-1, -1))
	EventSys.ask(w, {"kind": "disaster", "id": kind})


# =======================================================================================
# The question
# =======================================================================================

static func describe(w: World) -> Dictionary:
	var kind := str(w.decision["id"])
	var choices: Array = []
	var prep: Array = KINDS[kind]["prep"]
	for i in prep.size():
		var p: Array = prep[i]
		choices.append({"label": ["dis.%s.c%d" % [kind, i], []], "cost": int(p[0]), "need": p[1],
			"ok": EventSys.affordable(w, int(p[0]), p[1])})
	choices.append({"label": ["dis.wait", []], "cost": 0, "need": {}, "ok": true})
	return {"title": ["dis." + kind, []], "text": ["dis.%s.omen" % kind, []], "choices": choices}


static func choose(w: World, c: int) -> Dictionary:
	var kind := str(w.decision["id"])
	var prep: Array = KINDS[kind]["prep"]
	if c < 0 or c >= prep.size() or not EventSys.affordable(w, int(prep[c][0]), prep[c][1]):
		return {"text": ["dis.wait.o", []], "fx": {}}
	var p: Array = prep[c]
	w.spend(int(p[0]), "event")
	var need: Dictionary = p[1]
	for g in need:
		w.take_stock(g, int(need[g]))
	if not w.disaster.is_empty() and str(w.disaster["kind"]) == kind:
		w.disaster["factor"] = float(p[2])
	var fx := {}
	if kind == "drought" and c == 1:
		# A rite for rain does nothing for the fields, but people take heart.
		fx = {"mood": 3}
		EventSys.apply_fx(w, fx)
	return {"text": ["dis.%s.c%d.o" % [kind, c], []], "fx": fx}


# =======================================================================================
# The blow
# =======================================================================================

static func _near_water(w: World, b: Building, r: int) -> bool:
	var n := b.def.size
	for j in range(b.y - r, b.y + n + r):
		for i in range(b.x - r, b.x + n + r):
			if w.inb(i, j) and Terrain.is_water(w.terrain[j * w.w + i]):
				return true
	return false


static func _victims(w: World, test: Callable) -> Array[Building]:
	var out: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.def.unique or b.def.flat or b.def.place == "pier":
			continue
		if test.call(b):
			out.append(b)
	return out


static func _wreck(w: World, list: Array[Building], n: int, fx_kind: String) -> int:
	var done := 0
	while done < n and not list.is_empty():
		var k := w.rng.randi() % list.size()
		var b := list[k]
		list.remove_at(k)
		if not w.buildings.has(b.id):
			continue
		var c := b.centre() - Vector2(0.5, 0.5)
		w.fx.emit(fx_kind, c, c)
		w.destroy(b)
		done += 1
	return done


static func strike(w: World) -> void:
	var kind := str(w.disaster.get("kind", ""))
	# Take the footprint before removal. A destroyed home is no longer a
	# delivery address; aid goes to occupied homes beside the actual damage.
	var previous := w.buildings.duplicate()
	var residents := {}
	var damage: Array[Vector2] = []
	if kind == "epidemic":
		for b: Building in previous.values():
			if b.def.is_house():
				residents[b.id] = b.pop
	var sev: float = float(w.disaster.get("factor", 1.0)) * [0.7, 1.0, 1.3][clampi(w.difficulty, 0, 2)]
	w.disaster = {}
	if kind == "typhoon" or kind == "flood" or kind == "quake":
		sev *= 1.0 - w.bonus("works")
	var lost := 0
	match kind:
		"typhoon":
			set_weather(w, "storm", 4)
			var shore := _victims(w, func(b: Building) -> bool: return _near_water(w, b, 3))
			lost = _wreck(w, shore, int(roundf(3.0 * sev)), "raze")
			for b: Building in w.buildings.values():
				if b.def.farm != "":
					b.grow *= 1.0 - minf(0.9, 0.4 * sev)
			w.sentiment = maxf(0.0, w.sentiment - 3.0 * sev)
		"flood":
			set_weather(w, "rain", 6)
			for b: Building in w.buildings.values():
				if b.def.farm == "paddy" or b.def.farm == "field":
					b.grow *= 1.0 - minf(0.95, 0.6 * sev)
				elif b.def.is_depot() and b.def.store_food > 0 and not b.def.unique:
					var spoil := int(b.stored("rice") * minf(0.5, 0.15 * sev))
					if spoil > 0:
						damage.append(b.centre())
					lost += b.take("rice", spoil)
		"drought":
			var months := int(roundf(3.0 * sev))
			if months > 0:
				w.effects["drought"] = {"m": months, "s": sev}
			lost = months
		"epidemic":
			w.effects["epidemic"] = {"m": 3, "s": sev}
			lost = _plague_month(w, sev)
		"quake":
			var all := _victims(w, func(_b: Building) -> bool: return true)
			lost = _wreck(w, all, int(roundf(4.0 * sev)), "raze")
			for b: Building in w.buildings.values():
				if HazardSys.fire_rate(b) > 0.0 and w.rng.randf() < 0.15:
					b.fire_risk = minf(100.0, b.fire_risk + 25.0)
			w.sentiment = maxf(0.0, w.sentiment - 2.0 * sev)
		"fire":
			lost = _great_fire(w, int(roundf(5.0 * sev)))
	w.post("bad" if lost > 0 else "info", "notice.dis." + kind, [lost], Vector2i(-1, -1))
	w.log_chronicle("chron.dis", ["dis." + kind])
	if lost < int(preload("res://src/sim/relief_sys.gd").MINIMUM.get(kind, 1 << 30)):
		return
	for b: Building in previous.values():
		if not w.buildings.has(b.id):
			damage.append(b.centre())
	var affected := {}
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		if int(residents.get(b.id, b.pop)) > b.pop:
			affected[b.id] = true
		for site in damage:
			if b.centre().distance_squared_to(site) <= 64.0:
				affected[b.id] = true
				break
	preload("res://src/sim/relief_sys.gd").after_strike(w,kind,lost,affected)


## The blaze starts where the risk is highest and takes the neighbours with it.
static func _great_fire(w: World, n: int) -> int:
	var first: Building = null
	for b: Building in w.buildings.values():
		if b.def.unique or b.def.flat or HazardSys.fire_rate(b) <= 0.0:
			continue
		if first == null or b.fire_risk > first.fire_risk:
			first = b
	if first == null or n <= 0:
		return 0
	var origin := first.centre()
	var near: Array[Building] = []
	for b: Building in w.buildings.values():
		if b == first or b.def.unique or b.def.flat or HazardSys.fire_rate(b) <= 0.0:
			continue
		if (b.centre() - origin).length() <= 5.0 and not b.svc.has("fire"):
			near.append(b)
	near.sort_custom(func(a: Building, b: Building) -> bool:
		return (a.centre() - origin).length_squared() < (b.centre() - origin).length_squared())
	var burnt := 0
	var list: Array[Building] = [first]
	list.append_array(near)
	for b in list:
		if burnt >= n:
			break
		var c := b.centre() - Vector2(0.5, 0.5)
		w.fx.emit("fire", c, c)
		w.destroy(b)
		burnt += 1
	w.sentiment = maxf(0.0, w.sentiment - 1.0 * burnt)
	return burnt


static func _plague_month(w: World, sev: float) -> int:
	var dead := 0
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		var share := 0.02 if b.svc.has("health") else 0.08
		var n := int(floor(b.pop * share * sev + w.rng.randf()))
		n = mini(n, b.pop)
		b.pop -= n
		dead += n
	w.pop -= dead
	if dead > 0:
		w.labor_dirty = true
		w.sentiment = maxf(0.0, w.sentiment - 2.0)
	return dead


## Troubles that last: a drought dries the fields for months, a sickness keeps taking people.
static func _lingering(w: World) -> void:
	for k: String in w.effects.keys():
		var e: Dictionary = w.effects[k]
		if k == "epidemic" and int(e["m"]) < 3:
			var dead := _plague_month(w, float(e["s"]))
			if dead > 0:
				w.post("bad", "notice.dis.epidemic", [dead], Vector2i(-1, -1))
		e["m"] = int(e["m"]) - 1
		if int(e["m"]) <= 0:
			w.effects.erase(k)
			w.post("good", "notice.dis_over", ["dis." + k], Vector2i(-1, -1))


static func drought(w: World) -> bool:
	return w.effects.has("drought")


# =======================================================================================
# Weather
# =======================================================================================

static func set_weather(w: World, kind: String, days: int) -> void:
	w.weather_days = days
	if w.weather != kind:
		w.weather = kind
		w.weather_changed.emit()


static func _weather(w: World) -> void:
	if w.weather_days > 0:
		w.weather_days -= 1
		if w.weather_days == 0:
			set_weather(w, "clear", 0)
		return
	if drought(w):
		return
	var chance := 0.03
	var kind := "rain"
	match w.season():
		1:
			chance = 0.1 if w.month <= 7 else 0.05
		3:
			chance = 0.06
			kind = "snow"
	if w.rng.randf() < chance:
		set_weather(w, kind, w.rng.randi_range(2, 4))
