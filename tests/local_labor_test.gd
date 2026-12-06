extends SceneTree
## Local hiring, mobility, neighbourhood effects, and household accounting.
var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",label)


func _town() -> World:
	var w := World.new()
	w.init_map(64,32)
	w.terrain.fill(Terrain.GRASS)
	w.fert.fill(2)
	w.entry = Vector2i(1,10)
	for x in range(1,62):
		w.place_road(x,10,Terrain.ROAD_DIRT,true)
	return w


func _house(w: World,x: int,y: int,n: int) -> Building:
	var b := w.place("house",x,y,true,false)
	b.pop = n
	b.tier = 3
	b.store.rice = 12
	return b


func _run() -> void:
	_routes()
	_skills()
	_land()
	_accounts()
	_mobility()
	print("LOCAL LABOUR: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)


func _routes() -> void:
	var w := _town()
	var h := _house(w,4,11,4)
	var far := w.place("shop",20,9,true,false)
	var near := w.place("shop",7,9,true,false)
	var remote := w.place("shop",51,9,true,false)
	EconomySys.assign_labor(w)
	check(near.staff == 2 and far.staff == 0 and remote.staff == 0,"nearest vacancy, independent of placement order")
	check(EconomySys.commute(w,h,near)==3 and h.ledger.jobs.get(str(near.id))==2,"road distance and employment recorded")
	near.paused = true
	EconomySys.assign_labor(w)
	check(far.staff==2 and near.staff==0,"replacement work after closure")
	near.paused = false
	EconomySys.assign_labor(w)
	check(far.staff==2,"retain a valid contract despite a new vacancy")
	far.ledger.hiring = 0.5
	EconomySys.assign_labor(w)
	check(far.staff==1 and near.staff==1,"hiring cap moves surplus workers")
	w.remove_road(6,10)
	EconomySys.assign_labor(w)
	check(EconomySys.commute(w,h,near)==-1 and w.employed==0 and h.ledger.jobs.is_empty(),"disconnected workers do not teleport")
	w.place_road(6,10,Terrain.ROAD_DIRT,true)
	near.ledger.hiring = 0.0
	far.paused = true
	EconomySys.assign_labor(w)
	check(remote.staff==0 and w.employed==0,"a connected but distant job is out of reach")
	near.ledger.hiring = 1.0
	EconomySys.assign_labor(w)
	check(w.employed==2 and near.staff==2,"reopens without population growth")
	var copy := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	EconomySys.assign_labor(copy)
	check(copy.buildings[h.id].ledger.jobs==h.ledger.jobs and copy.employed==w.employed,"employment survives save and reload")
	var market := w.place("market",8,8,true,false)
	var farm := w.place("paddy",13,7,true,false)
	w.labor_priority.assign(["food","commerce"])
	EconomySys.assign_labor(w)
	check(farm.staff==2 and market.staff+near.staff==0,"player priority can move workers to farms in any season")
	var village := _town()
	var closer := _house(village,4,11,4)
	var other := _house(village,9,11,4)
	village.place("shop",5,9,true,false)
	EconomySys.assign_labor(village)
	check(EconomySys.worker_count(closer)==1 and EconomySys.worker_count(other)==1,"vacancies reach a second household before giving the first a second income")


func _skills() -> void:
	var w := _town()
	var h := _house(w,7,11,9)
	var mill := w.place("weaver",8,8,true,false)
	EconomySys.assign_labor(w)
	var before := EconomySys.productivity(mill)
	h.svc = {"edu":70,"health":70}
	EconomySys.assign_labor(w)
	check(EconomySys.productivity(mill)>before,"health and education improve effective work")
	check(mill.staff==4 and w.employed==4,"efficiency does not create extra wage recipients")
	check(HousingSys.met(w,h,"health") and HousingSys.met(w,h,"edu"),"service visits count toward housing needs")


func _land() -> void:
	var w := _town()
	var m := w.place("market",3,8,true,false)
	var close := _house(w,3,11,6)
	var middle := _house(w,9,11,6)
	var distant := _house(w,24,11,6)
	w.recompute_layout()
	check(m.def.des < 0 and HousingSys.land_value(w,close)<HousingSys.land_value(w,middle),"adjacent market noise")
	check(HousingSys.market_distance(w,middle)==6 and HousingSys.land_value(w,middle)>HousingSys.land_value(w,distant),"convenient versus lengthy market walk")
	w.remove_road(7,10)
	w.recompute_layout()
	check(HousingSys.market_distance(w,middle)==-1,"market access respects a broken road")
	check(BuildingDB.get_def("weaver").des<0 and BuildingDB.get_def("dock").des<0,"workshop and dock nuisances")


func _accounts() -> void:
	var w := _town()
	var group: Array[Building] = []
	var shop := w.place("weaver",7,8,true,false)
	for y in [11,12]:
		for x in [7,8]:
			var h := _house(w,x,y,6)
			h.ledger = {"cash":8.75,"income":3.5,"tax":0.75,"spent":2.0,"last_income":9.5,"last_tax":1.75,"last_spent":0.25,"jobs":{str(shop.id):1}}
			group.append(h)
	w.pop = 24
	var market := w.place("market",10,8,true,false)
	var trip := Walker.new()
	trip.kind = Walker.Kind.SHOPPER
	trip.state = Walker.State.BACK
	trip.home = group[0].id
	trip.dest = market.id
	trip.good = "rice"
	trip.amount = 3
	w.add_walker(trip)
	group[0].ledger.shopping = trip.id
	HousingSys._merge(w,group)
	var m := w.building_at(7,11)
	check(trip.dead and market.stored("rice")==3 and not m.ledger.has("shopping"),"unused shopping reservations returned when a house is replaced")
	check(m.ledger.cash==35.0 and m.ledger.jobs[str(shop.id)]==4,"merged household balances and jobs")
	m.store.rice = 11
	m.ledger.cash = 35.03
	m.ledger.jobs = {"1":1,"2":1,"3":1,"4":1}
	HousingSys._split(w,m)
	var totals := {}
	var jobs := 0
	var rice := 0
	for h: Building in w.buildings.values():
		if not h.def.is_house():
			continue
		for key in ["cash","income","tax","spent","last_income","last_tax","last_spent"]:
			totals[key] = totals.get(key,0.0) + h.ledger[key]
		jobs += EconomySys.worker_count(h)
		check(EconomySys.worker_count(h)==1,"separate employers are shared among the new households")
		rice += h.stored("rice")
	check(is_equal_approx(totals.cash,35.03) and totals.income==14.0 and totals.tax==3.0 and totals.spent==8.0,"split current balances")
	check(totals.last_income==38.0 and totals.last_tax==7.0 and totals.last_spent==1.0,"split prior-month balances")
	check(jobs==4 and rice==11,"no lost employment or food from integer rounding")


func _mobility() -> void:
	var w := _town()
	w.sentiment = 60
	w.month = 7
	var remote := _house(w,52,11,0)
	var near := _house(w,10,11,0)
	var market := w.place("market",6,8,true,false)
	for i in 6:
		PopulationSys._immigration(w)
		check(near.incoming > 0 and remote.incoming==0,"newcomers prefer a reachable market and vacancy")
		for wk in w.walkers:
			WalkerSys.kill(w,wk)
		w.walkers.clear()
	w.remove_building(market)
	w.remove_building(near)
	PopulationSys._immigration(w)
	check(remote.incoming>0,"an empty village can still attract its first family")
	var city := _town()
	var h := _house(city,5,11,5)
	var job := city.place("shop",12,9,true,false)
	EconomySys.assign_labor(city)
	PopulationSys._strollers(city)
	var commuters := 0
	for wk in city.walkers:
		if wk.kind==Walker.Kind.STROLLER and wk.home==h.id and wk.dest==job.id:
			commuters += 1
			check(wk.path.front()==h.access and wk.path.back()==job.access,"commuter uses the contracted employer's road")
			for i in 110:
				WalkerSys.tick(city)
			check(wk.dead and Vector2i(wk.x,wk.y)==job.access,"commuter reaches the job")
	check(commuters==1,"a single representative commute per home")
