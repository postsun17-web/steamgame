class_name TradeSys
extends RefCounted
## Overseas trade and the fleet.
##
## Two ways to trade. A trade office (tradepost) draws visiting merchants, who buy what
## the city marks for export and bring what it marks for import, at poor prices. The
## city's own ships, built at a shipyard and berthed at the docks, sail a route to a
## foreign port and back, selling dear and buying cheap, at the mercy of storms and
## pirates. Warships keep the home waters safer and carry soldiers against pirate lairs.
##
## A ship is a Dictionary: id, kind ("merchant" / "war"), state ("build", "home", "out",
## "port", "back", "fleet"), dest (port id or ""), t / days (progress of the current leg),
## cargo {good: units}, wait (days until it tries to leave), trips, earned, met (the sea
## has already had its say on this leg).

const KINDS := {
	"merchant": {"cost": 500, "wood": 50, "days": 50, "cap": 100, "upkeep": 8, "power": 0.0},
	"war": {"cost": 800, "wood": 70, "days": 70, "cap": 0, "upkeep": 16, "power": 12.0},
}
const BERTHS_PER_DOCK := 2
const SPEED := 60.0                # kilometres a day
const PORT_DAYS := 5               # in a foreign harbour
const HOME_DAYS := 3               # unloading at home
const MIN_CARGO := 15              # a ship does not sail for less (unless it has orders to buy)
const OTHER_PRICE := 0.8           # what a port pays for goods it does not ask for
const VISITOR_SELL := 0.75         # visiting merchants pay this share of the base price
const VISITOR_BUY := 1.35          # and ask this much
const VISITOR_UNITS := 30          # units a fully staffed trade office moves each way a month
const COMFORTS: Array[String] = ["tea", "silk", "spice", "luxury"]
const LOG_MAX := 60
const DEN_RANGE_KM := 1500.0
const DEN_NEAR_KM := 320.0         # a lair troubles lanes that pass this close
const MODE_NONE := 0
const MODE_EXPORT := 1
const MODE_IMPORT := 2
const STARTING_PORTS := 3
static var _initial_charts := {}


# =======================================================================================
# Setting up
# =======================================================================================

static func setup(w: World) -> void:
	var st := SettingDB.get_setting(w.setting_id)
	w.ships.clear()
	w.fleet = {}
	w.voyage_log.clear()
	w.trade_policy = {}
	w.route_imports.clear()
	for g: String in st.get("exports", []):
		# Keep enough timber for a shipyard and a first vessel.
		w.trade_policy[g] = {"mode": MODE_EXPORT, "keep": 120 if g == "wood" else 40}
	for g: String in st.get("imports", []):
		w.trade_policy[g] = {"mode": MODE_IMPORT, "keep": 20}
	# The nearest harbours are known from the start; the rest must be found.
	var h := home(w)
	w.known_ports = starting_ports(w)
	# Pirate lairs within reach of the home waters.
	w.dens = {}
	if w.threat > 0:
		var here := PortDB.lonlat(h)
		var near: Array = []
		for d in PortDB.DENS:
			var km := PortDB.km(here, Vector2(float(d["lon"]), float(d["lat"])))
			if km <= DEN_RANGE_KM:
				near.append([km, str(d["id"])])
		near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for i in mini(3, near.size()):
			w.dens[near[i][1]] = {"str": 14.0 + 7.0 * w.threat + w.rng.randi_range(0, 8), "quiet": 0}


static func home(w: World) -> String:
	return str(SettingDB.get_setting(w.setting_id).get("home", "cheonghae"))


## The opening chart depends only on the setting. Never share the mutable
## list with a city, which appends destinations as its merchants reach them.
static func starting_ports(w: World) -> Array:
	if not _initial_charts.has(w.setting_id):
		var list := ports(w)
		var h := home(w)
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return PortDB.distance(h, a["id"]) < PortDB.distance(h, b["id"]))
		var chart := []
		for i in mini(STARTING_PORTS, list.size()):
			chart.append(str(list[i]["id"]))
		_initial_charts[w.setting_id] = chart
	return _initial_charts[w.setting_id].duplicate()


