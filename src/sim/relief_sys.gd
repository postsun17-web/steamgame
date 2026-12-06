extends RefCounted

## Losses are actual destroyed buildings, spoiled sacks or deaths, never
## the forecast severity or the duration of a dry spell.
const MINIMUM := {"typhoon":3, "quake":3, "fire":3, "flood":80, "epidemic":10}
## Maximum households, rice per household and fixed dispatch cost.
const PLANS := {"korea":[8,6,24], "china":[12,5,30], "japan":[6,8,20]}
const WINDOW := 12


static func after_strike(w: World, kind: String, lost: int, homes: Dictionary) -> void:
	if w.sandbox or not w.relief.is_empty() or not MINIMUM.has(kind) or lost < int(MINIMUM[kind]):
		return
	var targets: Array[int] = []
	for id in homes:
		var b: Building = w.buildings.get(id)
		if b != null and b.def.is_house() and b.pop > 0:
			targets.append(b.id)
	if targets.is_empty():
		return
	targets.sort_custom(func(i: int, j: int) -> bool:
		var a: Building = w.buildings[i]
		var b: Building = w.buildings[j]
		if a.hungry_days != b.hungry_days:
			return a.hungry_days > b.hungry_days
		var diff := a.stored_food()*b.pop - b.stored_food()*a.pop
		return diff < 0 if diff != 0 else i < j)
	var nation := SettingDB.nation_of(w.setting_id)
	var plan: Array = PLANS[nation]
	if targets.size() > int(plan[0]):
		targets.resize(int(plan[0]))
	w.relief = {"status":"pending", "kind":kind, "nation":nation, "homes":targets,
		"cost":plan[2], "portion":plan[1], "rice":targets.size()*int(plan[1]), "sent":0, "left":WINDOW}


static func _public(b: Building) -> int:
	return preload("res://src/sim/household.gd").public_units(b,"rice")


static func _available(w: World) -> int:
	var total := 0
	for b: Building in w.depots:
		total += _public(b)
	return total


static func _can_start(w: World) -> bool:
	return w.relief.get("status","") == "offered" and w.money >= int(w.relief.cost) and _available(w) >= int(w.relief.rice)


## Reserve the quickest available civic route with a delivery inside the window.
static func _route(w: World) -> Dictionary:
	var r := w.relief
	var best := {}
	var action := 1 if r.nation=="china" else 0
	for entry in CivicSys.options(w):
		var q := CivicSys._quote(w,action,entry.id)
		if q.reason!="" or q.days>WINDOW:
			continue
		if r.nation=="china" and _public(w.buildings[entry.id])<int(q.qty):
			continue
		if best.is_empty() or q.days<best.days:
			best = q
	if not best.is_empty():
		best.portion = mini(r.portion,int(best.rice)/r.homes.size())
	return best


static func describe(w: World) -> Dictionary:
	var r := w.relief
	if r.get("status","") != "offered":
		return {}
	var q := _route(w)
	var extra := {"label":["relief.route."+r.nation,[q.get("days",0),q.get("portion",0)]],
		"ok":not q.is_empty(),"cost":q.get("cost",0),"need":{"rice":q.qty} if q.get("qty",0)>0 else {}}
	if q.is_empty():
		extra.label = ["relief.closed."+r.nation,[]]
		# Keep the refusal as the sole free default in unattended play.
		if r.nation=="china":
			extra.need = {"rice":20}
		else:
			extra.cost = 60
	return {"title":["rescue."+str(r.nation),[]],
		"text":["rescue.offer",["dis."+str(r.kind), r.homes.size(), r.portion, WINDOW, _available(w), w.money]],
		"choices":[{"label":["rescue.yes",[]],"cost":r.cost,"need":{"rice":r.rice},"ok":_can_start(w)},
			{"label":["rescue.no",[]],"cost":0,"need":{},"ok":true},extra]}


static func choose(w: World, choice: int) -> Dictionary:
	var r := w.relief
	if r.get("status","") != "offered":
		return {}
	if choice==2:
		var q := _route(w)
		if not q.is_empty() and CivicSys.order(w,q.a,q.target):
			var job := CivicSys._find(w,q.target)
			job.relief = true
			job.key = "relief.order."+r.nation
			r.status = "active"
			r.transit = true
			r.cargo = q.rice
			r.order_key = job.key
			r.rice = 0
			r.cost = q.cost
			r.portion = q.portion
			r.left = WINDOW
			var args := [job.key,q.rice,q.days,r.homes.size(),q.portion]
			w.log_chronicle("relief.booked",args)
			return {"text":["relief.booked",args],"fx":{"money":-int(q.cost),"goods":{"rice":-int(q.qty)} if q.qty>0 else {}}}
	if choice != 0 or not _can_start(w):
		w.log_chronicle("rescue.declined", ["dis."+str(r.kind)])
		w.relief = {}
		return {"text":["rescue.declined",["dis."+str(r.kind)]],"fx":{}}
	# Reserve the exact quantity before any household is served. No later
	# purchase or automatic refill can extend this one-off mandate.
	var left := int(r.rice)
	for b: Building in w.depots:
		left -= b.take("rice", mini(left,_public(b)))
		if left <= 0:
			break
	w.spend(r.cost,"event")
	r.status = "active"
	r.left = WINDOW
	w.log_chronicle("rescue.started",[r.homes.size(), r.rice, r.cost])
	return {"text":["rescue.started",[r.homes.size(), r.rice, r.cost]],"fx":{"money":-int(r.cost),"goods":{"rice":-int(r.rice)}}}


