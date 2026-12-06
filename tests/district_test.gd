extends SceneTree

const D = preload("res://src/sim/district_sys.gd")
var checks := 0
var failures := 0

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		printerr("FAIL ", label)

func _init() -> void:
	run.call_deferred()

static func village() -> World:
	var w := World.new()
	w.init_map(48,32)
	w.terrain.fill(Terrain.GRASS)
	w.setting_id = "korea_silla"
	w.entry = Vector2i(1,10)
	for x in range(1,42):
		w.place_road(x,10,Terrain.ROAD_DIRT,true)
	var market := w.place("market",8,8,true,false)
	market.staff = 4
	for i in 14:
		var h := w.place("house",3+i,11,true,false)
		h.pop = 9
		h.tier = 3
		h.store.rice = 30
		h.svc = {"market":30,"health":30,"safety":30,"goods":30,"culture":30,"edu":30}
	w.recompute_layout()
	w.water_cov.fill(1)
	w.money = 1000
	return w

func run() -> void:
	var w := village()
	var m: Building = w.buildings[1]
	var d := D.inspect(w,1)
	check(d.plots == 14 and d.pop == 126 and d.food == 100,"catchment")
	check(not D.choose(w,1,"life"),"no instant unlock")
	D.monthly(w)
	D.monthly(w)
	check(D.choose(w,1,"life"),"two months")
	check(D.rename(w,1,"달우물 장터"),"rename")
	for i in 6:
		D.monthly(w)
		FinanceSys.monthly(w)
	d = D.inspect(w,1)
	check(d.stage == 5 and d.upkeep == 12 and d.income == 0,"a landmark cannot mint income without paid employment")
	w.tax_rate = 15
	EconomySys.assign_labor(w)
	for day in 30:
		preload("res://src/sim/household.gd").daily(w)
	D.monthly(w)
	FinanceSys.monthly(w)
	d = D.inspect(w,1)
	check(d.income > 0 and d.income == int(w.last_ledger.get("tax",0)), "district reports actual wages taxed once")
	check(D.service_days(w,1,2,"market") == 108,"local service")
	check(absf(float(d.get("tax_carry",0))) > 0.0001, "fractional district receipts survive month close")
	var save := w.to_dict()
	var copy := World.from_dict(bytes_to_var(var_to_bytes(save)))
	check(D.inspect(copy,1).name == "달우물 장터" and copy.districts["1"].stage == 5,"round trip")
	save.erase("districts")
	save.erase("district_grace")
	var old := World.from_dict(save)
	check(old.district_grace == 3 and old.districts.size()==1,"migration")
	m.paused = true
	D.monthly(w)
	check(w.districts["1"].bad == 1,"warning")
	D.monthly(w)
	check(D.service_days(w,1,2,"market")==90 and w.districts["1"].upkeep==12,"suspension")
	m.paused = false
	D.monthly(w)
	check(w.districts["1"].bad==0,"recovery")
	m.paused = true
	for i in 3:
		D.monthly(w)
	check(w.districts["1"].spec=="","loss")
	w.remove_building(m)
	check(w.districts.is_empty() and w.buildings[2].stored_food()==30,"demolition")
	w = village()
	var second := w.place("market",16,8,true,false)
	second.staff = 2
	D.refresh(w)
	check(w.district_owner[w.building_at(12,11).id]==1,"road tie by id")
	check(w.district_owner[w.building_at(15,11).id]==second.id,"nearest")
	w.remove_road(14,10)
	w.remove_building(second)
	D.refresh(w)
	check(not w.district_owner.has(w.building_at(16,11).id),"road cut")
	w = village()
	for y in [8,9]:
		for x in [20,21]:
			w.terrain[y*w.w+x] = Terrain.SHALLOW
	var dock := w.place("dock",20,8,true,false)
	dock.staff = 2
	D.monthly(w)
	D.monthly(w)
	check(not D.can_choose(w,1,"port"),"port needs actual landing")
	check(D.arrival(w,0,0)==0 and D.choose(w,1,"port"),"supply opens port")
	for i in 6:
		check(D.arrival(w,1,100)==10,"single export bonus")
		D.monthly(w)
	check(D.arrival(w,1,100)==15 and w.districts["1"].upkeep==20,"six exports landmark")
	var coins := w.money
	check(D.choose(w,1,"life") and w.money==coins-100,"rebuild cost")
	D.monthly(w)
	check(w.districts["1"].build==1 and D.arrival(w,1,100)==0,"under construction")
	D.monthly(w)
	check(w.districts["1"].spec=="life","reopened")
	w.months = 12
	D.monthly(w)
	check(w.decision.get("kind","")=="district","resident petition")
	var who: Dictionary = w.decision.get("person",{})
	var info := EventSys.describe(w)
	check(info.get("choices",[]).size()==2 and who.has("portrait_slot"),"resident portrait and alternatives")
	var before := w.money
	EventSys.choose(w,0)
	check(w.money==before-60,"fund community request")
	var story := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	story.water_cov.fill(1)
	story.months += 3
	D.monthly(story)
	check(story.money==before+30,"resident invests on return")
	D.monthly(story)
	check(story.money==before+30,"no repeated reward")
	D.arrival(w,0,0)
	for setting in SettingDB.DATA:
		w.setting_id = setting.id
		var reductions := 0
		for spec in D.options(w):
			if D.monthly_fee(w,spec)<D.fee(spec):
				reductions += 1
			check(D._meets(w.districts["1"],spec),w.setting_id+" "+spec)
		check(reductions==(0 if w.setting_id=="korea_silla" else 1),"local specialty "+w.setting_id)
	w = village()
	var g: Array[Building] = []
	for x in [3,4]:
		g.append(w.building_at(x,11))
		var upper := w.place("house",x,12,true,false)
		upper.pop = 9
		upper.tier = 3
		g.append(upper)
	D.refresh(w)
	var plots_before: int = w.districts["1"].plots
	HousingSys._merge(w,g)
	D.refresh(w)
	check(w.districts["1"].plots==plots_before and w.districts["1"].homes.size()==13,"four lots counted after merge")
	HousingSys._split(w,w.building_at(3,11))
	D.refresh(w)
	check(w.districts["1"].plots==plots_before,"split retains lot count")
	var edge := w.place("house",26,11,true,false)
	edge.pop = 2
	var outside := w.place("house",27,11,true,false)
	outside.pop = 2
	D.refresh(w)
	check(w.district_owner.has(edge.id) and not w.district_owner.has(outside.id),"18 step inclusive boundary")
	w = village()
	for b: Building in w.buildings.values():
		b.svc.clear()
	D.monthly(w)
	check(w.districts["1"].food==0 and w.districts["1"].stage==2,"inventory alone is not delivery")
	w = village()
	for y in [8,9]:
		for x in [20,21]:
			w.terrain[y*w.w+x] = Terrain.SHALLOW
	w.place("dock",20,8,true,false).staff = 2
	var rival := w.place("market",17,8,true,false)
	rival.staff = 2
	D.refresh(w)
	for street: Dictionary in w.districts.values():
		street.spec = "port"
		street.stage = 4
	check(D.arrival(w,1,100)==10 and w.districts["1"].earned+w.districts[str(rival.id)].earned==10,"overlapping ports pay once")
	check(D.arrival(w,1,100)==10 and w.districts["1"].earned==10,"second order shared")
	print("Districts: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
