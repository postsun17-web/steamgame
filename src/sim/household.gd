extends RefCounted
## Currency is fractional inside private accounts. Treasury postings carry fractions
## forward so rounding many small payments never creates a coin per transaction.
const SHOP_LIMIT := 22
const SAVINGS := 8.0
const CAPITAL_MONTHS := 13.0
const Life = preload("res://src/sim/house_life.gd")

static func private_firm(b: Building) -> bool:
	return b.def.is_vendor() or (b.def.produce != "" and not b.def.produce in ["tools","materials","weapons"])

static func add(d: Dictionary, key: String, amount: float) -> void:
	d[key] = float(d.get(key, 0.0)) + amount

static func treasury(w: World, key: String, amount: float) -> void:
	if w.sandbox: return
	add(w.accounts, key, amount)
	var coins := int(float(w.accounts[key]))
	w.accounts[key] -= coins
	if coins > 0: w.earn(coins, key)
	if coins < 0: w.spend(-coins, key)

static func open(b: Building) -> void:
	if b.ledger.has("cash"): return
	if b.def.is_house():
		b.ledger.cash = b.pop * SAVINGS
	elif private_firm(b):
		# Owners subscribe the working capital once, independently of public funds.
		b.ledger.cash = 6.0 * b.def.workers * CAPITAL_MONTHS + (360.0 if b.def.is_vendor() else 0.0)
		b.ledger.capital = b.ledger.cash

static func owners(b: Building, good: String) -> Dictionary:
	return b.ledger.get("lots", {}).get(good, {})

static func public_units(b: Building, good: String) -> int:
	var n := b.stored(good)
	for units in owners(b, good).values(): n -= int(units)
	return maxi(n, 0)

static func deposit(st: Building, producer: Building, good: String, amount: int) -> int:
	var n := st.add(good, amount)
	if n > 0 and producer != null and private_firm(producer):
		if not st.ledger.has("lots"): st.ledger.lots = {}
		if not st.ledger.lots.has(good): st.ledger.lots[good] = {}
		var lots := owners(st, good)
		lots[str(producer.id)] = int(lots.get(str(producer.id), 0)) + n
	return n

static func wholesale(g: String) -> float:
	if g == "cloth": return 4.6
	if g == "pottery": return 5.2
	if Goods.is_food(g): return 1.4 + (float(Goods.PRICE.get(g,4)) - 4.0) * 0.15
	return float(Goods.PRICE.get(g, 4)) * 0.32

static func sold(b: Building, value: float) -> void:
	open(b)
	add(b.ledger, "cash", value)
	add(b.ledger, "today_sales", value)

## A null buyer means public use. Private withdrawals prefer local produce.
static func withdraw(w: World, st: Building, g: String, requested: int, buyer: Building = null) -> int:
	var unit := wholesale(g)
	var n := mini(st.stored(g), maxi(0, requested))
	if buyer != null:
		open(buyer)
		n = mini(n, int(float(buyer.ledger.get("cash",0)) / unit))
	if n <= 0: return 0
	var lots := owners(st, g)
	var left := n if buyer != null else maxi(0, n - public_units(st, g))
	for id in lots.keys():
		if left == 0: break
		var count := mini(left, int(lots[id]))
		var seller := w.buildings.get(int(id)) as Building
		if seller != null: sold(seller, unit * count)
		else: add(w.accounts, "former_owners", unit * count)
		if buyer == null: treasury(w, "commerce", -unit * count)
		lots[id] -= count
		if lots[id] == 0: lots.erase(id)
		left -= count
	if buyer != null:
		add(buyer.ledger, "cash", -n * unit)
		add(buyer.ledger, "costs", n * unit)
		if left > 0: treasury(w, "commerce", left * unit)
	return st.take(g, n)

static func price(shop: Building, g: String) -> float:
	var fill := float(shop.shelf()) / maxi(1, shop.shelf_cap())
	var demand := clampf(float(shop.ledger.get("sales",0)) / 180.0, 0.0, 1.0)
	return snappedf(wholesale(g) * clampf(1.54 - fill * 0.32 + demand * 0.16, 1.22, 1.70), 0.01)

static func monthly_rate(w: World, job: Building) -> float:
	if not private_firm(job): return 4.8 + 0.10 * (w.wage - Balance.WAGE_DEFAULT)
	var sales := float(job.ledger.get("sales",0))
	var costs := float(job.ledger.get("last_costs",0))
	var demand := clampf((sales - costs) / maxf(30.0, costs), -1.0, 1.0)
	return (5.52 + 0.08 * (w.wage - Balance.WAGE_DEFAULT)) * (1.0 + demand * 0.12)