static func era(w: World) -> int:
	return int(SettingDB.get_setting(w.setting_id)["era"])


## Foreign ports of this age, in the order of PortDB.
static func ports(w: World) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := home(w)
	for p in PortDB.ports_for(era(w)):
		if str(p["id"]) != h:
			out.append(p)
	return out


static func port_open(w: World, id: String) -> bool:
	if id == home(w) or not PortDB.has(id):
		return false
	var eras: Array = PortDB.get_port(id)["eras"]
	var e := era(w)
	return e >= int(eras[0]) and e <= int(eras[1]) and PortDB.route(home(w), id).size() >= 2


static func known(w: World, id: String) -> bool:
	return w.known_ports.has(id)


static func policy(w: World, good: String) -> Dictionary:
	return w.trade_policy.get(good, {"mode": MODE_NONE, "keep": 0})


static func reserve_goal(w: World, good: String) -> int:
	for goal: Array in MissionSys.goals(w):
		if goal[0] == "stock" and goal[1] == good:
			return MissionSys.target(goal)
	return 0


static func set_policy(w: World, good: String, mode: int, keep: int) -> void:
	w.trade_policy[good] = {"mode": clampi(mode, 0, 2), "keep": clampi(keep, 0, maxi(990, reserve_goal(w, good)))}
	w.trade_changed.emit()


## A route is the city's round trip to a particular port. All ships on it
## share the same first purchase. The city's import limits still apply.
static func set_route_import(w: World, port: String, good: String) -> bool:
	if not known(w, port) or not port_open(w, port):
		return false
	if good == "":
		w.route_imports.erase(port)
	elif good in Goods.ALL and buy_price(w, port, good) > 0:
		w.route_imports[port] = good
	else:
		return false
	w.trade_changed.emit()
	return true


static func import_order(w: World, port: String) -> Array:
	var first := str(w.route_imports.get(port, ""))
	if first == "" or first not in Goods.ALL or buy_price(w, port, first) <= 0:
		return Goods.ALL
	var order := Goods.ALL.duplicate()
	order.erase(first)
	order.push_front(first)
	return order


## Units above the level the city keeps for itself.
static func surplus(w: World, good: String) -> int:
	var p := policy(w, good)
	if int(p["mode"]) != MODE_EXPORT:
		return 0
	return maxi(0, w.stock(good) - int(p["keep"]))


## Units the city would like to bring in.
static func shortfall(w: World, good: String) -> int:
	var p := policy(w, good)
	if int(p["mode"]) != MODE_IMPORT:
		return 0
	return maxi(0, int(p["keep"]) - w.stock(good))


# =======================================================================================
# Harbour, yard and ships
# =======================================================================================

static func _count(w: World, effect: String, staffed: bool) -> int:
	var n := 0
	for b: Building in w.buildings.values():
		if b.def.effect == effect and not b.paused and (not staffed or b.staff > 0):
			n += 1
	return n


static func docks(w: World) -> int:
	var n := 0
	for b: Building in w.buildings.values():
		if b.def_id == "dock":
			n += 1
	return n


static func berths(w: World) -> int:
	return docks(w) * BERTHS_PER_DOCK


static func yards(w: World) -> int:
	return _count(w, "shipyard", true)


## Ships afloat (not counting those still on the slip).
static func afloat(w: World, kind: String = "") -> int:
	var n := 0
	for s in w.ships:
		if str(s["state"]) != "build" and (kind == "" or str(s["kind"]) == kind):
			n += 1
	return n


static func find(w: World, id: int) -> Dictionary:
	for s in w.ships:
		if int(s["id"]) == id:
			return s
	return {}


static func upkeep(w: World) -> int:
	var n := 0
	for s in w.ships:
		if str(s["state"]) != "build":
			n += int(KINDS[str(s["kind"])]["upkeep"])
	return n


