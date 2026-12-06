class_name CourtSys
extends RefCounted
## The court far away: now and then it asks something of the city (goods, coins, or a
## pirate lair cleared). Doing as asked wins favour; favour brings gifts, its lack levies.
##
## World.request: {} or {"kind": "goods" | "coins" | "den", "good", "n", "den", "left"
## (months), "favor" (gain), "reward" (coins)}.

const FIRST_MONTHS := 30
const GAP_MIN := 20
const GAP_MAX := 32
const MIN_POP := 150
const TERM := 12                   # months to deliver
const TERM_DEN := 24
const GOODS: Array[String] = ["rice", "pottery", "cloth", "paper", "wood", "iron"]


static func monthly(w: World) -> void:
	if w.sandbox:
		return
	if w.month == 1:
		_new_year(w)
	if not w.request.is_empty():
		var r := w.request
		if str(r["kind"]) == "den" and not TradeSys.den_active(w, str(r["den"])):
			_done(w)
			return
		r["left"] = int(r["left"]) - 1
		if int(r["left"]) <= 0:
			w.favor = maxf(0.0, w.favor - 10.0)
			w.post("bad", "notice.request_failed", [], Vector2i(-1, -1))
			w.log_chronicle("chron.request_failed")
			w.request = {}
		return
	w.request_cd -= 1
	if w.request_cd > 0 or w.pop < MIN_POP or not w.decision.is_empty():
		return
	propose(w)


## Each new year the court remembers its friends, and those who are not.
static func _new_year(w: World) -> void:
	var sum := 100 + w.pop / 3
	if w.favor >= 70.0:
		w.earn(sum, "event")
		w.post("good", "notice.court_gift", [sum], Vector2i(-1, -1))
	elif w.favor < 25.0 and w.pop >= MIN_POP:
		w.spend(sum, "event")
		w.post("bad", "notice.court_levy", [sum], Vector2i(-1, -1))


static func _offer(w: World, kind: String) -> Dictionary:
	match kind:
		"den":
			for id: String in w.dens:
				if TradeSys.den_active(w, id):
					return {"kind": "den", "den": id, "left": TERM_DEN, "favor": 14, "reward": 400}
			return {}
		"coins":
			var n := int(roundf((200.0 + w.pop * 0.8) / 50.0)) * 50
			return {"kind": "coins", "n": n, "left": TERM, "favor": 8, "reward": 0}
	# Goods: something the city makes, by preference something it has.
	var pool: Array[String] = []
	for g in GOODS:
		if w.stock(g) > 0:
			pool.append(g)
	if pool.is_empty():
		pool.append("rice")
	var good: String = pool[w.rng.randi() % pool.size()]
	var amount := 0
	match good:
		"rice":
			amount = clampi(int(w.pop * 0.5), 60, 600)
		"wood", "iron":
			amount = clampi(int(w.pop * 0.08) + 10, 15, 120)
		_:
			amount = clampi(int(w.pop * 0.06) + 8, 12, 90)
	amount = int(roundf(amount / 5.0)) * 5
	return {"kind": "goods", "good": good, "n": amount, "left": TERM, "favor": 10,
		"reward": int(amount * float(Goods.PRICE[good]) * 0.5)}


## Puts a request before the player (a decision: accept or decline).
static func propose(w: World, kind: String = "") -> bool:
	w.request_cd = w.rng.randi_range(GAP_MIN, GAP_MAX)
	var k := kind
	if k == "":
		var r := w.rng.randf()
		k = "goods"
		if r < 0.25:
			k = "coins"
		elif r < 0.45 and TradeSys.afloat(w, "war") > 0:
			k = "den"
	var offer := _offer(w, k)
	if offer.is_empty():
		offer = _offer(w, "goods")
	EventSys.ask(w, {"kind": "court", "offer": offer})
	return true


## What a request asks for, as translation arguments: [key, args].
static func text_of(r: Dictionary) -> Array:
	match str(r.get("kind", "")):
		"goods":
			return ["court.goods", [Goods.name_key(str(r["good"])), int(r["n"])]]
		"coins":
			return ["court.coins", [int(r["n"])]]
		"den":
			return ["court.den", [PortDB.den_key(str(r["den"]))]]
	return ["", []]


static func describe(w: World) -> Dictionary:
	var offer: Dictionary = w.decision.get("offer", {})
	var t := text_of(offer)
	return {"title": ["court.title", []], "text": [str(t[0]) + ".ask", (t[1] as Array) + [int(offer.get("left", TERM))]], "choices": [
		{"label": ["court.accept", []], "cost": 0, "need": {}, "ok": true},
		{"label": ["court.decline", []], "cost": 0, "need": {}, "ok": true},
	]}


static func choose(w: World, c: int) -> Dictionary:
	var offer: Dictionary = w.decision.get("offer", {})
	if c == 0 and not offer.is_empty():
		w.request = offer.duplicate()
		return {"text": ["court.accept.o", []], "fx": {}}
	w.favor = maxf(0.0, w.favor - 5.0)
	return {"text": ["court.decline.o", []], "fx": {"favor": -5}}


static func can_deliver(w: World) -> bool:
	var r := w.request
	match str(r.get("kind", "")):
		"goods":
			return w.stock(str(r["good"])) >= int(r["n"])
		"coins":
			return w.money >= int(r["n"])
	return false


## Hands over what was asked for.
static func deliver(w: World) -> bool:
	if not can_deliver(w):
		return false
	var r := w.request
	if str(r["kind"]) == "goods":
		w.take_stock(str(r["good"]), int(r["n"]))
	else:
		w.spend(int(r["n"]), "event")
	_done(w)
	return true


static func _done(w: World) -> void:
	var r := w.request
	w.favor = minf(100.0, w.favor + float(r.get("favor", 8)))
	if int(r.get("reward", 0)) > 0:
		w.earn(int(r["reward"]), "event")
	w.requests_met += 1
	w.post("good", "notice.request_done", [int(r.get("reward", 0))], Vector2i(-1, -1))
	w.log_chronicle("chron.request_done")
	w.request = {}