static func daily(w: World) -> void:
	var shops: Array[Building] = []
	var rates := {}
	for b: Building in w.buildings.values():
		open(b)
		if b.staff > 0 and not b.paused:
			var rate := monthly_rate(w,b) / Balance.DAYS_PER_MONTH
			if private_firm(b):
				rate = minf(rate, float(b.ledger.cash) / b.staff)
			rates[b.id] = rate
		if b.def.is_vendor() and (b.staff > 0 or b.shelf() > 0 and float(b.ledger.cash) <= 0.0) and not b.paused and b.has_road:
			shops.append(b)
	for h: Building in w.buildings.values():
		if not h.def.is_house() or h.pop <= 0: continue
		var jobs: Dictionary = h.ledger.get("jobs", {})
		var earned := 0.0
		for id in jobs:
			var job := w.buildings.get(int(id)) as Building
			if job == null or job.paused or job.staff <= 0: continue
			var pay := int(jobs[id]) * float(rates.get(job.id, 0))
			if private_firm(job):
				pay = minf(pay, maxf(0, float(job.ledger.cash)))
				add(job.ledger, "cash", -pay)
				add(job.ledger, "costs", pay)
			else:
				treasury(w, "wage", -pay)
			earned += pay
			if pay > 0 and not (int(h.ledger.get("life_seen",0)) & Life.WAGE):
				Life.paid(w,h,job)
		var tax := earned * w.tax_rate / 100.0
		if not h.svc.has("tax"): tax /= 1.0 + Balance.TAX_OFFICE_BONUS
		add(h.ledger, "income", earned)
		add(h.ledger, "tax", tax)
		add(h.ledger, "cash", earned - tax)
		treasury(w, "tax", tax)
		var district: Dictionary = w.districts.get(str(w.district_owner.get(h.id,-1)),{})
		if not district.is_empty():
			if not w.sandbox: add(district, "tax_carry", tax)
		if h.has_road and (w.day + h.id) % 4 == 0 and not h.ledger.has("shopping") and (h.stored_food() < h.pop * 2 or needs(h,"cloth") > 0 or needs(h,"pottery") > 0):
			shop_trip(w, h, shops)

static func monthly(w: World) -> void:
	for b: Building in w.buildings.values():
		var d := b.ledger
		if b.def.is_house():
			for k in ["income", "tax", "spent"]:
				d["last_" + k] = d.get(k, 0.0)
				d[k] = 0.0
		elif private_firm(b):
			open(b)
			var upkeep := minf(b.def.upkeep, float(d.cash))
			add(d,"cash",-upkeep)
			d.prior_sales = d.get("previous_sales",0.0)
			d.previous_sales = d.get("sales",0.0)
			d.sales = d.get("today_sales", 0.0)
			d.today_sales = 0.0
			d.last_costs = float(d.get("costs",0)) + upkeep
			d.costs = 0.0
			var reserve := float(d.cash) / maxf(1, b.def.workers * 5.52)
			d.hiring = 1.0 if reserve > 2.0 or d.sales >= d.last_costs else (0.5 if reserve > 0.0 else 0.0)
			if reserve <= 0.0: d.hiring = 0.0

static func needs(h: Building, g: String) -> int:
	if Goods.is_food(g): return maxi(0, int(ceil(h.pop * Balance.HOUSE_FOOD_MONTHS)) - h.stored_food())
	if g == "cloth" and h.tier >= 3: return maxi(0, ceili(h.pop * Balance.CLOTH_PER_PERSON_MONTH * Balance.HOUSE_GOODS_MONTHS) - h.stored(g))
	if g == "pottery" and h.tier >= HousingDB.BIG_TIER: return maxi(0, ceili(h.pop * Balance.POTTERY_PER_PERSON_MONTH * Balance.HOUSE_GOODS_MONTHS) - h.stored(g))
	return 0

## Cache by both entrances. An edited road or a new building invalidates old routes.
static func walk_distance(w: World, h: Building, shop: Building) -> int:
	var cache: Dictionary = w.get_meta(&"_shop_paths", {})
	if cache.get("version",-1) != w.road_version or cache.get("next",-1) != w.next_bid:
		cache = {"version":w.road_version, "next":w.next_bid}
		w.set_meta(&"_shop_paths", cache)
	var key := Vector2i(h.id,shop.id)
	if not cache.has(key):
		cache[key] = w.road_path(h.access,shop.access).size()-1
	return cache[key]

static func shop_trip(w: World, h: Building, shops: Array[Building]) -> void:
	var best := INF
	var chosen: Building
	var item := ""
	var reason := "route"
	for shop in shops:
		if h.access.distance_squared_to(shop.access) > SHOP_LIMIT * SHOP_LIMIT: continue
		var distance := walk_distance(w,h,shop)
		if distance < 0 or distance > SHOP_LIMIT: continue
		if reason == "route" and shop.def.service == "food": reason = "stock"
		for g: String in shop.def.sells:
			if shop.stored(g) < 1 or needs(h,g) <= 0: continue
			var p := price(shop,g)
			if p > float(h.ledger.cash):
				if Goods.is_food(g): reason = "money"
				continue
			var score := p + 0.08 * distance
			if not Goods.is_food(g) and h.stored_food() < h.pop: continue
			if Goods.is_food(g) and h.stored_food() >= h.pop:
				if h.stored(g) > 0: score += 15.0
			if score < best:
				best = score
				chosen = shop
				item = g
	if chosen == null:
		h.ledger.issue = reason if h.stored_food() < h.pop else ""
		return
	var wk := WalkerSys._new_at(w, Walker.Kind.SHOPPER, Roles.WOMAN if h.id % 2 else Roles.CITIZEN, h.access, h.id)
	if not WalkerSys._set_path(w, wk, chosen.access): return
	wk.dest = chosen.id
	wk.good = item
	w.add_walker(wk)
	h.ledger.shopping = wk.id