## "" when a ship of this kind can be laid down, otherwise why not.
static func can_build(w: World, kind: String) -> String:
	if not KINDS.has(kind):
		return "err.ship_kind"
	if yards(w) <= 0:
		return "err.no_shipyard"
	if w.ships.size() >= berths(w):
		return "err.no_berth"
	var building := 0
	for s in w.ships:
		if str(s["state"]) == "build":
			building += 1
	if building >= yards(w):
		return "err.yard_busy"
	var k: Dictionary = KINDS[kind]
	if not w.can_afford(int(k["cost"]), int(k["wood"])):
		return "err.ship_cost"
	return ""


static func build_ship(w: World, kind: String) -> bool:
	if can_build(w, kind) != "":
		return false
	var k: Dictionary = KINDS[kind]
	w.spend(int(k["cost"]), "build", int(k["wood"]))
	w.ships.append({"id": w.next_ship, "kind": kind, "state": "build", "dest": "", "t": 0, "days": int(k["days"]),
		"cargo": {}, "wait": 0, "trips": 0, "earned": 0, "met": false})
	w.next_ship += 1
	w.trade_changed.emit()
	return true


## Sells a ship that lies at home (or scraps one on the slip) for a third of its price.
static func sell_ship(w: World, id: int) -> bool:
	for i in w.ships.size():
		var s: Dictionary = w.ships[i]
		if int(s["id"]) != id:
			continue
		if str(s["state"]) != "home" and str(s["state"]) != "build":
			return false
		w.earn(int(KINDS[str(s["kind"])]["cost"]) / 3, "build")
		w.ships.remove_at(i)
		w.trade_changed.emit()
		return true
	return false


## Gives a merchant ship its route: it sails there and back until told otherwise.
static func assign(w: World, id: int, dest: String) -> bool:
	var s := find(w, id)
	if s.is_empty() or str(s["kind"]) != "merchant":
		return false
	if dest != "" and not port_open(w, dest):
		return false
	# Keep this leg's real port until unloading. A blank next order cancels repeats.
	if str(s["state"]) in ["out", "port", "back"]:
		if dest == str(s["dest"]):
			s.erase("next_dest")
		else:
			s["next_dest"] = dest
		w.trade_changed.emit()
		return true
	s["dest"] = dest
	if str(s["state"]) == "home":
		s["wait"] = 0
	w.trade_changed.emit()
	return true


# =======================================================================================
# Prices, distances, risk
# =======================================================================================

static func leg_days(w: World, dest: String) -> int:
	return maxi(2, int(ceil(PortDB.distance(home(w), dest) / SPEED)))


## What one unit fetches in a foreign port.
static func sell_price(w: World, port_id: String, good: String) -> int:
	var p := PortDB.get_port(port_id)
	if p.is_empty() or not Goods.PRICE.has(good):
		return 0
	var mult := float((p["buys"] as Dictionary).get(good, OTHER_PRICE))
	# A port does not buy back what it sells.
	if (p["sells"] as Dictionary).has(good):
		mult = minf(mult, float(p["sells"][good]) * 0.9)
	return maxi(1, int(roundf(float(Goods.PRICE[good]) * mult * (1.0 + w.bonus("trade")))))


## What one unit costs there; 0 when the port does not sell it.
static func buy_price(_w: World, port_id: String, good: String) -> int:
	var p := PortDB.get_port(port_id)
	if p.is_empty() or not (p["sells"] as Dictionary).has(good):
		return 0
	return maxi(1, int(roundf(float(Goods.PRICE[good]) * float(p["sells"][good]))))


static func den_pos(id: String) -> Vector2:
	for d in PortDB.DENS:
		if str(d["id"]) == id:
			return Vector2(float(d["lon"]), float(d["lat"]))
	return Vector2.ZERO


static func den_active(w: World, id: String) -> bool:
	return w.dens.has(id) and int(w.dens[id]["quiet"]) <= 0


## Lairs that trouble the way to a port.
static func dens_on(w: World, dest: String) -> Array[String]:
	var out: Array[String] = []
	var way := PortDB.route(home(w), dest)
	for id: String in w.dens:
		if not den_active(w, id):
			continue
		var at := den_pos(id)
		for p in way:
			if PortDB.km(p, at) <= DEN_NEAR_KM:
				out.append(id)
				break
	return out


