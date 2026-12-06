class_name FinanceSys
extends RefCounted
## Month-end bookkeeping: taxes, wages, upkeep, sentiment, and the history snapshot the
## statistics screens read.

## Services whose coverage lifts the mood of the town: id -> points at full coverage.
const MOOD_SERVICES := {
	"health": 4.0, "safety": 3.0, "religion": 3.0, "edu": 2.0, "culture": 3.0, "fun": 3.0, "book": 1.0,
}


## Share (0..1) of lived-in houses that currently have each service.
static func coverage(w: World) -> Dictionary:
	var houses := 0
	var count := {}
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		houses += 1
		for s in b.svc:
			count[s] = int(count.get(s, 0)) + 1
		if HousingSys.watered(w, b):
			count["water"] = int(count.get("water", 0)) + 1
	var out := {}
	for s in count:
		out[s] = float(count[s]) / float(maxi(1, houses))
	return out


## Visiting merchants pay for passage and mooring. Only settled sales on
## the entry network draw traffic. Extra empty docks do not multiply it.
const MAX_VISITS := 6
const VISIT_VOLUME := 8.0

static func visitor_fees(w: World, closed_month: bool = false) -> int:
	if w.sandbox or w.pop <= 0: return 0
	var volume := 0.0
	var clerks := 0
	var pier := false
	for b: Building in w.buildings.values():
		if b.paused or b.staff <= 0 or not b.has_road: continue
		if not (b.def.is_vendor() or b.def_id in ["office","dock"]): continue
		if not w.linked_to_entry(b.access): continue
		if b.def_id == "office": clerks += b.staff
		elif b.def_id == "dock": pier = true
		else:
			# Orders are booked against three months of actual sales, so the
			# timing of a harvest or shopping trip cannot wipe out a busy route.
			var current := float(b.ledger.get("today_sales",0))
			var recent := float(b.ledger.get("sales",0)) + float(b.ledger.get("previous_sales",0))
			# The HUD uses completed months so the forecast does not drop on day one.
			var samples := w.months + (1 if closed_month else 0)
			if samples == 0:
				volume += current
			else:
				volume += (recent + float(b.ledger.get("prior_sales", 0))) / mini(3, samples)
	var visits := mini(mini(MAX_VISITS, clerks * 2), floori(volume / VISIT_VOLUME))
	return visits * (9 if pier else 8)


## Interest applies to drawn credit, never to accrued interest or to the
## part of a mandatory payment beyond the authorised overdraft.
static func interest_due(w: World) -> int:
	var overdraft := maxi(0, -w.money - int(w.accounts.get("unpaid_interest",0)))
	var principal := w.loan + mini(overdraft, -Balance.DEBT_LIMIT)
	return ceili(principal * Balance.LOAN_INTEREST_YEAR / 12.0)


static func monthly(w: World) -> void:
	const Home = preload("res://src/sim/household.gd")
	Home.monthly(w)
	var tiers_sum := 0
	var houses := 0
	var hungry := 0
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		tiers_sum += mini(b.tier, 4)
		houses += 1
		if b.hungry_days > 5:
			hungry += 1
	var tax_income := int(w.ledger.get("tax", 0))
	var wages := -int(w.ledger.get("wage", 0))
	var upkeep := World.District.upkeep(w)
	var monuments := 0
	for b: Building in w.buildings.values():
		if not b.paused and not Home.private_firm(b):
			upkeep += b.def.upkeep
		if b.def.effect == "monument":
			monuments += 1
	if not w.sandbox:
		w.earn(visitor_fees(w,true), "passage")
		w.spend(upkeep, "upkeep")
		var interest := interest_due(w)
		w.spend(interest, "interest")
		w.accounts.unpaid_interest = mini(maxi(0,-w.money), int(w.accounts.get("unpaid_interest",0)) + interest)

	# ---- Sentiment --------------------------------------------------------------------
	var food := w.food_total()
	var food_months := float(food) / maxf(1.0, w.pop * Balance.FOOD_PER_PERSON_MONTH)
	var cov := coverage(w)
	var target := 50.0
	target += clampf((food_months - 2.0) * 4.0, -18.0, 12.0)
	if houses > 0:
		target -= 28.0 * float(hungry) / houses
		target += 8.0 * float(cov.get("water", 0.0))
		target += (float(tiers_sum) / houses - 1.0) * 5.0
		for s: String in MOOD_SERVICES:
			target += float(MOOD_SERVICES[s]) * float(cov.get(s, 0.0))
	target += minf(3.0, monuments)
	target += w.bonus("rites") * 30.0
	target += w.comforts * 1.5
	if w.effects.has("drought"):
		target -= 4.0
	if w.workforce > 0:
		var unemp := float(w.workforce - w.employed) / w.workforce
		if unemp > 0.08:
			target -= (unemp - 0.08) * 45.0
	target += (Balance.BASE_TAX_RATE - w.tax_rate) * 2.2
	target += (w.wage - Balance.WAGE_DEFAULT) * 0.8
	target += [6.0, 0.0, -6.0][clampi(w.difficulty, 0, 2)]
	target = clampf(target, 0.0, 100.0)
	var drift := Balance.SENTIMENT_DRIFT_MONTH
	w.sentiment = clampf(w.sentiment + clampf(target - w.sentiment, -drift, drift), 0.0, 100.0)

	# ---- History ----------------------------------------------------------------------
	w.history.append({
		"y": w.year, "m": w.month, "pop": w.pop, "money": w.money, "food": food,
		"sent": int(w.sentiment), "tax": tax_income, "wage": wages, "upkeep": upkeep,
		"work": w.workforce, "emp": w.employed, "jobs": w.jobs, "led": w.ledger.duplicate(),
	})
	if w.history.size() > 1200:
		w.history.pop_front()
	w.last_ledger = w.ledger
	w.ledger = {}
	if w.money < Balance.DEBT_LIMIT * 0.6 and not w.sandbox:
		w.post("bad", "notice.debt", [], Vector2i(-1, -1))


## Income and spending by category over the last `months` finished months.
static func report(w: World, months: int) -> Dictionary:
	var out := {}
	var n := w.history.size()
	for i in range(maxi(0, n - months), n):
		var led: Dictionary = w.history[i].get("led", {})
		for k in led:
			out[k] = int(out.get(k, 0)) + int(led[k])
	return out
