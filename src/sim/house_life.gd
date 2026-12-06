extends RefCounted
## Firsts of one address, not simulated biographies. At most eight dated
## entries per house and eight highlights across the lifetime of the city.
const WAGE := 1
const SHOP := 2
const RECOVERED := 4
const HUNGER_DAYS := 5


static func _latest(rows: Array, limit: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(rows.size()-1, maxi(-1,rows.size()-limit-1),-1):
		result.append(rows[i].duplicate(true))
	return result


static func entries(h: Building, limit: int = 3) -> Array[Dictionary]:
	return _latest(h.ledger.get("life",[]),limit)


static func highlights(w: World, limit: int = 6) -> Array[Dictionary]:
	return _latest(w.life_milestones.values(),limit)


static func _record(w: World, h: Building, bit: int, kind: String, args: Array) -> void:
	var seen := int(h.ledger.get("life_seen",0))
	if seen & bit:
		return
	h.ledger.life_seen = seen | bit
	var day := mini(w.day,Balance.DAYS_PER_MONTH)
	var row := {"y":w.year,"m":w.month,"day":day,"key":"life."+kind,"args":args,
		"tick":w.tick,"bit":bit}
	h.ledger.get_or_add("life",[]).append(row)
	if w.life_milestones.has(bit):
		return
	# Keep one copy outside the rolling chronicle so old firsts are neither
	# repeated nor lost after 600 other civic, disaster and trade entries.
	w.log_chronicle("life.city."+kind,[h.id]+args)
	var entry := w.chronicle.back() as Dictionary
	entry.day = day
	entry.home = h.id
	entry.tile = Vector2i(h.x,h.y)
	w.life_milestones[bit] = entry.duplicate(true)


static func paid(w: World, h: Building, job: Building) -> void:
	# PopulationSys._commute uses the same seed and role for this job.
	var female := job.def.roamer_role in [Roles.WOMAN,Roles.VENDOR,Roles.WATER]
	var worker := "@p:%d:%d" % [h.id*997+job.id,int(female)]
	_record(w,h,WAGE,"wage",[worker,job.def.name_key(),job.id])


static func bought(w: World, h: Building, shop: Building, shopper: Walker) -> void:
	var who := "@p:%d:%d" % [shopper.seed,int(shopper.role==Roles.WOMAN)]
	_record(w,h,SHOP,"shop",[shop.def.name_key(),shop.id,Goods.name_key(shopper.good),shopper.amount,who])


static func upgraded(w: World, h: Building) -> void:
	if h.tier>=2 and h.pop>0:
		_record(w,h,1 << (h.tier+1),"up",[HousingDB.tier(h.tier).key,h.pop])


static func meal(w: World, h: Building, before: int) -> void:
	if int(h.ledger.get("life_seen",0)) & RECOVERED:
		return
	if before>=HUNGER_DAYS or h.hungry_days>=HUNGER_DAYS:
		h.ledger.life_hungry = true
	if before>0 and h.hungry_days==0 and h.ledger.erase("life_hungry"):
		_record(w,h,RECOVERED,"recovered",[h.pop])


## Keep the earliest recorded first of each kind across a redeveloped plot.
## No past dates are invented for a save made before these records existed.
static func inherit(h: Building, previous: Array) -> void:
	var firsts := {}
	var seen := 0
	for old: Building in previous:
		seen |= int(old.ledger.get("life_seen",0))
		for row: Dictionary in old.ledger.get("life",[]):
			if not firsts.has(row.bit) or row.tick<firsts[row.bit].tick:
				firsts[row.bit] = row
	var rows := firsts.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return a.tick<b.tick)
	h.ledger.life = rows.duplicate(true)
	h.ledger.life_seen = seen


static func seed_old(h: Building) -> void:
	if not h.def.is_house() or h.ledger.has("life_seen"):
		return
	var seen := 0
	if h.ledger.get("income",0.0)>0 or h.ledger.get("last_income",0.0)>0:
		seen |= WAGE
	if h.ledger.has("last_shop"):
		seen |= SHOP
	for tier in range(2,h.tier+1):
		seen |= 1 << (tier+1)
	if seen:
		h.ledger.life_seen = seen
