extends SceneTree
## Deterministic order accounting and long-run tests; does not use player slots.

var failed := 0
var checked := 0


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		printerr("FAIL: ", label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var long_run := OS.get_cmdline_user_args().has("long")
	SaveStore.DIR = "user://civic_save_test/"
	var fixture := Scenario.new_game({"seed":828})
	check(SaveStore.save_world("interrupted",fixture,"first"),"write initial city")
	check(SaveStore.rename("interrupted","second"),"verify renamed city")
	var original := ProjectSettings.globalize_path(SaveStore.DIR + "interrupted.naru")
	check(DirAccess.rename_absolute(original,original + ".previous") == OK,"simulate interrupted replacement")
	check(SaveStore.list().any(func(entry: Dictionary) -> bool: return entry.name == "second"),"recover on listing")
	check(SaveStore.load_world("interrupted").money == fixture.money,"recover previous city")
	SaveStore.delete("interrupted")
	for id in SettingDB.ids():
		for kind in MapGen.KINDS:
			var city := Scenario.new_game({"setting":id, "seed":828, "map_kind":kind, "size":100, "mode":"free"})
			check(not CivicSys.options(city).is_empty() and CivicSys.order(city,0), id + " " + kind)
		var w := Scenario.new_game(CampaignDB.start_opts(id + "_1","Test"))
		var money := w.money
		var rice := w.stock("rice")
		var first := int(CivicSys.options(w)[0].id)
		check(CivicSys.order(w,0,first) and CivicSys.cancel(w,first), id + " cancel")
		check(not CivicSys.cancel(w,first) and w.stock("rice") == rice and w.money == money, id + " exactly one refund")
		check(CivicSys.order(w,0,first,1), id + " special terms")
		var quote: Dictionary = w.civic.jobs[0]
		match SettingDB.nation_of(id):
			"korea": check(quote.rice == 80 and quote.cost == 120, id + " double load")
			"china": check(quote.qty == 40 and w.stock("rice") == rice - 40, id + " larger reserve")
			"japan": check(quote.days == 4 and quote.cost == 85, id + " express")
		check(CivicSys.cancel(w,first) and w.stock("rice") == rice and w.money == money,id + " special refund")
		check(CivicSys.order(w,0), id + " first order")
		check(not CivicSys.order(w,0) and w.money == money - 60, id + " no double spend")
		check(CivicSys.lines(w).size() == 3 and CivicSys.actions(w)[0].active, id + " view")
		var copy := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
		for i in 32:
			CivicSys.daily(copy)
		check(int(copy.civic.get("done",0)) == 1 and copy.stock("rice") > rice, id + " restored order settled")
		check(w.civic.jobs.size() == 1 and copy.civic.jobs.is_empty(), id + " independent saves")
		check(MissionSys.value(copy, ["civic",1]) == 1, id + " count")
		match SettingDB.nation_of(id):
			"korea":
				var good := "cloth" if id == "korea_joseon1" else "pottery"
				copy.give_stock(good, 6)
				var stock := copy.stock(good)
				check(CivicSys.order(copy,1) and copy.stock(good) == stock - 6, id + " load")
				check(CivicSys.order(copy,2,1), id + " priority")
				check(CivicSys.prioritize(copy,0) and CivicSys.prioritize(copy,1), id + " itinerary changes")
				CivicSys.daily(copy)
				CivicSys.daily(copy)
				check(copy.trade_total == 0 and copy.civic.get("a2",0) == 1, id + " queue")
				for d in 40:
					CivicSys.daily(copy)
				check(copy.trade_total > 0 and copy.civic.done == 3, id + " revenue")
			"china":
				var before := copy.stock("rice")
				check(CivicSys.order(copy,2) and copy.stock("rice") == before - 20, id + " escrow")
				copy.take_stock("rice", before)
				check(not CivicSys.order(copy,1), id + " held grain unavailable")
				for d in 11:
					CivicSys.daily(copy)
				check(copy.civic.done == 2 and copy.favor > 50, id + " remittance")
			"japan":
				check(CivicSys.order(copy,1,1), id + " contract")
				copy.take_stock("paper",copy.stock("paper"))
				for d in 30:
					CivicSys.daily(copy)
				check(copy.civic.done == 1 and copy.civic.get("trust1",50) == 38, id + " breach")
				check(copy.civic.get("trust0",0) == 55, id + " independent streets")
		for event in EventDB.ids():
			var ev := EventDB.get_event(event)
			if id in ev.get("when",{}).get("setting",[]):
				EventSys.raise_event(copy,event)
				var report := EventSys.choose(copy,EventSys.default_choice(copy))
				check(not report.is_empty() and copy.event_seen.has(event), id + " " + event)
				break
		if long_run:
			var town := Scenario.new_game({"setting":id,"seed":4242,"map_kind":"harbor","size":120})
			for m in 240:
				for tick in Balance.TICKS_PER_DAY * Balance.DAYS_PER_MONTH:
					town.step()
				var valid := is_finite(town.sentiment) and is_finite(town.favor) and town.pop >= 0
				for b: Building in town.buildings.values():
					for n in b.store.values():
						valid = valid and int(n) >= 0
				check(valid, id + " month " + str(m))
			print(id, " 240 months: ",town.pop," residents, ",town.money," coins")
	print("CIVIC: ",checked," checks, ",failed," failures")
	quit(1 if failed else 0)
