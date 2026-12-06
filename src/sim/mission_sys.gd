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
	LegacySys.monthly(w)
	var list := goals(w)
	if list.is_empty():
		return
	if met_count(w) == list.size():
		w.mission_state = "won"
		LegacySys.finish(w)
		w.log_chronicle("chron.mission_won", ["mode.challenge" if w.mode == "challenge" else CampaignDB.title_key(w.mission)])
		w.mission_ended.emit(true)
		return
	if months_left(w) == 0:
		w.mission_state = "lost"
		LegacySys.finish(w)
		w.log_chronicle("chron.mission_lost", ["mode.challenge" if w.mode == "challenge" else CampaignDB.title_key(w.mission)])
		w.mission_ended.emit(false)
