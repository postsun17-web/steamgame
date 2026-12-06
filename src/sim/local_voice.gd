extends RefCounted
## Selection-time observations only. Never enqueue a journey or spend money.
const Home = preload("res://src/sim/household.gd")
const FILTERS = ["money","stock","route","jobless"]

static func _sellers(w: World) -> Array[Building]:
	var shops: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.paused or not b.has_road or not b.def.is_vendor() or b.def.service != "food":
			continue
		if b.staff > 0 or (b.shelf() > 0 and float(b.ledger.get("cash", 1.0)) <= 0):
			shops.append(b)
	return shops


static func _problem(w: World, h: Building, shops: Array[Building]) -> String:
	if h.pop <= 0 or not h.def.is_house() or h.ledger.has("shopping") or h.stored_food() >= h.pop:
		return ""
	if not h.has_road:
		return "route"
	var result := "route"
	var cash := float(h.ledger.get("cash", h.pop * Home.SAVINGS))
	for shop in shops:
		if h.access.distance_squared_to(shop.access) > Home.SHOP_LIMIT * Home.SHOP_LIMIT:
			continue
		var steps := Home.walk_distance(w,h,shop)
		if steps < 0 or steps > Home.SHOP_LIMIT:
			continue
		if result == "route": result = "stock"
		for good: String in shop.def.sells:
			if not Goods.is_food(good) or shop.stored(good) <= 0:
				continue
			if Home.price(shop,good) <= cash:
				return ""
			result = "money"
	return result


static func problem(w: World, h: Building) -> String:
	return _problem(w,h,_sellers(w))


static func scan(w: World, market_id: int = -1) -> Dictionary:
	var result := {"stock":[],"money":[],"route":[],"jobless":[],"customers":0}
	var shops := _sellers(w)
	for h: Building in w.buildings.values():
		if not h.def.is_house() or h.pop <= 0: continue
		if market_id >= 0 and int(h.ledger.get("last_shop",-1)) == market_id:
			result.customers += 1
		var key := _problem(w,h,shops)
		if key != "": result[key].append(h.id)
		if EconomySys.worker_count(h) == 0: result.jobless.append(h.id)
	return result


## A mission note belongs to a place that can actually affect its progress.
static func objective(w: World, b: Building) -> Array:
	if w.mission_state != "" or w.mission.is_empty(): return []
	var office := b.def_id == "office"
	var local: String = {"korea":"dock","china":"office","japan":"market"}.get(SettingDB.nation_of(w.setting_id),"")
	var pending := []
	for g: Array in MissionSys.goals(w):
		if MissionSys.met(w,g): continue
		if g[0] in ["civic","civic_path"] and b.def_id == local: return g
		if g[0] == "tier" and b.def.is_house() and b.tier < int(g[1]): return g
		if g[0] == "stock" and (b.def.is_depot() or b.def.produce == g[1]): return g
		if g[0] == "pop" and b.def.is_house(): pending = g
		if g[0] in ["ships","ports","trade"] and b.def_id in ["dock","tradepost","shipyard"]: return g
		if g[0] == "festival" and b.def.effect == "festival": return g
		if office and pending.is_empty(): pending = g
	return pending
