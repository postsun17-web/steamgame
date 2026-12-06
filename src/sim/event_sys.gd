class_name EventSys
extends RefCounted
## Questions put to the player: choice events (EventDB), omens of a calamity (DisasterSys)
## and matters of the officials (OfficerSys) all wait in `World.decision` until answered.
## This system picks the events, describes whatever is waiting, and applies the answer.

const FIRST_MONTHS := 8            # a new city is left alone this long
const GAP_MIN := 5                 # months between two events
const GAP_MAX := 9
const MIN_POP := 12
const PATIENCE_DAYS := 25         # an unanswered question settles itself (nobody is at the helm)


static func daily(w: World) -> void:
	if w.decision.is_empty():
		return
	w.decision["age"] = int(w.decision.get("age", 0)) + 1
	if int(w.decision["age"]) > PATIENCE_DAYS:
		choose(w, default_choice(w))


static func monthly(w: World) -> void:
	if not w.decision.is_empty():
		return
	w.event_cd -= 1
	if w.event_cd > 0:
		return
	# Nothing happens in a town with nobody in it.
	if w.pop < MIN_POP:
		w.event_cd = 1
		return
	var id := pick(w)
	if id == "":
		w.event_cd = 2
		return
	raise_event(w, id)


# =======================================================================================
# Picking an event
# =======================================================================================

static func _counts(w: World) -> Dictionary:
	var c := {}
	for b: Building in w.buildings.values():
		c[b.def_id] = int(c.get(b.def_id, 0)) + 1
	return c


static func eligible(w: World, ev: Dictionary, counts: Dictionary = {}) -> bool:
	var id: String = ev["id"]
	if w.event_seen.has(id):
		var cd := int(ev.get("cooldown", 0))
		if cd <= 0 or w.months - int(w.event_seen[id]) < cd:
			return false
	var c: Dictionary = ev.get("when", {})
	if c.is_empty():
		return true
	if counts.is_empty():
		counts = _counts(w)
	var st := SettingDB.get_setting(w.setting_id)
	var era := int(st["era"])
	if w.pop < int(c.get("pop_min", 0)) or w.pop > int(c.get("pop_max", 1 << 30)):
		return false
	if w.months < int(c.get("months_min", 0)):
		return false
	if c.has("season") and not (c["season"] as Array).has(w.season()):
		return false
	if c.has("nation") and not (c["nation"] as Array).has(st["nation"]):
		return false
	if c.has("setting") and not (c["setting"] as Array).has(w.setting_id):
		return false
	if era < int(c.get("era_min", 0)) or era > int(c.get("era_max", 9)):
		return false
	for b in c.get("has", []):
		if int(counts.get(b, 0)) <= 0:
			return false
	for b in c.get("lacks", []):
		if int(counts.get(b, 0)) > 0:
			return false
	if w.money < int(c.get("money_min", -(1 << 30))) or w.money > int(c.get("money_max", 1 << 30)):
		return false
	if w.sentiment < float(c.get("mood_min", 0)) or w.sentiment > float(c.get("mood_max", 100)):
		return false
	var need: Dictionary = c.get("stock", {})
	for g in need:
		if w.stock(g) < int(need[g]):
			return false
	if w.troops() < int(c.get("troops_min", 0)) or w.ship_count() < int(c.get("ships_min", 0)):
		return false
	if w.favor < float(c.get("favor_min", 0)) or w.favor > float(c.get("favor_max", 100)):
		return false
	if w.threat < int(c.get("threat_min", 0)):
		return false
	if c.has("flag") and not w.flags.has(c["flag"]):
		return false
	if c.has("no_flag") and w.flags.has(c["no_flag"]):
		return false
	return true


static func pick(w: World) -> String:
	var counts := _counts(w)
	var pool: Array[String] = []
	var weights: Array[int] = []
	var total := 0
	for ev in EventDB.DATA:
		if not eligible(w, ev, counts):
			continue
		var wt := int(ev.get("weight", 10))
		pool.append(ev["id"])
		weights.append(wt)
		total += wt
	if total <= 0:
		return ""
	var r := w.rng.randi() % total
	for i in pool.size():
		r -= weights[i]
		if r < 0:
			return pool[i]
	return pool[pool.size() - 1]


static func raise_event(w: World, id: String) -> void:
	if not EventDB.has(id):
		return
	w.event_seen[id] = w.months
	w.event_cd = w.rng.randi_range(GAP_MIN, GAP_MAX)
	ask(w, {"kind": "event", "id": id})