## Deliver the reserved consignment to the original list before it can mix
## with market stock. Return surplus and unclaimed portions to the depots.
static func arrive(w: World, job: Dictionary) -> void:
	var r := w.relief
	if not r.get("transit",false):
		return
	r.rice = job.rice
	job.rice = 0
	while not r.homes.is_empty():
		_deliver(w)
	_finish(w)


static func daily(w: World) -> void:
	if w.relief.is_empty():
		return
	var r := w.relief
	if r.status == "pending":
		if w.decision.is_empty():
			r.status = "offered"
			EventSys.ask(w,{"kind":"relief"})
		else:
			r.left -= 1
			if r.left <= 0:
				w.log_chronicle("rescue.expired")
				w.relief = {}
		return
	if r.status == "offered":
		# A normal player decision pauses the game. Unattended simulations
		# must not be able to hold the offer open beyond the relief window.
		r.left -= 1
		if r.left <= 0:
			if w.decision.get("kind","") == "relief":
				w.decision = {}
			w.log_chronicle("rescue.expired")
			w.relief = {}
		return
	r.left -= 1
	if r.get("transit",false):
		# Civic deliveries run later in this same turn, including day 12.
		if r.left<0:
			for job: Dictionary in CivicSys._jobs(w):
				if job.erase("relief"):
					job.key = "civic."+r.nation+str(job.a)
			w.log_chronicle("relief.late")
			w.post("warn","relief.late")
			w.relief = {}
		return
	if not r.homes.is_empty():
		_deliver(w)
	if r.left <= 0 or r.homes.is_empty():
		_finish(w)


static func _deliver(w: World) -> void:
	var r := w.relief
	var b: Building = w.buildings.get(r.homes.pop_front())
	if b != null and b.pop > 0 and b.def.is_house() and r.rice>=r.portion:
		b.store["rice"] = b.stored("rice") + int(r.portion)
		r.rice -= r.portion
		r.sent += 1


static func _finish(w: World) -> void:
	var r := w.relief
	var returned := w.give_stock("rice", r.rice) if r.rice > 0 else 0
	var args := [r.sent, int(r.sent)*int(r.portion), returned]
	w.log_chronicle("rescue.done", args)
	w.post("info", "rescue.done", args, Vector2i(-1,-1))
	if returned < int(r.rice):
		w.log_chronicle("rescue.spoiled", [int(r.rice)-returned])
	w.relief = {}

## Record a public landing only after the store accepted cargo. Item identity
## is lost when stocks mix, so later records describe matching goods, not lots.
static func unload(w: World, s: Dictionary, good: String, qty: int) -> int:
	if qty <= 0 or w.flags.has("first_landing"):
		return w.give_stock(good,qty)
	var before := []
	for b: Building in w.depots:
		before.append(b.stored(good))
	var put := w.give_stock(good,qty)
	for i in mini(w.depots.size(), before.size()):
		var b: Building = w.depots[i]
		var n := b.stored(good) - int(before[i])
		if n <= 0:
			continue
		var args := [PortDB.name_key(s.dest), Goods.name_key(good), n, "b."+b.def_id, b.id]
		w.flags.first_landing = {"store":b.id, "good":good, "next":w.next_wid, "dest":s.dest, "qty":n, "args":args}
		w.log_chronicle("landing.first", args)
		TradeSys.note(w,"landing.first",args)
		break
	return put


static func delivered(w: World, wk: Walker, shop: Building) -> void:
	var trace: Dictionary = w.flags.get("first_landing", {})
	if trace.is_empty() or trace.has("shop") or wk.dest != int(trace.store) or wk.id < int(trace.next):
		return
	var n := int(wk.cargo.get(trace.good,0))
	if wk.good == trace.good:
		n += wk.amount
	if n > 0:
		trace.shop = shop.id
		trace.receipt = [trace.store, Goods.name_key(trace.good), n, "b."+shop.def_id, shop.id]
		w.log_chronicle("landing.shop", trace.receipt)
		TradeSys.note(w,"landing.shop",trace.receipt)