## Chance (0..0.6) that pirates fall on a ship on one leg of the way to `dest`.
static func risk(w: World, dest: String) -> float:
	var r := 0.0
	for id in dens_on(w, dest):
		r += float(w.dens[id]["str"]) / 100.0 * 0.35
	var guard := 0
	for s in w.ships:
		if str(s["kind"]) == "war" and str(s["state"]) == "home":
			guard += 1
	r *= 1.0 - minf(0.6, 0.2 * guard)
	r *= 1.0 - minf(0.9, w.bonus("navy") * 2.0)
	return clampf(r, 0.0, 0.6)


## True when lairs are known and every one of them lies quiet: no sea raiders come.
static func pirates_quiet(w: World) -> bool:
	if w.dens.is_empty():
		return false
	for id: String in w.dens:
		if den_active(w, id):
			return false
	return true


## Where a ship is (longitude, latitude), for the map.
static func ship_pos(w: World, s: Dictionary) -> Vector2:
	var h := home(w)
	var state := str(s["state"])
	if state == "fleet" and not w.fleet.is_empty():
		var a := PortDB.lonlat(h)
		var b := den_pos(str(w.fleet["den"]))
		var f := clampf(float(w.fleet["t"]) / maxf(1.0, float(w.fleet["days"])), 0.0, 1.0)
		return a.lerp(b, f if str(w.fleet["state"]) == "out" else 1.0 - f)
	var dest := str(s["dest"])
	if (state != "out" and state != "back" and state != "port") or dest == "":
		return PortDB.lonlat(h)
	if state == "port":
		return PortDB.lonlat(dest)
	var way := PortDB.route(h, dest)
	if way.size() < 2:
		return PortDB.lonlat(h)
	var f2 := clampf(float(s["t"]) / maxf(1.0, float(s["days"])), 0.0, 1.0)
	if state == "back":
		f2 = 1.0 - f2
	var total := 0.0
	for i in range(1, way.size()):
		total += PortDB.km(way[i - 1], way[i])
	var want := total * f2
	for i in range(1, way.size()):
		var seg := PortDB.km(way[i - 1], way[i])
		if want <= seg or i == way.size() - 1:
			return way[i - 1].lerp(way[i], clampf(want / maxf(0.001, seg), 0.0, 1.0))
		want -= seg
	return way[way.size() - 1]


# =======================================================================================
# Time
# =======================================================================================

static func note(w: World, key: String, args: Array = []) -> void:
	w.voyage_log.append({"y": w.year, "m": w.month, "key": key, "args": args})
	if w.voyage_log.size() > LOG_MAX:
		w.voyage_log.pop_front()


static func daily(w: World) -> void:
	if not w.fleet.is_empty():
		_fleet_day(w)
	if w.ships.is_empty():
		return
	var can_work := yards(w) > 0
	for s: Dictionary in w.ships.duplicate():
		match str(s["state"]):
			"build":
				if can_work:
					s["t"] = int(s["t"]) + 1
					if int(s["t"]) >= int(s["days"]):
						s["state"] = "home"
						s["t"] = 0
						w.post("good", "notice.ship_built", ["ship." + str(s["kind"]), int(s["id"])], Vector2i(-1, -1))
						note(w, "log.launched", ["ship." + str(s["kind"]), int(s["id"])])
			"home":
				if str(s["kind"]) == "merchant" and str(s["dest"]) != "":
					s["wait"] = int(s["wait"]) - 1
					if int(s["wait"]) <= 0 and not _depart(w, s):
						s["wait"] = 4
			"out", "back":
				s["t"] = int(s["t"]) + 1
				if not bool(s["met"]) and int(s["t"]) * 2 >= int(s["days"]):
					s["met"] = true
					_at_sea(w, s)
				if not w.ships.has(s):
					continue
				if int(s["t"]) >= int(s["days"]):
					if str(s["state"]) == "out":
						_arrive(w, s)
					else:
						_come_home(w, s)
			"port":
				s["t"] = int(s["t"]) + 1
				if int(s["t"]) >= PORT_DAYS:
					s["state"] = "back"
					s["t"] = 0
					s["met"] = false
					s["days"] = leg_days(w, str(s["dest"]))


