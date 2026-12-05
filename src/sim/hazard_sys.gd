class_name HazardSys
extends RefCounted
## Everyday dangers of a wooden town: fire risk that builds up where no fireman passes,
## and petty theft in neighbourhoods without a watch.


static func fire_rate(b: Building) -> float:
	var d := b.def
	if d.is_house():
		return Balance.HOUSE_FIRE_BASE + b.tier * 0.4 if b.pop > 0 else 0.0
	return float(d.fire)


static func monthly(w: World) -> void:
	var scale: float = [0.7, 1.0, 1.3][clampi(w.difficulty, 0, 2)]
	var warned := false
	var burned: Array[Building] = []
	for b: Building in w.buildings.values():
		var rate := fire_rate(b)
		if rate <= 0.0 or b.def.unique:
			continue
		var before := b.fire_risk
		b.fire_risk = minf(100.0, b.fire_risk + rate * scale)
		if before < Balance.FIRE_WARN_RISK and b.fire_risk >= Balance.FIRE_WARN_RISK and not warned:
			warned = true
			w.post("warn", "notice.fire_risk", [_name_key(b)], Vector2i(b.x, b.y))
		if b.fire_risk > Balance.FIRE_START_RISK:
			var chance := (b.fire_risk - Balance.FIRE_START_RISK) * Balance.FIRE_CHANCE_PER_POINT
			if w.rng.randf() < chance:
				burned.append(b)
	for b in burned:
		if not w.buildings.has(b.id):
			continue
		w.post("bad", "notice.fire", [_name_key(b)], Vector2i(b.x, b.y))
		w.log_chronicle("chron.fire", [_name_key(b)])
		w.destroy(b)
		w.sentiment = maxf(0.0, w.sentiment - 1.5)
	_theft(w)


static func _name_key(b: Building) -> String:
	return str(HousingDB.tier(b.tier)["key"]) if b.def.is_house() else b.def.name_key()


## Unwatched, discontented neighbourhoods lose money to thieves.
static func _theft(w: World) -> void:
	if w.sandbox or w.sentiment >= 60.0 or w.money <= 0:
		return
	var unrest := (60.0 - w.sentiment) / 60.0
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.tier < 2 or b.pop <= 0 or b.svc.has("safety"):
			continue
		if w.rng.randf() < Balance.THEFT_CHANCE_MONTH * (0.5 + unrest) * (1.0 - minf(0.9, w.bonus("justice") * 2.5)):
			var loss := mini(w.money, 10 + b.pop * 3)
			w.spend(loss, "theft")
			w.post("warn", "notice.theft", [loss], Vector2i(b.x, b.y))
			return