## The stock travels with the shopper. Payment is settled on safe return.
static func arrived(w: World, wk: Walker) -> void:
	var h := w.buildings.get(wk.home) as Building
	var shop := w.buildings.get(wk.dest) as Building
	if h == null or shop == null or h.pop == 0:
		cancel(w,wk)
		return
	if wk.state == Walker.State.OUT:
		if shop.paused or (shop.staff <= 0 and float(shop.ledger.get("cash",1.0)) > 0.0) or not WalkerSys._set_path(w,wk,h.access):
			cancel(w,wk)
			return
		var p := price(shop, wk.good)
		var available := float(h.ledger.cash)
		if not Goods.is_food(wk.good): available = maxf(0,available - h.pop * 0.5)
		var count := mini(needs(h,wk.good), int(available / p))
		if Goods.is_food(wk.good): count = mini(count, h.pop + 1)
		wk.amount = shop.take(wk.good, count)
		wk.cargo["due"] = wk.amount * p
		wk.state = Walker.State.BACK
		if wk.amount == 0: cancel(w,wk)
		return
	var due := float(wk.cargo.get("due",0))
	if due > float(h.ledger.cash) or not h.has_road:
		cancel(w,wk)
		return
	add(h.ledger,"cash",-due)
	add(h.ledger,"spent",due)
	sold(shop,due)
	h.store[wk.good] = h.stored(wk.good) + wk.amount
	h.svc["market" if Goods.is_food(wk.good) else "goods"] = World.District.service_days(w,shop.id,h.id,"market" if Goods.is_food(wk.good) else "goods")
	h.ledger.last_shop = shop.id
	h.ledger.last_good = wk.good
	if wk.amount>0 and due>0 and not (int(h.ledger.get("life_seen",0)) & Life.SHOP):
		Life.bought(w,h,shop,wk)
	h.ledger.issue = ""
	h.ledger.erase("shopping")
	wk.amount = 0
	WalkerSys.kill(w,wk)

## Older saves can contain a return trip whose business has already vanished.
## Preserve its title separately. A missing proprietor is not a public depot.
static func unclaimed(w: World, owner: int, good: String, amount: int) -> void:
	if amount <= 0: return
	var held: Dictionary = w.accounts.get_or_add("unclaimed_goods",{})
	var stock: Dictionary = held.get_or_add(str(owner),{})
	stock[good] = int(stock.get(good,0)) + amount


## Settle open trips before removing the ID. Neither a full warehouse nor
## rebuilding before the next walker tick may change the owner of the cargo.
static func close_firm(w: World, b: Building) -> void:
	open(b)
	for wk in w.walkers:
		if wk.dead: continue
		if wk.kind == Walker.Kind.SHOPPER and wk.dest == b.id:
			cancel(w,wk)
		elif wk.home == b.id and wk.kind == Walker.Kind.BUYER:
			if wk.state == Walker.State.BACK:
				b.in_stock += wk.amount
				for good in wk.cargo:
					b.store[good] = b.stored(good) + int(wk.cargo[good])
			wk.amount = 0
			wk.cargo.clear()
			WalkerSys.kill(w,wk)
		elif wk.home == b.id and wk.kind == Walker.Kind.PORTER:
			b.out_stock += wk.amount
			wk.amount = 0
			WalkerSys.kill(w,wk)
	var address := "%s/%d/%d" % [b.def_id,b.x,b.y]
	var saved: Dictionary = w.accounts.get_or_add("proprietors",{})
	saved[address] = {"cash":b.ledger.cash, "capital":b.ledger.get("capital",0.0),
		"shelves":b.store.duplicate(), "inputs":b.in_stock, "outputs":b.out_stock}


static func reopen(b: Building) -> void:
	b.store = b.ledger.get("shelves",{})
	b.in_stock = int(b.ledger.get("inputs",0))
	b.out_stock = int(b.ledger.get("outputs",0))
	for key in ["shelves","inputs","outputs"]:
		b.ledger.erase(key)


static func cancel(w: World, wk: Walker) -> void:
	if wk.dead: return
	var h := w.buildings.get(wk.home) as Building
	var shop := w.buildings.get(wk.dest) as Building
	if h != null: h.ledger.erase("shopping")
	if wk.amount > 0:
		if shop != null: shop.store[wk.good] = shop.stored(wk.good) + wk.amount
		else: unclaimed(w,wk.dest,wk.good,wk.amount)
	wk.amount = 0
	WalkerSys.kill(w,wk)
