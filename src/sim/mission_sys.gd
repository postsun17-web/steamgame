class_name MissionSys
extends RefCounted
## Campaign goals: measuring them, and deciding when a mission is won or lost.

const CHALLENGE_MONTHS := 60
const CHALLENGE_GOALS := [["pop", 100], ["sentiment", 60], ["money", 2000]]


## Current value of what a goal measures.
static func value(w: World, goal: Array) -> int:
	match str(goal[0]):
		"civic":
			return int(w.civic.get("done", 0))
		"civic_path":
			return _path_progress(w, str(goal[1]))
		"pop":
			return w.pop
		"tier":
			var n := 0
			for b: Building in w.buildings.values():
				if b.def.is_house() and b.tier >= int(goal[1]):
					n += b.def.size * b.def.size
			return n
		"build":
			var n := 0
			for b: Building in w.buildings.values():
				if b.def_id == str(goal[1]):
					n += 1
			return n
		"stock":
			return w.stock(str(goal[1]))
		"money":
			return w.money
		"sentiment":
			return int(w.sentiment)
		"festival":
			return w.festivals
		"tools":
			return w.tools
		"repel":
			return w.raids_repelled
		"troops":
			return w.troops()
		"wall":
			return w.wall_count()
		"trade":
			return w.trade_total
		"ships":
			return TradeSys.afloat(w, "merchant")
		"ports":
			return w.known_ports.size()
		"requests":
			return w.requests_met
		"favor":
			return int(w.favor)
	return 0


static func target(goal: Array) -> int:
	return int(goal[goal.size() - 1])


static func met(w: World, goal: Array) -> bool:
	return value(w, goal) >= target(goal)


static func goals(w: World) -> Array:
	if w.mode == "challenge":
		return CHALLENGE_GOALS
	var base: Array = CampaignDB.get_mission(w.mission).get("goals", [])
	if w.mode == "campaign" and w.civic.get("use_path", false):
		for i in base.size():
			var g: Array = base[i]
			# The original route always counts. Never rewrite the shared campaign
			# table, completed-order counters or inherited pledge progress.
			if g[0] != "civic" or target(g) <= 1:
				continue
			var result: Dictionary = w.legacy.get("result", {})
			if result.get("civic_path", not met(w, g)):
				var selected := base.duplicate()
				selected[i] = ["civic_path", SettingDB.nation_of(w.setting_id), 2]
				return selected
	return base


## One completed specialty order plus one independent city achievement.
## Use current city conditions, just like the existing stock/building goals.
static func _path_progress(w: World, nation: String) -> int:
	var progress := int(int(w.civic.get("a2" if nation == "china" else "a1", 0)) > 0)
	match nation:
		"korea":
			var initial := TradeSys.starting_ports(w)
			for port: String in w.known_ports:
				if port not in initial and TradeSys.port_open(w, port):
					return progress + 1
		"china":
			var rice := 0
			for depot: Building in w.depots:
				rice += preload("res://src/sim/household.gd").public_units(depot, "rice")
				if rice >= 40:
					return progress + 1
		"japan":
			for b: Building in w.buildings.values():
				if b.def_id == "shop" and b.has_road and b.staff > 0 and not b.paused:
					return progress + 1
	return progress


static func civic_option(w: World) -> Dictionary:
	if w.mode != "campaign" or w.mission_state != "":
		return {}
	for g: Array in CampaignDB.get_mission(w.mission).get("goals", []):
		if g[0] == "civic" and target(g) > 1 and not met(w, g):
			var nation := SettingDB.nation_of(w.setting_id)
			return {"active":bool(w.civic.get("use_path", false)), "help":"path.goal." + nation,
				"ready":_path_progress(w, nation) >= 2, "count":value(w,g), "target":target(g)}
	return {}


static func choose_civic(w: World, enabled: bool) -> bool:
	var opt := civic_option(w)
	if opt.is_empty() or opt.active == enabled:
		return false
	w.civic["use_path"] = enabled
	return true


static func met_count(w: World) -> int:
	var n := 0
	for g: Array in goals(w):
		if met(w, g):
			n += 1
	return n


## Offer a calendar change only for an outstanding campaign objective.
## One request per event, including after a reload. Chapter two keeps its
## original first-event restriction and its old save marker.
static func event_pending(w: World) -> bool:
	if w.mode != "campaign" or w.mission_state != "" or w.threat <= 0 or not w.raid.is_empty():
		return false
	if w.mission == "korea_silla_2" and w.raid_count > 0:
		return false
	for goal: Array in goals(w):
		if goal[0] == "repel":
			return not met(w, goal)
	return false


