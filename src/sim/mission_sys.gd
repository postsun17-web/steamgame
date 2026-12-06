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
	return CampaignDB.get_mission(w.mission).get("goals", [])


static func met_count(w: World) -> int:
	var n := 0
	for g: Array in goals(w):
		if met(w, g):
			n += 1
	return n


## Chapter two can advance its first scheduled event without skipping any
## preparation time, simulating time, or awarding the remaining objective.
static func can_advance_event(w: World) -> bool:
	if w.mode != "campaign" or w.mission != "korea_silla_2" or w.mission_state != "":
		return false
	if w.raid_cd <= 1 or w.threat <= 0 or not w.raid.is_empty() or w.raid_count > 0 or w.raids_repelled > 0:
		return false
	if w.legacy.get("early_call", false):
		return false
	for goal: Array in goals(w):
		if goal[0] != "repel" and not met(w, goal):
			return false
	return true


static func advance_event(w: World) -> bool:
	if not can_advance_event(w):
		return false
	w.raid_cd = 1
	w.legacy["early_call"] = true
	w.log_chronicle("depth.advanced")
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
