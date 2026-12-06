class_name CivicSys
extends RefCounted
## Orders hold physical cargo outside depots until delivery, including across saves.
## UI previews and execution use the same quotes. No localized text in save files.

static func _nation(w: World) -> String:
	return SettingDB.nation_of(w.setting_id)


static func _t(key: String, args: Array = []) -> String:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node("Lang").t(key, args)


static func options(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match _nation(w):
		"korea":
			for port in w.known_ports:
				out.append({"id":out.size(), "label":PortDB.name_key(port)})
		"china":
			for b in w.depots:
				if b.def.store_food > 0:
					out.append({"id":b.id, "label":"b." + b.def_id, "tile":Vector2i(b.x,b.y)})
		"japan":
			for i in 3:
				out.append({"id":i, "label":"civic.street%d" % i})
	return out


static func _depot(w: World, target: int) -> Building:
	for b in w.depots:
		if b.def.store_food > 0 and (target == 0 or b.id == target):
			return b
	return null


static func _jobs(w: World) -> Array:
	return w.civic.get("jobs", [])


static func _find(w: World, target: int) -> Dictionary:
	for job: Dictionary in _jobs(w):
		if int(job.target) == target:
			return job
	return {}


static func _quote(w: World, a: int, target: int, terms: int = 0) -> Dictionary:
	var nation := _nation(w)
	var era := SettingDB.era_of(w.setting_id)
	var q := {"target":target, "a":a, "cost":0, "days":0, "qty":0, "good":"rice", "pay":0, "rice":0, "reason":"", "key":"civic." + nation + str(a)}
	var post := "trade"
	match nation:
		"korea":
			if target < 0 or target >= w.known_ports.size():
				q.reason = "civic.none"
				return q
			var port: String = w.known_ports[target]
			q.days = clampi(TradeSys.leg_days(w, port), 4, 18)
			q.port = port
			if a == 0:
				q.cost = 60
				q.rice = 40
			elif a == 1:
				q.good = "cloth" if era == 2 else "pottery"
				q.qty = 6
				q.pay = maxi(60, TradeSys.sell_price(w, port, q.good) * 6)
			else:
				q.cost = 35
				q.days = 2
				q.rice = 16
			if era == 1 and a == 1:
				q.pay += 50
				q.days += 4
			if era == 2 and a == 1:
				q.days += (30 - w.day) % 10
			if era == 3 and a == 1:
				q.pay += 15 * ((w.month + target) % 4)
			if not _find(w, target).is_empty():
				q.reason = "civic.busy"
			elif _jobs(w).size() >= 3 + TradeSys.afloat(w, "merchant"):
				q.reason = "civic.full"
		"china":
			post = "admin"
			var b := _depot(w, target)
			if b == null:
				q.reason = "civic.none"
				return q
			q.target = b.id
			q.qty = 20
			q.days = 6
			if a == 0:
				q.cost = 60
				q.rice = 40
				q.days = 14
			if a == 1:
				q.days = 2
				q.rice = 20
			if a == 2:
				q.pay = 85
				q.days = 10
			if era == 1 and a == 2:
				q.pay += mini(45, 15 * TradeSys.docks(w))
			if era == 2 and a == 1:
				q.days = 1 if MissionSys.value(w, ["build","canal",1]) > 0 else 5
			if era == 3 and a == 2:
				q.pay += 20 * mini(3, _jobs(w).size())
			if b.stored("rice") < int(q.qty):
				q.reason = "civic.short"
			if not _find(w, b.id).is_empty():
				q.reason = "civic.busy"
		"japan":
			post = "works"
			if target < 0 or target > 2:
				q.reason = "civic.none"
				return q
			q.days = [8,14,22][a] + target * 2
			q.trust = int(w.civic.get("trust%d" % target, 50))
			if a == 0:
				q.cost = 60
				q.rice = 35 + 5 * target
			else:
				q.good = ["wood","paper","pottery"][target]
				q.qty = 4 if a == 1 else 9
				q.pay = int(q.qty) * int(Goods.PRICE[q.good]) + int(q.trust) + 20 * a
				if a == 2 and int(q.trust) < 55:
					q.reason = "civic.trust"
				if era == 1 and int(q.trust) >= 60:
					q.days -= 4
				if era == 2 and a == 2:
					q.pay += 40 * mini(3, MissionSys.value(w, ["build","shop",1]))
				if era == 3:
					q.days = 8 + 3 * target
					q.pay += 70
			if not _find(w, target).is_empty():
				q.reason = "civic.busy"
	# Quotes are locked when signed. A later change of season or terms
	# only affects the next booking, including after a reload.
	if terms == 1:
		var done := int(w.civic.get("done", 0))
		match nation:
			"korea":
				if a == 1:
					q.qty *= 2
					q.pay *= 2
				else:
					q.cost *= 2
					q.rice *= 2
				q.days += 1 if done >= 1 else 3
				if done >= 3 and a == 1:
					q.pay += 30
			"china":
				q.qty *= 2
				q.rice *= 2
				q.cost *= 2
				q.pay *= 2
				if done >= 1 and a == 0:
					q.rice += 10
				if done >= 3 and a == 2:
					q.pay += 30
				q.days += 2
				if _depot(w,target).stored("rice") < q.qty and q.reason == "":
					q.reason = "civic.short"
			"japan":
				# Pay the workshops up front. The delivery premium recovers
				# only part of this fee, and only on a successful delivery.
				q.cost += 25 if a == 0 else 50
				if done >= 1:
					q.cost -= 10
				if done >= 3:
					q.trust_bonus = 2
				if a != 0:
					q.pay += 35
				q.days = maxi(2, int(q.days) / 2)
				q.express = true
	if q.reason == "" and int(q.cost) > 0 and not w.sandbox and w.money < int(q.cost):
		q.reason = "civic.money"
	if nation == "korea" and q.reason == "" and w.stock(q.good) < int(q.qty):
		q.reason = "civic.short"
	q.days = maxi(1, roundi(float(q.days) * (1.0 - w.bonus(post))))
	if q.days > 1 and LegacySys.matches(w, a) and LegacySys.progress(w) > 0:
		q.days -= 1
		q.pledge_fast = true
	return q


static func order(w: World, action: int, target: int = 0, terms: int = 0) -> bool:
	if action < 0 or action > 2 or terms not in [0,1]:
		return false
	var q := _quote(w, action, target, terms)
	if q.reason != "":
		return false
	var jobs := _jobs(w)
	w.spend(q.cost, "trade")
	match _nation(w):
		"korea":
			w.take_stock(q.good, q.qty)
			# Relief gets the next call, deferring existing consignments.
			if action == 1:
				jobs.append(q)
			else:
				jobs.push_front(q)
		"china":
			preload("res://src/sim/household.gd").withdraw(w, _depot(w, target), "rice", q.qty)
			jobs.append(q)
		"japan":
			# Workshops must deliver at maturity, not when signing.
			jobs.append(q)
	w.civic.jobs = jobs
	return true


## Never refund a partial unloading or a completed contract.
static func can_cancel(w: World, target: int) -> bool:
	var q := _find(w, target)
	if q.is_empty() or q.days <= 0 or q.get("relief",false):
		return false
	if _nation(w) == "japan" or q.qty == 0:
		return true
	var space := 0
	for b in w.depots:
		space += b.free_space(q.good)
	return space >= q.qty


static func cancel(w: World, target: int) -> bool:
	if not can_cancel(w,target):
		return false
	var q := _find(w,target)
	if _nation(w) != "japan":
		if _nation(w) == "china":
			var source := _depot(w,target)
			if source:
				q.qty -= source.add(q.good,q.qty)
		w.give_stock(q.good,q.qty)
	if not w.sandbox:
		w.earn(q.cost,"trade")
	_jobs(w).erase(q)
	return true


static func arrival(w: World, target: int) -> int:
	var loads: Array[int] = []
	loads.resize(1 + TradeSys.afloat(w,"merchant"))
	for q: Dictionary in _jobs(w):
		var slot := loads.find(loads.min())
		loads[slot] += int(q.days)
		if q.target == target:
			return loads[slot]
	return 0


static func priority_preview(w: World, target: int) -> String:
	if _nation(w) != "korea":
		return ""
	var days := arrival(w,target)
	var faster := int(_find(w,target).get("days",0))
	if faster <= 0 or days <= faster:
		return ""
	var displaced: Dictionary = _jobs(w)[TradeSys.afloat(w,"merchant")]
	return _t("civic.priority", [days, faster, PortDB.name_key(displaced.port)])


static func prioritize(w: World, target: int) -> bool:
	if priority_preview(w,target).is_empty():
		return false
	var q := _find(w,target)
	var jobs := _jobs(w)
	jobs.erase(q)
	jobs.push_front(q)
	return true


static func _trust_gain(q: Dictionary) -> int:
	var gain := (8 if q.get("express", false) else 5) + int(q.get("trust_bonus", 0))
	return mini(gain, 100 - int(q.get("trust", 50)))


static func daily(w: World) -> void:
	var jobs := _jobs(w)
	if jobs.is_empty():
		return
	var nation := _nation(w)
	var slots := 1 + TradeSys.afloat(w, "merchant") if nation == "korea" else jobs.size()
	for q: Dictionary in jobs.slice(0, slots):
		q.days = maxi(0, int(q.days) - 1)
		if q.days > 0:
			continue
		if q.get("relief",false):
			preload("res://src/sim/relief_sys.gd").arrive(w,q)
		if q.rice > 0:
			if nation == "china" and q.a == 0:
				var source := _depot(w,q.target)
				if source:
					q.rice -= source.add("rice", q.rice)
			if nation == "china" and q.a == 1:
				var markets: Array[Building] = []
				for b: Building in w.buildings.values():
					if b.def_id == "market" and b.has_road and not b.paused and b.staff > 0:
						markets.append(b)
				markets.sort_custom(func(left: Building, right: Building) -> bool:
					if left.stored_food() == right.stored_food():
						return left.id < right.id
					return left.stored_food() < right.stored_food())
				for b in markets:
					q.rice -= b.add("rice", q.rice)
					if q.rice == 0:
						break
			q.rice -= w.give_stock("rice", q.rice)
			if q.rice > 0:
				continue
		jobs.erase(q)
		if nation == "japan":
			var key := "trust%d" % int(q.target)
			if w.stock(q.good) < int(q.qty):
				w.civic[key] = maxi(0, int(q.trust) - 12)
				w.post("warn", "civic.failed", [q.key])
				continue
			w.take_stock(q.good, q.qty)
			w.civic[key] = int(q.trust) + _trust_gain(q)
		if nation == "china":
			if q.a == 1:
				w.sentiment = minf(100.0, w.sentiment + 2.0)
			elif q.a == 2:
				w.favor = minf(100.0, w.favor + 2.0)
		if nation == "korea":
			q.pay += preload("res://src/sim/district_sys.gd").arrival(w, int(q.a), int(q.pay))
		if q.pay > 0:
			w.earn(q.pay, "trade")
			if nation == "korea":
				w.trade_total += int(q.pay)
		for key in ["done", "a%d" % int(q.a)]:
			w.civic[key] = int(w.civic.get(key, 0)) + 1
		w.post("good", "civic.arrived", [q.key])
		w.log_chronicle("civic.arrived", [q.key])
		# The saved delivery count also gives old cities their unlocked terms.
		if int(w.civic.done) in [1, 3]:
			var args := ["growth.%s.%d" % [nation, w.civic.done]]
			w.post("good", "growth.unlocked", args)
			w.log_chronicle("growth.unlocked", args)
		LegacySys.on_delivery(w, int(q.a))


static func lines(w: World, target: int = 0) -> Array[String]:
	var out: Array[String] = []
	var b := _depot(w, target) if _nation(w) == "china" else null
	var job := _find(w, b.id if b != null else target)
	var days := int(job.get("days", 0))
	match _nation(w):
		"korea":
			var food := floori(float(w.food_stock()) * Balance.DAYS_PER_MONTH / maxi(1,w.pop))
			var slots := 1 + TradeSys.afloat(w, "merchant")
			if not job.is_empty():
				days = arrival(w,target)
			out.append(_t("civic.food", [food, slots]))
		"china":
			var free := b.stored("rice") if b else 0
			var held := int(job.get("qty", 0)) if days > 0 else 0
			out.append(_t("civic.grain", [free + held, held, free]))
		"japan":
			out.append(_t("civic.reputation", [int(w.civic.get("trust%d" % target, 50)), int(w.civic.get("done", 0))]))
	var note := _t("civic." + w.setting_id)
	if _nation(w) == "korea" and w.pop > 0:
		var first := 100000
		for q: Dictionary in _jobs(w):
			if int(q.rice) > 0:
				first = mini(first,arrival(w,q.target))
		var supply := floori(float(w.food_stock()) * Balance.DAYS_PER_MONTH / w.pop)
		if first < 100000 and first > supply:
			note = _t("civic.gap",[first-supply])
	elif _nation(w) == "japan" and int(job.get("qty",0)) > 0:
		var shortage := int(job.qty) - w.stock(job.good)
		if shortage > 0:
			note = _t("civic.missing",[Goods.name_key(job.good),shortage])
	out.append(note)
	out.append(_t("civic.idle", [int(w.civic.get("done",0))]) if job.is_empty() else _t("civic.wait", [job.key, days]) if days > 0 else _t("civic.full"))
	return out


static func actions(w: World, target: int = 0, terms: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in 3:
		var q := _quote(w, a, target, terms)
		var booked := _find(w, q.target)
		if int(booked.get("a",-1)) == a:
			q = booked.duplicate()
			q.reason = "civic.busy"
		var parts: Array[String] = []
		if q.cost > 0:
			parts.append("−" + _t("unit.coins", [q.cost]))
		if q.qty > 0:
			parts.append(_t(Goods.name_key(q.good)) + " −%d" % int(q.qty))
		parts.append(_t("civic.days", [q.days]))
		if q.pay > 0:
			parts.append("+" + _t("unit.coins", [q.pay]))
		if q.rice > 0:
			parts.append(_t("good.rice") + " +%d" % int(q.rice))
		if _nation(w) == "china" and a > 0:
			parts.append(_t("civic.benefit%d" % a))
		if _nation(w) == "japan":
			parts.append(_t("growth.trust", [_trust_gain(q)]))
		if q.get("pledge_fast", false):
			parts.append(_t("growth.fast"))
		out.append({"active":int(_find(w, q.target).get("a",-1)) == a, "title":_t(q.key), "detail":" · ".join(parts), "reason":_t(q.reason) if q.reason != "" else ""})
	return out
