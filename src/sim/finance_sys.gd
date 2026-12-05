class_name FinanceSys
extends RefCounted
## Month-end bookkeeping: taxes, wages, upkeep, sentiment, and the history snapshot the
## statistics screens read.


static func monthly(w: World) -> void:
	var tax := 0.0
	var tiers_sum := 0
	var houses := 0
	var hungry := 0
	var watered := 0
	for b: Building in w.buildings.values():
		if not b.def.is_house() or b.pop <= 0:
			continue
		tax += b.pop * HousingDB.tax(b.tier)
		tiers_sum += b.tier
		houses += 1
		if b.hungry_days > 5:
			hungry += 1
		if w.water_cov[b.y * w.w + b.x] > 0:
			watered += 1
	var tax_income := int(roundf(tax * w.tax_rate / float(Balance.BASE_TAX_RATE)))
	var wages := int(roundf(w.employed * w.wage / 10.0))
	var upkeep := 0
	for b: Building in w.buildings.values():
		if not b.paused:
			upkeep += b.def.upkeep
	if not w.sandbox:
		w.earn(tax_income, "tax")
		w.spend(wages, "wage")
		w.spend(upkeep, "upkeep")
		if w.money < 0:
			var interest := int(ceil(-w.money * Balance.LOAN_INTEREST_YEAR / 12.0))
			w.spend(interest, "interest")

	# ---- Sentiment --------------------------------------------------------------------
	var food := w.food_total()
	var food_months := float(food) / maxf(1.0, w.pop * Balance.FOOD_PER_PERSON_MONTH)
	var target := 52.0
	target += clampf((food_months - 2.0) * 4.0, -18.0, 12.0)
	if houses > 0:
		target -= 28.0 * float(hungry) / houses
		target += 8.0 * float(watered) / houses
		target += (float(tiers_sum) / houses - 1.0) * 6.0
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
		"work": w.workforce, "emp": w.employed, "jobs": w.jobs,
	})
	if w.history.size() > 1200:
		w.history.pop_front()
	w.last_ledger = w.ledger
	w.ledger = {}
	if w.money < Balance.DEBT_LIMIT * 0.6 and not w.sandbox:
		w.post("bad", "notice.debt", [], Vector2i(-1, -1))