static func monthly(w: World) -> void:
	if not w.sandbox:
		w.spend(upkeep(w), "upkeep")
	_visitors(w)
	_comforts(w)
	for id: String in w.dens:
		var d: Dictionary = w.dens[id]
		if int(d["quiet"]) > 0:
			d["quiet"] = int(d["quiet"]) - 1
			if int(d["quiet"]) <= 0:
				d["str"] = 14.0
				w.post("warn", "notice.den_back", [PortDB.den_key(id)], Vector2i(-1, -1))
		else:
			d["str"] = minf(30.0 + 12.0 * w.threat, float(d["str"]) + 0.5)


## Merchants from abroad call at the trade offices.
static func _visitors(w: World) -> void:
	var quota := 0.0
	for b: Building in w.buildings.values():
		if b.def.effect == "tradepost" and not b.paused:
			quota += VISITOR_UNITS * b.staff_ratio()
	if quota < 1.0:
		return
	var sell_left := int(quota)
	var buy_left := int(quota * 0.7)
	var sold := 0
	var spent := 0
	for g: String in Goods.ALL:
		var p := policy(w, g)
		if int(p["mode"]) == MODE_EXPORT and sell_left > 0:
			var n := w.take_stock(g, mini(surplus(w, g), sell_left))
			sell_left -= n
			sold += int(roundf(n * float(Goods.PRICE[g]) * VISITOR_SELL * (1.0 + w.bonus("trade"))))
		elif int(p["mode"]) == MODE_IMPORT and buy_left > 0:
			var price := int(ceil(float(Goods.PRICE[g]) * VISITOR_BUY))
			var want := clampi(shortfall(w, g) - _inbound(w, g), 0, buy_left)
			if not w.sandbox:
				want = mini(want, maxi(0, w.money - spent) / price)
			var n2 := w.give_stock(g, want)
			buy_left -= n2
			spent += n2 * price
	if sold > 0:
		w.earn(sold, "trade")
		w.trade_total += sold
	if spent > 0:
		w.spend(spent, "trade")
	if sold > 0 or spent > 0:
		note(w, "log.visitors", [sold, spent])


## A household buys imported luxuries from a public warehouse only when it
## has market access and enough savings left to cover staple food.
static func _comforts(w: World) -> void:
	const Home = preload("res://src/sim/household.gd")
	var rich := 0
	var buyers: Array[Building] = []
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.tier >= 4 and b.pop > 0:
			rich += b.pop
			if b.svc.has("market"):
				Home.open(b)
				buyers.append(b)
	w.comforts = 0.0
	if rich == 0: return
	var target := ceili(rich / 50.0)
	for g in COMFORTS:
		var need := target
		var price := int(Goods.PRICE[g])
		for h in buyers:
			if need <= 0: break
			var affordable := maxi(0, int((float(h.ledger.cash) - h.pop * 2.0) / price))
			var got := w.take_stock(g, mini(need, affordable))
			if got <= 0: continue
			Home.add(h.ledger, "cash", -got * price)
			Home.add(h.ledger, "spent", got * price)
			if not w.sandbox: w.earn(got * price, "commerce")
			w.comforts += float(got) / target
			need -= got


# =======================================================================================
# A merchant voyage
# =======================================================================================

static func _cargo_units(s: Dictionary) -> int:
	var n := 0
	for g in (s["cargo"] as Dictionary):
		n += int(s["cargo"][g])
	return n


