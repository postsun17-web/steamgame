extends SceneTree
## Isolated cities, no player profile or disk saves.
const Relief = preload("res://src/sim/relief_sys.gd")
var failures := 0
var checks := 0

func _init() -> void:
	_run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		printerr("RELIEF: ", note)
		failures += 1

func _copy(w: World) -> World:
	return World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))

func _promise() -> void:
	var w := Scenario.new_game({"setting":"korea_silla","seed":828})
	var d: Dictionary = w.districts.values()[0]
	w.months = 8
	w.month = 12
	d.spec = "life"
	d.stage = 4
	d.active = true
	World.District._story(w,d)
	var person: Dictionary = w.decision.person.duplicate()
	var declined := _copy(w)
	EventSys.choose(declined,1)
	check(declined.districts[str(d.id)].get("promise","")=="declined", "one final refusal")
	var cash := w.money
	EventSys.choose(w,0)
	check(w.money==cash-60 and d.get("promised",-1)==(w.year+1)*12+2, "December to March promise")
	var saved := _copy(w)
	var street: Dictionary = saved.districts[str(d.id)]
	check(street.patron==person, "sitter preserved")
	saved.year += 1
	saved.month = 3
	saved.months += 2
	street.active = false
	World.District._story(saved,street)
	var n: int = street.log.size()
	World.District._story(saved,street)
	check(saved.money==cash-60 and street.get("promise","")=="idle" and street.log.size()==n, "one explanation for delay")
	street.active = true
	street.stage = 4
	street.bad = 0
	World.District._story(saved,street)
	World.District._story(saved,street)
	check(saved.money==cash+30 and street.get("promise","")=="paid", "one actual repayment")

func _landing() -> void:
	var w := Scenario.new_game({"setting":"korea_silla","seed":828})
	var s := {"dest":"yangzhou","cargo":{"rice":8},"id":1,"earned":0}
	var shop: Building
	for b: Building in w.buildings.values():
		if b.def_id=="market":
			shop = b
	TradeSys._come_home(w,s)
	check(w.flags.has("first_landing") and w.flags.first_landing.qty==8, "actual public landing")
	var saved := _copy(w)
	var wk := Walker.new()
	wk.dest = saved.flags.first_landing.store
	wk.cargo = {"rice":3}
	Relief.delivered(saved,wk,shop)
	check(not saved.flags.first_landing.has("shop"), "exclude prior buyers")
	wk.id = saved.next_wid
	Relief.delivered(saved,wk,shop)
	Relief.delivered(saved,wk,shop)
	check(saved.flags.first_landing.shop==shop.id and saved.chronicle.filter(func(e): return e.key=="landing.shop").size()==1, "same good and source recorded once")

func _run() -> void:
	var lang := root.get_node("Lang")
	var original: String = lang.locale
	for locale in ["ko", "en", "ja", "zh_CN", "zh_TW"]:
		lang.locale = locale
		for key in ["promise.due","rescue.offer","landing.first","landing.shop","landing.start"]:
			var line: String = lang.t(key,["828",3,4,5,6,7])
			check(line.contains("828") and not line.contains("{"), locale+" translation "+key)
	lang.locale = original
	_promise()
	_landing()
	var quake := Scenario.new_game({"setting":"korea_silla","seed":828})
	quake.disaster = {"kind":"quake","factor":1.0}
	DisasterSys.strike(quake)
	check(quake.relief.get("status")=="pending","real quake creates an offer")
	quake.decision = {"kind":"event","id":"new_seed"}
	for i in Relief.WINDOW:
		Relief.daily(quake)
	check(quake.relief.is_empty() and quake.decision.kind=="event","unopened offers expire without overwriting a letter")
	for setting in ["korea_silla","china_tang","japan_heian"]:
		var w := Scenario.new_game({"setting":setting,"seed":828})
		for i in 31:
			Relief.daily(w)
		check(w.decision.is_empty() and w.relief.is_empty(), "ordinary days")
		var homes := {}
		for b: Building in w.buildings.values():
			if b.def.is_house() and b.pop>0:
				homes[b.id] = b.pop
				b.store.erase("rice")
				b.hungry_days = 4
		Relief.after_strike(w,"quake",1,homes)
		check(w.relief.is_empty(), "minor event")
		w.decision = {"kind":"event","id":"new_seed"}
		Relief.after_strike(w,"quake",4,homes)
		Relief.daily(w)
		check(w.decision.kind=="event", "does not overwrite another question")
		w.decision = {}
		Relief.daily(w)
		check(w.decision.kind=="relief", "queued question")
		var info := EventSys.describe(w)
		var choice: Dictionary = info.choices[0]
		var declined := _copy(w)
		EventSys.choose(declined,1)
		for i in 35:
			Relief.daily(declined)
		check(declined.decision.is_empty() and declined.relief.is_empty(), "declined once")
		var poor := _copy(w)
		var private_store := _copy(w)
		for b: Building in private_store.depots:
			b.ledger.lots = {"rice":{"10":b.stored("rice")}}
		check(not EventSys.describe(private_store).choices[0].ok,"privately owned rice is unavailable")
		poor.money = 0
		check(not EventSys.describe(poor).choices[0].ok, "no borrowing")
		EventSys.choose(poor,0)
		check(poor.money == 0 and poor.relief.is_empty(), "forced choice rechecked")
		var rice := w.stock("rice")
		var cash := w.money
		EventSys.choose(w,0)
		check(w.money == cash-choice.cost and w.stock("rice") == rice-choice.need.rice, "actual costs")
		Relief.after_strike(w,"typhoon",4,homes)
		check(w.relief.status=="active" and w.relief.kind=="quake" and w.decision.is_empty(), "no duplicate appeals")
		var restored := _copy(w)
		for i in 40:
			Relief.daily(restored)
		check(restored.relief.is_empty() and restored.decision.is_empty(), "finite term")
		var delivered := 0
		for id in homes:
			delivered += restored.buildings[id].stored("rice")
		check(delivered > 0 and delivered == rice-restored.stock("rice"), "conserved rice")
	print("RELIEF: ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
