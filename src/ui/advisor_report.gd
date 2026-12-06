extends RefCounted
## Read only. A recommendation names the view or building that can resolve it.
## Only active, connected jobs count towards a shortage of available workers.

static func priorities(w: World) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var fire: Building
	var road: Building
	var water: Building
	var hungry: Building
	var market: Building
	var market_open := false
	var vacancies := 0
	for b: Building in w.buildings.values():
		if b.fire_risk >= Balance.FIRE_WARN_RISK and (fire == null or b.fire_risk > fire.fire_risk):
			fire = b
		if b.def_id == "market":
			market = b
			market_open = market_open or (b.has_road and b.staff > 0 and not b.paused)
		if not b.paused and b.def.workers > 0:
			if b.has_road:
				vacancies += maxi(0, b.def.workers - b.staff)
			elif road == null:
				road = b
		if b.def.is_house() and b.pop > 0:
			if not HousingSys.watered(w, b) and water == null:
				water = b
			if b.hungry_days > 0 and (hungry == null or b.hungry_days > hungry.hungry_days):
				hungry = b
	if fire != null:
		issues.append(_entry("fire", "fire", fire))
	if w.money < 0 and not w.sandbox:
		issues.append(_entry("deficit", "finance", null, [Lang.num(w.money)]))
	if not market_open and w.pop > 0:
		issues.append(_entry("market" if market == null else "closed", "market", market))
	if hungry != null:
		issues.append(_entry("hungry", "food", hungry, [hungry.hungry_days]))
	if water != null:
		issues.append(_entry("dry", "water", water))
	if road != null:
		issues.append(_entry("road", "road", road, [road.def.name_key()]))
	if vacancies > 0:
		issues.append(_entry("short", "labor", null, [vacancies]))
	if w.pop >= w.housing_cap:
		issues.append(_entry("full", "growth"))
	if w.sentiment < 40 and not w.sandbox and w.money >= 0:
		issues.append(_entry("mood", "finance", null, [int(w.sentiment)]))
	# In a healthy city offer checks, without inventing emergencies.
	var available := {"growth": "homes", "labor": "staff", "finance": "books", "officers": "people", "food": "food"}
	if w.history.is_empty() or w.sandbox:
		available.erase("finance")
	for issue: Dictionary in issues:
		available.erase(issue.action)
	for action: String in available:
		if issues.size() >= 3:
			break
		issues.append(_entry(available[action], action, null, [], false))
	return issues.slice(0, 3)


static func _entry(key: String, action: String, target: Building = null, args: Array = [], urgent: bool = true) -> Dictionary:
	return {"text": Lang.t("advice." + key, args), "action": action, "urgent": urgent,
		"target": target.id if target != null else 0}