static func _depart(w: World, s: Dictionary) -> bool:
	var dest := str(s["dest"])
	if not port_open(w, dest):
		s["dest"] = ""
		return false
	var cap := int(KINDS["merchant"]["cap"])
	# Best-paying goods first.
	var goods: Array[String] = []
	for g: String in Goods.ALL:
		if surplus(w, g) > 0:
			goods.append(g)
	goods.sort_custom(func(a: String, b: String) -> bool:
		return float(sell_price(w, dest, a)) / float(Goods.PRICE[a]) > float(sell_price(w, dest, b)) / float(Goods.PRICE[b]))
	var plan := {}
	var load := 0
	for g in goods:
		var n := mini(surplus(w, g), cap - load)
		if n > 0:
			plan[g] = n
			load += n
	var orders := false
	for g: String in Goods.ALL:
		var price := buy_price(w, dest, g)
		if shortfall(w, g) > _inbound(w, g) and price > 0 and (w.sandbox or w.money >= price):
			orders = true
	if load < MIN_CARGO and not orders and known(w, dest):
		return false
	var cargo := {}
	for g: String in plan:
		var got := w.take_stock(g, int(plan[g]))
		if got > 0:
			cargo[g] = got
	s["cargo"] = cargo
	s["state"] = "out"
	s["t"] = 0
	s["met"] = false
	s["days"] = leg_days(w, dest)
	note(w, "log.depart", ["ship.merchant", int(s["id"]), PortDB.name_key(dest), _cargo_units(s)])
	return true


## Half way: storm, pirates, or a fair wind.
static func _at_sea(w: World, s: Dictionary) -> void:
	var dest := str(s["dest"])
	var who := ["ship.merchant", int(s["id"])]
	if w.rng.randf() < risk(w, dest):
		var hard := 0.0
		for id in dens_on(w, dest):
			hard = maxf(hard, float(w.dens[id]["str"]))
		if hard >= 35.0 and w.rng.randf() < 0.12:
			w.ships.erase(s)
			w.post("bad", "notice.ship_taken", who, Vector2i(-1, -1))
			note(w, "log.ship_taken", who)
			w.sentiment = maxf(0.0, w.sentiment - 2.0)
			return
		var lost := _lose_cargo(w, s, w.rng.randf_range(0.3, 0.7))
		if lost > 0:
			w.post("bad", "notice.ship_robbed", who + [lost], Vector2i(-1, -1))
			note(w, "log.ship_robbed", who + [lost])
		else:
			note(w, "log.ship_chased", who)
		return
	var storm := 0.11 if w.month >= 7 and w.month <= 9 else 0.05
	storm *= 1.0 - minf(0.9, w.bonus("navy") * 2.0)
	var r := w.rng.randf()
	if r < storm:
		var lost2 := _lose_cargo(w, s, w.rng.randf_range(0.15, 0.4))
		s["days"] = int(s["days"]) + 4
		note(w, "log.storm", who + [lost2])
	elif r < storm + 0.1:
		s["days"] = maxi(int(s["t"]) + 1, int(s["days"]) - 3)
		note(w, "log.fair_wind", who)


static func _lose_cargo(_w: World, s: Dictionary, share: float) -> int:
	var lost := 0
	var cargo: Dictionary = s["cargo"]
	for g: String in cargo.keys():
		var n := int(ceil(int(cargo[g]) * share))
		cargo[g] = int(cargo[g]) - n
		lost += n
		if int(cargo[g]) <= 0:
			cargo.erase(g)
	return lost


static func _arrive(w: World, s: Dictionary) -> void:
	var dest := str(s["dest"])
	if not known(w, dest):
		w.known_ports.append(dest)
		w.favor = minf(100.0, w.favor + 1.0)
		w.post("good", "notice.port_found", [PortDB.name_key(dest)], Vector2i(-1, -1))
		w.log_chronicle("chron.port_found", [PortDB.name_key(dest)])
		note(w, "log.port_found", [PortDB.name_key(dest)])
	var revenue := 0
	var cargo: Dictionary = s["cargo"]
	for g: String in cargo:
		revenue += int(cargo[g]) * sell_price(w, dest, g)
	if revenue > 0:
		w.earn(revenue, "trade")
		w.trade_total += revenue
		s["earned"] = int(s["earned"]) + revenue
	# Spend available space and cash on the route's preferred import first.
	var hold := {}
	var room := int(KINDS["merchant"]["cap"])
	var spent := 0
	for g: String in import_order(w, dest):
		var price := buy_price(w, dest, g)
		if price <= 0 or room <= 0:
			continue
		var n := mini(shortfall(w, g) - _inbound(w, g), room)
		if not w.sandbox:
			n = mini(n, maxi(0, w.money - spent) / price)
		if n > 0:
			hold[g] = n
			room -= n
			spent += n * price
	if spent > 0:
		w.spend(spent, "trade")
		s["earned"] = int(s["earned"]) - spent
	s["cargo"] = hold
	s["state"] = "port"
	s["t"] = 0
	s["trips"] = int(s["trips"]) + 1
	note(w, "log.traded", ["ship.merchant", int(s["id"]), PortDB.name_key(dest), revenue, spent])


