extends SceneTree

func _init() -> void:
	var failures := 0
	for seed_value in [777,4242,828]:
		var w := Scenario.new_game({"seed":seed_value,"map_kind":"harbor","size":120,"threat":0})
		# All three runs use the same fire protection as the original long-run probe.
		if w.pop > 0:
			var fh := BuildingDB.get_def("firehouse")
			var watch: Building = null
			for r in range(1,12):
				for dy in range(-r,r+1):
					for dx in range(-r,r+1):
						if watch==null and w.can_place(fh,w.start.x+dx,w.start.y+dy)=="":
							watch = w.place("firehouse",w.start.x+dx,w.start.y+dy,true,false)
		var low := w.money
		var start := w.money
		for month in 240:
			for tick in Balance.TICKS_PER_DAY*Balance.DAYS_PER_MONTH: w.step()
			low = mini(low,w.money)
			if month in [11,59,119,239]:
				var sales := 0.0
				var private_cash := 0.0
				for b: Building in w.buildings.values():
					if b.def.is_vendor(): sales += float(b.ledger.get("sales",0))
					if b.def.is_house(): private_cash += float(b.ledger.get("cash",0))
				print(seed_value," month ",month+1," balance ",w.money," pop ",w.pop," workers ",w.employed," sales ",roundi(sales)," savings ",roundi(private_cash)," food ",w.food_total()," last year ",FinanceSys.report(w,12))
		if low<0 or w.money < start-500 or w.pop<20 or w.loan!=0: failures += 1
	print("20-year stability failures: ",failures)
	quit(1 if failures else 0)