## Puts a question before the player.
static func ask(w: World, decision: Dictionary) -> void:
	# One question at a time: whatever was waiting is settled the quiet way first.
	if not w.decision.is_empty():
		choose(w, default_choice(w))
	decision["age"] = 0
	w.decision = decision
	w.decision_raised.emit()


# =======================================================================================
# Describing and answering
# =======================================================================================

## What is being asked: {"title": [key, args], "text": [key, args], "choices": [
## {"label": [key, args], "cost": coins, "need": {good: n}, "ok": can be chosen}]}.
static func describe(w: World) -> Dictionary:
	match str(w.decision.get("kind", "")):
		"relief":
			return preload("res://src/sim/relief_sys.gd").describe(w)
		"district":
			return World.District.describe(w)
		"legacy":
			return LegacySys.describe(w)
		"event":
			return _describe_event(w)
		"disaster":
			return DisasterSys.describe(w)
		"officer":
			return OfficerSys.describe(w)
		"court":
			return CourtSys.describe(w)
		"report":
			return {"title": [str(w.decision["title"]), []], "text": [str(w.decision["text"]), w.decision.get("args", [])],
				"lines": w.decision.get("lines", []),
				"choices": [{"label": ["decision.ok", []], "cost": 0, "need": {}, "ok": true}]}
	return {}


static func affordable(w: World, cost: int, need: Dictionary) -> bool:
	if cost > 0 and not w.sandbox and w.money < cost:
		return false
	for g in need:
		if w.stock(g) < int(need[g]):
			return false
	return true


static func _describe_event(w: World) -> Dictionary:
	var id := str(w.decision["id"])
	var ev := EventDB.get_event(id)
	var choices: Array = []
	var list: Array = ev.get("choices", [])
	for i in list.size():
		var c: Dictionary = list[i]
		var cost := int(c.get("cost", 0))
		var need: Dictionary = c.get("need", {})
		choices.append({"label": [EventDB.choice_key(id, i), []], "cost": cost, "need": need,
			"ok": affordable(w, cost, need), "outcomes": c.get("outcomes", [])})
	return {"title": [EventDB.title_key(id), []], "text": [EventDB.text_key(id), []], "choices": choices}


## The answer given when nobody answers: the last choice that asks for nothing.
static func default_choice(w: World) -> int:
	var d := describe(w)
	var list: Array = d.get("choices", [])
	for i in range(list.size() - 1, -1, -1):
		var c: Dictionary = list[i]
		if int(c["cost"]) == 0 and (c["need"] as Dictionary).is_empty():
			return i
	return maxi(0, list.size() - 1)


## Answers the waiting question. Returns {"text": [key, args], "fx": {...}} for the report.
static func choose(w: World, c: int) -> Dictionary:
	if w.decision.is_empty():
		return {}
	var kind := str(w.decision.get("kind", ""))
	var out := {}
	match kind:
		"relief":
			out = preload("res://src/sim/relief_sys.gd").choose(w,c)
		"district":
			out = World.District.answer(w,c)
		"legacy":
			out = LegacySys.choose(w, c)
		"event":
			out = _choose_event(w, c)
		"disaster":
			out = DisasterSys.choose(w, c)
		"officer":
			out = OfficerSys.choose(w, c)
		"court":
			out = CourtSys.choose(w, c)
	w.decision = {}
	return out


static func _choose_event(w: World, c: int) -> Dictionary:
	var id := str(w.decision["id"])
	var ev := EventDB.get_event(id)
	var list: Array = ev.get("choices", [])
	if list.is_empty():
		return {}
	c = clampi(c, 0, list.size() - 1)
	var ch: Dictionary = list[c]
	var cost := int(ch.get("cost", 0))
	var need: Dictionary = ch.get("need", {})
	if not affordable(w, cost, need):
		c = default_choice(w)
		ch = list[c]
		cost = int(ch.get("cost", 0))
		need = ch.get("need", {})
	if cost > 0:
		w.spend(cost, "event")
	for g in need:
		w.take_stock(g, int(need[g]))
	var outs: Array = ch.get("outcomes", [])
	var o := 0
	if outs.size() > 1:
		var total := 0
		for e: Dictionary in outs:
			total += int(e.get("p", 1))
		var r := w.rng.randi() % maxi(1, total)
		for i in outs.size():
			r -= int((outs[i] as Dictionary).get("p", 1))
			if r < 0:
				o = i
				break
	var fx: Dictionary = (outs[o] as Dictionary).get("fx", {}) if not outs.is_empty() else {}
	apply_fx(w, fx)
	w.log_chronicle("chron.event", [EventDB.title_key(id)])
	return {"text": [EventDB.outcome_key(id, c, o), []], "fx": fx}