## Units of a good already on their way home in other holds.
static func _inbound(w: World, good: String) -> int:
	var n := 0
	for s in w.ships:
		if str(s["state"]) == "port" or str(s["state"]) == "back":
			n += int((s["cargo"] as Dictionary).get(good, 0))
	return n


static func _come_home(w: World, s: Dictionary) -> void:
	# Draw the dock bustle on regular merchant returns as well. Only civic
	# exports qualify for the extra settlement, paid in CivicSys.daily.
	World.District.arrival(w,-1,0)
	var cargo: Dictionary = s["cargo"]
	var landed := 0
	var extra := 0
	for g: String in cargo:
		var n := int(cargo[g])
		var put := preload("res://src/sim/relief_sys.gd").unload(w, s, g, n)
		landed += put
		# No room in the storehouses: sold on the quay for what it will fetch.
		if put < n:
			extra += int((n - put) * float(Goods.PRICE[g]) * OTHER_PRICE)
	if extra > 0:
		w.earn(extra, "trade")
		w.trade_total += extra
		s["earned"] = int(s["earned"]) + extra
		note(w, "log.overflow", [extra])
	s["cargo"] = {}
	s["state"] = "home"
	if s.has("next_dest"):
		s["dest"] = s["next_dest"]
		s.erase("next_dest")
	s["t"] = 0
	s["wait"] = HOME_DAYS
	note(w, "log.home", ["ship.merchant", int(s["id"]), landed])


# =======================================================================================
# Expeditions against the lairs
# =======================================================================================

static func war_ready(w: World) -> int:
	var n := 0
	for s in w.ships:
		if str(s["kind"]) == "war" and str(s["state"]) == "home":
			n += 1
	return n


static func den_days(w: World, den: String) -> int:
	return maxi(3, int(ceil(PortDB.km(PortDB.lonlat(home(w)), den_pos(den)) * 1.25 / SPEED)))


## "" when the fleet can sail against `den` with `men` soldiers aboard.
static func can_launch(w: World, den: String, men: int) -> String:
	if not w.fleet.is_empty():
		return "err.fleet_out"
	if not den_active(w, den):
		return "err.den_quiet"
	if war_ready(w) <= 0:
		return "err.no_warship"
	if men < 0 or men > w.troops():
		return "err.no_men"
	if MilitarySys.raid_active(w):
		return "err.under_raid"
	return ""


static func launch(w: World, den: String, men: int) -> bool:
	if can_launch(w, den, men) != "":
		return false
	var ids: Array = []
	for s in w.ships:
		if str(s["kind"]) == "war" and str(s["state"]) == "home":
			s["state"] = "fleet"
			ids.append(int(s["id"]))
	var berths := {}
	var left := men
	for sq in w.squads:
		if sq.side == 0 and not sq.dead and left > 0:
			var count := mini(left, sq.n)
			berths[sq.home] = count
			left -= count
	var aboard := -MilitarySys.change_soldiers(w, -men)
	w.fleet = {"den": den, "ships": ids, "men": aboard, "camps": berths, "t": 0, "days": den_days(w, den), "state": "out"}
	note(w, "log.fleet_out", [PortDB.den_key(den), ids.size(), aboard])
	w.trade_changed.emit()
	return true


## Strength the fleet would bring to bear (before luck).
static func fleet_power(w: World, ship_n: int, men: int) -> float:
	return (ship_n * float(KINDS["war"]["power"]) + men) * (1.0 + w.bonus("navy") + w.bonus("army") * 0.5)


