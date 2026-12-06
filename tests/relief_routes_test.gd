extends SceneTree
## godot --headless --path . -s res://tests/relief_routes_test.gd
const Relief = preload("res://src/sim/relief_sys.gd")
var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		printerr("FAIL ",note)
		failures += 1


func copy(w: World) -> World:
	return World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))


func run_case(id: String) -> void:
	var w := Scenario.new_game({"setting":id,"seed":828})
	var victims := {}
	var bystander := -1
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.pop>0:
			b.store.erase("rice")
			if bystander<0:
				bystander = b.id
			else:
				victims[b.id] = b.pop
	Relief.after_strike(w,"quake",4,victims)
	Relief.daily(w)
	var choices: Array = EventSys.describe(w).choices
	check(choices.size()==3,id+" third option")
	if choices.size()!=3:
		return
	check(EventSys.default_choice(w)==1,id+" unattended decline")
	var c: Dictionary = choices[2]
	check(c.ok,id+" available")
	if not c.ok: return
	var china := id=="china_tang"
	var isolated := copy(w)
	for b in isolated.depots:
		b.ledger.lots = {"rice":{"100":b.stored("rice")}}
	check(EventSys.describe(isolated).choices[2].ok!=china,id+" public grain required only in China")
	var broke := copy(w)
	broke.money = 0
	check(EventSys.describe(broke).choices[2].ok==china,id+" cash required only for procurement")
	check(EventSys.default_choice(isolated if china else broke)==1,id+" decline when unavailable")
	if not china:
		EventSys.choose(broke,2)
		check(broke.relief.is_empty() and CivicSys._jobs(broke).is_empty(),id+" recheck money")
	var stock := w.stock("rice")
	var cash := w.money
	var homes: Array = w.relief.homes.duplicate()
	EventSys.choose(w,2)
	check(w.decision.is_empty() and CivicSys._jobs(w).size()==1,id+" single order")
	if CivicSys._jobs(w).is_empty(): return
	var job: Dictionary = CivicSys._jobs(w)[0]
	check(job.a==(1 if china else 0),id+" native order")
	check(not CivicSys.cancel(w,job.target),id+" no double refund")
	var days := int(job.days)
	var qty := int(job.rice)
	var portion := int(w.relief.portion)
	check(w.money==cash-c.cost and w.stock("rice")==stock-int(c.need.get("rice",0)),id+" actual costs")
	check(days>0 and days<=Relief.WINDOW,id+" deadline")
	var delayed := copy(w)
	var last_day := copy(w)
	last_day.civic.jobs[0].days = Relief.WINDOW
	for i in Relief.WINDOW:
		Relief.daily(last_day)
		CivicSys.daily(last_day)
	check(last_day.relief.is_empty() and last_day.buildings[homes[0]].stored("rice")==portion,id+" deadline inclusive")
	delayed.civic.jobs[0].days = 18
	for i in 19:
		Relief.daily(delayed)
		CivicSys.daily(delayed)
	check(delayed.relief.is_empty() and delayed.buildings[homes[0]].stored("rice")==0,id+" late shipment to normal storage")
	w = copy(w)
	w.buildings[homes[-1]].pop = 0
	Relief.after_strike(w,"fire",9,victims)
	for i in days-1:
		Relief.daily(w)
		CivicSys.daily(w)
	check(w.buildings[homes[0]].stored("rice")==0 and w.relief.kind=="quake",id+" no early grants or duplicates")
	for i in 25:
		Relief.daily(w)
		CivicSys.daily(w)
	check(w.relief.is_empty() and CivicSys._jobs(w).is_empty(),id+" finite")
	check(w.buildings[bystander].stored("rice")==0 and w.buildings[homes[-1]].stored("rice")==0,id+" only surviving victims")
	var sent := 0
	for i in homes.size()-1:
		var amount: int = w.buildings[homes[i]].stored("rice")
		check(amount==portion,id+" actual delivery")
		sent += amount
	check(w.stock("rice")+sent==stock-int(c.need.get("rice",0))+qty,id+" conserved")
	check(w.chronicle.filter(func(e): return e.key=="rescue.done").size()==1,id+" completion once")


func _run() -> void:
	var lang := root.get_node("Lang")
	for locale in ["ko","en","ja","zh_CN","zh_TW"]:
		lang.locale = locale
		var keys := ["relief.late","relief.transit","relief.booked"]
		for nation in ["korea","china","japan"]:
			for prefix in ["relief.order.","relief.closed.","relief.route."]:
				keys.append(prefix+nation)
		for key: String in keys:
			var line: String = lang.t(key,[2,3,4,5,6])
			check(line!=key and not line.contains("{"),locale+" "+key)
	for setting in ["korea_silla","china_tang","japan_heian"]:
		run_case(setting)
	print("Relief routes: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