static func event_requested(w: World) -> bool:
	if w.mission == "korea_silla_2":
		return w.legacy.get("early_call", false)
	return int(w.legacy.get("advanced_event", -1)) == w.raid_count


static func can_advance_event(w: World) -> bool:
	if w.raid_cd <= 1 or not event_pending(w) or event_requested(w):
		return false
	for goal: Array in goals(w):
		if goal[0] != "repel" and not met(w, goal):
			return false
	return true


static func advance_event(w: World) -> bool:
	if not can_advance_event(w):
		return false
	w.raid_cd = 1
	if w.mission == "korea_silla_2":
		w.legacy["early_call"] = true
		w.log_chronicle("depth.advanced")
	else:
		w.legacy["advanced_event"] = w.raid_count
		w.log_chronicle("path.advanced")
	return true


## Reuse the closed monthly accounts so existing saves get the same credit.
## A zero month breaks a run. An unfinished month is never counted.
static func trade_run(w: World) -> int:
	var best := 0
	var streak := 0
	for entry: Dictionary in w.history:
		var net := int(entry.get("led", {}).get("trade", 0)) - int(entry.get("merchant_upkeep", 0))
		streak = streak + 1 if net > 0 else 0
		best = maxi(best, streak)
	return best


## Optional distinctions are deliberately separate from goals() and met_count().
## Shape: translation key, achieved value, target. Freeze them with the victory.
static func bonuses(w: World) -> Array:
	if w.mode != "campaign" or not CampaignDB.has(w.mission):
		return []
	var result: Dictionary = w.legacy.get("result", {})
	if result.has("bonuses"):
		return result.bonuses
	var landmarks := 0
	for district: Dictionary in w.districts.values():
		if int(district.get("stage", 0)) >= 5:
			landmarks += 1
	var initial := TradeSys.starting_ports(w)
	var discoveries := {}
	for port: String in w.known_ports:
		if port not in initial and TradeSys.port_open(w, port):
			discoveries[port] = true
	return [
		["depth.discover", discoveries.size(), 2],
		["depth.profit", trade_run(w), 3],
		["depth.landmark", landmarks, 1],
	]


static func _finish(w: World) -> void:
	LegacySys.finish(w)
	if w.mode == "campaign" and w.legacy.has("result") and not w.legacy.result.has("bonuses"):
		if w.civic.get("use_path", false):
			w.legacy.result["civic_path"] = goals(w).any(func(g: Array) -> bool: return g[0] == "civic_path")
		w.legacy.result["bonuses"] = bonuses(w)


## Months left before the time limit; -1 when the mission has none.
static func months_left(w: World) -> int:
	if w.mode == "challenge":
		return maxi(0, CHALLENGE_MONTHS - w.months)
	var years := int(CampaignDB.get_mission(w.mission).get("years", 0))
	if years <= 0:
		return -1
	return maxi(0, years * Balance.MONTHS_PER_YEAR - w.months)


## Translation key and arguments describing a goal ("goal.<kind>").
static func describe(goal: Array) -> Array:
	var kind := str(goal[0])
	match kind:
		"civic_path":
			return ["path.goal." + str(goal[1]), []]
		"tier":
			return ["goal.tier", [target(goal), HousingDB.tier(int(goal[1]))["key"]]]
		"build":
			return ["goal.build", [target(goal), "b." + str(goal[1])]]
		"stock":
			return ["goal.stock", [target(goal), Goods.name_key(str(goal[1]))]]
	return ["goal." + kind, [target(goal)]]


static func monthly(w: World) -> void:
	if (w.mission == "" and w.mode != "challenge") or w.mission_state != "":
		return
	# Purchases already reduce ledger.trade. Merchant upkeep is booked in
	# aggregate upkeep, so remember its share without charging a second time.
	# Older months retain their historical net ledger, without guessed costs.
	if w.mode == "campaign" and not w.history.is_empty() and not w.history.back().has("merchant_upkeep"):
		w.history.back()["merchant_upkeep"] = 0 if w.sandbox else TradeSys.afloat(w, "merchant") * int(TradeSys.KINDS.merchant.upkeep)
	LegacySys.monthly(w)
	var list := goals(w)
	if list.is_empty():
		return
	if met_count(w) == list.size():
		w.mission_state = "won"
		_finish(w)
		w.log_chronicle("chron.mission_won", ["mode.challenge" if w.mode == "challenge" else CampaignDB.title_key(w.mission)])
		w.mission_ended.emit(true)
		return
	if months_left(w) == 0:
		w.mission_state = "lost"
		_finish(w)
		w.log_chronicle("chron.mission_lost", ["mode.challenge" if w.mode == "challenge" else CampaignDB.title_key(w.mission)])
		w.mission_ended.emit(false)
