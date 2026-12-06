class_name Building
extends RefCounted
## One placed building. Plain data: systems in src/sim/ act on it.

var ledger: Dictionary = {}
var id: int = 0
var def_id: String = ""
var def: BuildingDef
var x: int = 0
var y: int = 0
var variant: int = 0
var built_tick: int = 0
var paused: bool = false

# Road access
var has_road: bool = false
var access: Vector2i = Vector2i(-1, -1)
var linked: bool = false        # road access reaches the city entry

# Work
var staff: int = 0
var prog: float = 0.0           # production progress 0..1
var out_stock: int = 0          # finished goods waiting for a porter
var grow: float = 0.0           # farms: share of the season that was worked
var stage: int = 0              # farms: 0 fallow, 1 seedlings, 2 green, 3 ripe
var store: Dictionary = {}      # good -> units (storages, markets, houses)
var cooldown: int = 0           # days until the next roamer may leave
var walkers_out: int = 0        # walkers currently away from this building
var buyer_out: int = 0          # market buyers currently fetching food
var idle_days: int = 0          # days output has waited
var in_stock: int = 0           # raw material on hand (workshops)
var fire_risk: float = 0.0      # 0..100
var closed: bool = false        # monthly supplies ran out
var dmg: float = 0.0            # damage raiders have done
var unit: String = ""           # camps: kind of company quartered here (UnitDB id)

# Housing
var tier: int = 0
var pop: int = 0
var incoming: int = 0           # immigrants on their way here
var svc: Dictionary = {}        # service id -> days left
var devolve_days: int = 0
var hungry_days: int = 0
var missing: Array[String] = [] # unmet needs for the next tier


func size() -> int:
	return def.size


func rect() -> Rect2i:
	return Rect2i(x, y, def.size, def.size)


func centre() -> Vector2:
	return Vector2(x + def.size * 0.5, y + def.size * 0.5)


func staff_ratio() -> float:
	if def.workers <= 0:
		return 1.0
	return float(staff) / float(def.workers)


func stored(good: String) -> int:
	return int(store.get(good, 0))


func stored_food() -> int:
	var n := 0
	for g in Goods.FOODS:
		n += int(store.get(g, 0))
	return n


func stored_goods() -> int:
	var n := 0
	for g in store:
		if not Goods.is_food(g):
			n += int(store[g])
	return n


func accepts(good: String) -> bool:
	if not def.accept.is_empty() and not def.accept.has(good):
		return false
	return (def.store_food > 0) if Goods.is_food(good) else (def.store_goods > 0)


## Units of the goods this vendor sells that are on its shelves.
func shelf() -> int:
	var n := 0
	for g: String in def.sells:
		n += int(store.get(g, 0))
	return n


func shelf_cap() -> int:
	return maxi(def.store_food, def.store_goods)


func food_kinds() -> int:
	var n := 0
	for g in Goods.FOODS:
		if int(store.get(g, 0)) > 0:
			n += 1
	return n


func free_space(good: String) -> int:
	if not def.accept.is_empty() and not def.accept.has(good):
		return 0
	if Goods.is_food(good):
		return maxi(0, def.store_food - stored_food())
	return maxi(0, def.store_goods - stored_goods())


func add(good: String, amount: int) -> int:
	var n := mini(amount, free_space(good))
	if n > 0:
		store[good] = stored(good) + n
	return n


func take(good: String, amount: int) -> int:
	var n := mini(amount, stored(good))
	if n > 0:
		store[good] = stored(good) - n
		# Direct losses (e.g. a flood) consume public stock first, then consigned lots.
		if ledger.has("lots") and ledger.lots.has(good):
			var lots: Dictionary = ledger.lots[good]
			var excess := -stored(good)
			for count in lots.values(): excess += int(count)
			for key in lots.keys():
				if excess <= 0: break
				var lost := mini(excess, int(lots[key]))
				lots[key] -= lost
				excess -= lost
				if lots[key] == 0: lots.erase(key)
	return n


func to_dict() -> Dictionary:
	return {
		"id": id, "def": def_id, "x": x, "y": y, "v": variant, "bt": built_tick, "pz": paused,
		"hr": has_road, "ac": access, "lk": linked,
		"st": staff, "pg": prog, "os": out_stock, "gr": grow, "sg": stage, "store": store,
		"cd": cooldown, "wo": walkers_out, "bo": buyer_out, "idl": idle_days,
		"ins": in_stock, "fr": fire_risk, "cl": closed, "dmg": dmg, "unit": unit,
		"tier": tier, "pop": pop, "inc": incoming, "svc": svc, "dv": devolve_days, "hd": hungry_days,
		"miss": missing, "ledger": ledger.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Building:
	var b := Building.new()
	b.ledger = d.get("ledger", {}).duplicate(true)
	b.id = d["id"]
	b.def_id = d["def"]
	b.def = BuildingDB.get_def(b.def_id)
	b.x = d["x"]
	b.y = d["y"]
	b.variant = d.get("v", 0)
	b.built_tick = d.get("bt", 0)
	b.paused = d.get("pz", false)
	b.has_road = d.get("hr", false)
	b.access = d.get("ac", Vector2i(-1, -1))
	b.linked = d.get("lk", false)
	b.staff = d.get("st", 0)
	b.prog = d.get("pg", 0.0)
	b.out_stock = d.get("os", 0)
	b.grow = d.get("gr", 0.0)
	b.stage = d.get("sg", 0)
	b.store = d.get("store", {})
	b.cooldown = d.get("cd", 0)
	b.walkers_out = d.get("wo", 0)
	b.buyer_out = d.get("bo", 0)
	b.idle_days = d.get("idl", 0)
	b.in_stock = d.get("ins", 0)
	b.fire_risk = d.get("fr", 0.0)
	b.closed = d.get("cl", false)
	b.dmg = d.get("dmg", 0.0)
	b.unit = d.get("unit", "")
	b.tier = d.get("tier", 0)
	b.pop = d.get("pop", 0)
	b.incoming = d.get("inc", 0)
	b.svc = d.get("svc", {})
	b.devolve_days = d.get("dv", 0)
	b.hungry_days = d.get("hd", 0)
	var miss: Array[String] = []
	for m in d.get("miss", []):
		miss.append(str(m))
	b.missing = miss
	return b
