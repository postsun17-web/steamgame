extends SceneTree
## godot --headless --path . -s res://tests/house_life_test.gd
const Home = preload("res://src/sim/household.gd")
const Life = preload("res://src/sim/house_life.gd")
var failures := 0
var checks := 0
var journals := 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _redevelopment(w: World) -> void:
	var group: Array[Building] = []
	for y in [11,12]:
		for x in [4,5]:
			var h := w.place("house",x,y,true,false)
			h.tier = 3
			h.pop = 6
			Life.upgraded(w,h)
			group.append(h)
	HousingSys._merge(w,group)
	var manor := w.building_at(4,11)
	check(Life.entries(manor).size()==2,"one first per tier after merger")
	HousingSys._split(w,manor)
	for y in [11,12]:
		for x in [4,5]:
			var h := w.building_at(x,y)
			Life.upgraded(w,h)
			check(Life.entries(h).size()==2,"no duplicate promotion after split")


func _journal(w: World, locale: String) -> void:
	var ui = load("res://src/ui/ui.gd")
	ui.reset_theme()
	root.theme = ui.build_theme()
	var journal = load("res://src/ui/journal.gd").new(w)
	root.add_child(journal)
	journal.display("history")
	await process_frame
	await process_frame
	var featured = journal.find_child("HouseholdNews",true,false)
	check(featured!=null and featured.visible,locale+" news visible")
	check(journal.search_rows.size()==w.chronicle.size(),locale+" no duplicate entries")
	check(journal.frame.size.y<=720 and journal.frame.size.x<=1280,locale+" fits")
	journal._filter("life-not-found-777777")
	check(not featured.visible and journal.no_matches.visible,locale+" no results")
	journal._filter(root.get_node("Lang").t("life.news"))
	check(featured.visible and journal.scroll.visible,locale+" searchable news")
	journal._filter("")
	check(featured.visible and journal.scroll.scroll_vertical==0,locale+" reset")
	journal.queue_free()
	await process_frame
	journals += 1


func _run() -> void:
	root.size = Vector2i(1280,720)
	root.get_node("Sfx").events.clear()
	var w := World.new()
	w.init_map(24,24)
	w.terrain.fill(Terrain.GRASS)
	for x in range(1,22):
		w.place_road(x,10,Terrain.ROAD_DIRT,true)
	var h := w.place("house",5,9,true,false)
	h.pop = 4
	h.tier = 1
	w.place("well",6,9,true,false)
	var mill := w.place("weaver",9,8,true,false)
	mill.staff = 1
	h.ledger.jobs = {str(mill.id):1}
	Home.open(mill)
	mill.ledger.cash = 0.0
	Home.daily(w)
	check(Life.entries(h).is_empty(),"an unfunded post is not a paid job")
	mill.ledger.cash = 100.0
	for i in 4:
		Home.daily(w)
	check(Life.entries(h).size()==1 and Life.entries(h)[0].key=="life.wage","one real first wage")
	w.recompute_layout()
	h.store.rice = 30
	HousingSys._evolve(w,h)
	check(h.tier==2 and Life.entries(h)[0].key=="life.up","real house upgrade")
	h.hungry_days = 7
	for i in 36:
		HousingSys.daily(w)
	check(h.hungry_days==0 and Life.entries(h)[0].key=="life.recovered","recovers by eating")
	var original := Life.entries(h,10)
	var city := Life.highlights(w,20)
	check(city.size()==3 and w.chronicle.size()==3,"three city firsts")
	check(Life.entries(h,1).size()==1 and Life.highlights(w,1).size()==1,"limit")
	check(w.decision.is_empty(),"no automatic question")
	var copy := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	var saved: Building = copy.buildings[h.id]
	check(Life.entries(saved,10)==original and Life.highlights(copy,20)==city,"restore dates and sources")
	saved.hungry_days = 8
	saved.store.rice = 90
	for i in 36:
		HousingSys.daily(copy)
	check(Life.highlights(copy,20)==city and Life.entries(saved,10)==original,"no repeated recovery")
	_redevelopment(copy)
	var legacy := w.to_dict().duplicate(true)
	legacy.erase("life_milestones")
	legacy.chronicle.clear()
	for row: Dictionary in legacy.buildings:
		row.ledger.erase("life")
		row.ledger.erase("life_seen")
	var old := World.from_dict(legacy)
	Home.daily(old)
	check(Life.entries(old.buildings[h.id]).is_empty() and old.chronicle.is_empty(),"old accounts do not invent a first wage")
	for i in 601:
		copy.log_chronicle("chron.festival")
	check(copy.chronicle.size()==600 and Life.highlights(copy,20).size()==5,"highlights outlive rolling chronicle")
	var town := Scenario.new_game({"setting":"korea_silla","seed":4242,"city":"청해진"})
	for i in 30*Balance.TICKS_PER_DAY:
		town.step()
	check(town.chronicle.any(func(e):return e.key=="life.city.shop"),"shop purchase on actual return")
	check(town.chronicle.any(func(e):return e.key=="life.city.wage"),"a real worker was paid")
	check(Life.highlights(town,20).size()<=8,"bounded city history")
	town.log_chronicle("chron.festival")
	var lang := root.get_node("Lang")
	for locale in ["ko","en","ja","zh_CN","zh_TW"]:
		lang.locale = locale
		await _journal(town,locale)
		for row in original+city+Life.highlights(town,20):
			var line: String = lang.t(row.key,row.args)
			check(not line.contains("{") and not line.contains("@p:") and line!=row.key,locale+" "+row.key)
	check(journals==5,"all five journal panels completed")
	print("HOUSE LIFE ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