# =======================================================================================
# Effects
# =======================================================================================

static func apply_fx(w: World, fx: Dictionary) -> void:
	for k: String in fx:
		var v: Variant = fx[k]
		match k:
			"money":
				if int(v) >= 0:
					w.earn(int(v), "event")
				else:
					w.spend(-int(v), "event")
			"mood":
				w.sentiment = clampf(w.sentiment + float(v), 0.0, 100.0)
			"favor":
				w.favor = clampf(w.favor + float(v), 0.0, 100.0)
			"pop":
				change_pop(w, int(v))
			"goods":
				for g: String in (v as Dictionary):
					var n := int((v as Dictionary)[g])
					if n >= 0:
						w.give_stock(g, n)
					else:
						w.take_stock(g, -n)
			"tools":
				w.tools = clampi(w.tools + int(v), 0, Balance.TOOLS_CAP)
			"weapons":
				w.weapons = clampi(w.weapons + int(v), 0, Balance.WEAPONS_CAP)
			"materials":
				w.materials = clampi(w.materials + int(v), 0, Balance.MATERIALS_CAP)
			"soldiers":
				MilitarySys.change_soldiers(w, int(v))
			"burn":
				burn(w, int(v))
			"raid":
				hasten_raid(w)
			"flag":
				w.flags[str(v)] = w.months
			"unflag":
				w.flags.erase(str(v))


## Adds residents to houses with room, or takes them away. Returns how many it moved.
static func change_pop(w: World, delta: int) -> int:
	var left := absi(delta)
	for b: Building in w.buildings.values():
		if left <= 0:
			break
		if not b.def.is_house() or b.tier <= 0:
			continue
		if delta > 0:
			var room := HousingDB.cap(b.tier) - b.pop
			var n := mini(left, maxi(0, room))
			b.pop += n
			w.pop += n
			left -= n
		elif b.pop > 0:
			var n := mini(left, maxi(1, b.pop / 3))
			n = mini(n, b.pop)
			b.pop -= n
			w.pop -= n
			left -= n
	w.labor_dirty = true
	return absi(delta) - left


## The buildings most at risk catch fire.
static func burn(w: World, n: int) -> int:
	var done := 0
	for k in n:
		var worst: Building = null
		for b: Building in w.buildings.values():
			if b.def.unique or b.def.flat or HazardSys.fire_rate(b) <= 0.0:
				continue
			if worst == null or b.fire_risk > worst.fire_risk:
				worst = b
		if worst == null:
			break
		w.post("bad", "notice.fire", [HazardSys._name_key(worst)], Vector2i(worst.x, worst.y))
		w.fx.emit("fire", worst.centre() - Vector2(0.5, 0.5), worst.centre() - Vector2(0.5, 0.5))
		w.destroy(worst)
		done += 1
	return done


static func hasten_raid(w: World) -> void:
	if w.threat <= 0 or MilitarySys.raid_active(w):
		return
	if w.raid.is_empty():
		MilitarySys.schedule_raid(w, "", 0, 2)
	else:
		w.raid["eta"] = mini(int(w.raid["eta"]), 2)


static func _signed(n: int) -> String:
	return ("+%d" % n) if n >= 0 else ("−%d" % -n)


## Lines for the report: [[key, args, good], ...].
static func fx_lines(fx: Dictionary, w: World = null) -> Array:
	var out: Array = []
	for k: String in fx:
		var v: Variant = fx[k]
		if w != null and k == "money" and w.sandbox and int(v) < 0:
			continue
		if w != null and k == "raid" and (w.threat <= 0 or MilitarySys.raid_active(w)):
			continue
		match k:
			"money", "mood", "favor", "pop", "tools", "weapons", "materials", "soldiers":
				if int(v) != 0:
					out.append(["fx." + k, [_signed(int(v))], int(v) > 0])
			"goods":
				for g: String in (v as Dictionary):
					var n := int((v as Dictionary)[g])
					if n != 0:
						out.append(["fx.good", [Goods.name_key(g), _signed(n)], n > 0])
			"burn":
				out.append(["fx.burn", [int(v)], false])
			"raid":
				out.append(["fx.raid", [], false])
	return out