static func _fleet_day(w: World) -> void:
	var f := w.fleet
	f["t"] = int(f["t"]) + 1
	if int(f["t"]) < int(f["days"]):
		return
	if str(f["state"]) == "out":
		_battle(w)
		if not w.fleet.is_empty():
			f["state"] = "back"
			f["t"] = 0
		return
	# Home again.
	for id in (f["ships"] as Array):
		var s := find(w, int(id))
		if not s.is_empty():
			s["state"] = "home"
	var back := 0
	var camps: Dictionary = f.get("camps", {})
	for id in camps:
		var camp := w.buildings.get(id) as Building
		if camp != null and camp.def.effect == "camp":
			back += MilitarySys.receive_company(w, camp, mini(int(camps[id]), int(f["men"]) - back))
	# An old save may lack a manifest, or a camp may have been demolished while away.
	for b: Building in w.buildings.values():
		if back >= int(f["men"]):
			break
		if b.def.effect == "camp":
			back += MilitarySys.receive_company(w, b, int(f["men"]) - back)
	note(w, "log.fleet_home", [(f["ships"] as Array).size(), back])
	if back < int(f["men"]):
		note(w, "log.retired", [int(f["men"]) - back])
	w.fleet = {}


static func _battle(w: World) -> void:
	var f := w.fleet
	var den := str(f["den"])
	var d: Dictionary = w.dens.get(den, {"str": 0.0, "quiet": 1})
	var ship_n := (f["ships"] as Array).size()
	var men := int(f["men"])
	var attack := fleet_power(w, ship_n, men) * w.rng.randf_range(0.85, 1.15)
	var defence := maxf(1.0, float(d["str"]) * w.rng.randf_range(0.85, 1.15))
	var ratio := attack / defence
	var won := ratio >= 1.0
	var dead := 0
	var sunk := 0
	if won:
		dead = int(roundf(men * clampf(0.3 / ratio, 0.04, 0.35)))
		if ratio < 1.15 and ship_n > 1 and w.rng.randf() < 0.3:
			sunk = 1
	else:
		dead = int(roundf(men * clampf(0.3 + 0.45 * (1.0 - ratio), 0.3, 0.8)))
		for i in ship_n:
			if w.rng.randf() < 0.35:
				sunk += 1
	if sunk >= ship_n:
		# No ship left to bring anyone home.
		dead = men
	f["men"] = men - dead
	for i in sunk:
		var id := int((f["ships"] as Array).pop_back())
		var s := find(w, id)
		if not s.is_empty():
			w.ships.erase(s)
	var loot := 0
	if won:
		loot = int(120 + float(d["str"]) * 14.0)
		w.earn(loot, "event")
		w.favor = minf(100.0, w.favor + 5.0)
		w.sentiment = minf(100.0, w.sentiment + 3.0)
		d["quiet"] = w.rng.randi_range(36, 60)
		d["str"] = 0.0
		w.dens_cleared += 1
		w.log_chronicle("chron.den_cleared", [PortDB.den_key(den)])
		w.post("good", "notice.den_cleared", [PortDB.den_key(den)], Vector2i(-1, -1))
	else:
		d["str"] = maxf(8.0, float(d["str"]) - attack * 0.3)
		w.sentiment = maxf(0.0, w.sentiment - 3.0)
		w.post("bad", "notice.fleet_beaten", [PortDB.den_key(den)], Vector2i(-1, -1))
	note(w, "log.battle_won" if won else "log.battle_lost", [PortDB.den_key(den), dead, sunk, loot])
	var lines: Array = [["report.dead", [dead], false], ["report.sunk", [sunk], false]]
	if won:
		lines.append(["report.loot", [loot], true])
		lines.append(["fx.favor", ["+5"], true])
	if (f["ships"] as Array).is_empty():
		w.fleet = {}
	EventSys.ask(w, {"kind": "report", "title": "report.won" if won else "report.lost",
		"text": "report.won.text" if won else "report.lost.text", "args": [PortDB.den_key(den)], "lines": lines})
