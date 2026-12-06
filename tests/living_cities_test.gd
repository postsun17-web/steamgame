extends SceneTree
## Exercise the unassisted start, including a save and reload during a shopping trip.
func _init() -> void:
	var failures := 0
	for sid in SettingDB.ids():
		var w := Scenario.new_game({"setting":sid, "seed":828, "mode":"free"})
		var sales := 0.0
		var taxes := 0
		var jobs := 0
		var hunger := 0
		for m in 24:
			for tick in Balance.TICKS_PER_DAY * Balance.DAYS_PER_MONTH:
				w.step()
				if m == 0 and tick == 82:
					w = World.from_dict(w.to_dict().duplicate(true))
			taxes += int(w.last_ledger.get("tax",0))
			for b: Building in w.buildings.values():
				if b.def.is_vendor(): sales += float(b.ledger.get("sales",0))
				if b.def.is_house() and b.pop > 0:
					if b.hungry_days > 5: hunger += 1
					jobs += EconomySys.worker_count(b)
					if float(b.ledger.cash) < -0.00001 or not is_finite(float(b.ledger.cash)): failures += 1
		print(sid," pop=",w.pop," food=",w.food_total()," sales=",roundi(sales)," tax=",taxes," balance=",w.money," hungry household-months=",hunger)
		if w.setting_id != sid or sales <= 0 or taxes <= 0 or jobs == 0 or w.pop < 20 or w.money < 0 or hunger > 10: failures += 1
	print("Living cities: ",SettingDB.ids().size()," settings, ",failures," failures")
	quit(1 if failures else 0)
