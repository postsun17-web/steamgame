extends SceneTree
## PowerShell: godot --headless --path . --log-file "$env:TEMP/naru-streets.log" -s res://tests/street_life_test.gd
## Standalone, in-memory map. No Game, autosave, settings edits or screenshot files.
const District := preload("res://src/sim/district_sys.gd")
const ROAD_Y := 10
const CUT_X := 13
const STYLES := {
	"korea":["life","port","inn","ship"],
	"china":["office","bazaar","school","office"],
	"japan":["craft","merchant","pottery","craft"],
}
var _checks := 0
var _failed := 0
var _setting := ""
var _completed := 0


func _init() -> void:
	# MapView refers to the Assets autoload, available after SceneTree initialization.
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL ",_setting," / ",label)


func _run() -> void:
	var map_script := load("res://src/view/map_view.gd") as Script
	if map_script == null or not map_script.can_instantiate():
		quit(1)
		return
	for setting in SettingDB.ids():
		_setting = setting
		root.get_node("Assets").use_style(SettingDB.style_of(setting))
		var view = map_script.new()
		root.add_child(view)
		# Step explicitly so that an OS mouse position or a varying frame rate
		# cannot change the selected building during these checks.
		view.set_process(false)
		_case(view)
		view.queue_free()
		await process_frame
	_check(_completed == 12,"all 12 periods ran to completion")
	print("Street life: %d checks, %d failures" % [_checks,_failed])
	quit(1 if _failed else 0)


## A single east-west street. Cutting one tile leaves three homes on each side,
## the market to the west and the only berth to the east.
func _town() -> World:
	var w := World.new()
	w.setting_id = _setting
	w.init_map(32,20)
	w.terrain.fill(Terrain.GRASS)
	w.entry = Vector2i(1,ROAD_Y)
	for x in range(1,27):
		w.place_road(x,ROAD_Y,Terrain.ROAD_DIRT,true)
	var market := w.place("market",6,8,true,false)
	market.staff = market.def.workers
	for x in [3,4,8,16,18,19]:
		var h := w.place("house",x,ROAD_Y+1,true,false)
		h.tier = 2
		h.pop = 5
	for x in [21,22]:
		for y in [8,9]:
			w.terrain[w.idx(x,y)] = Terrain.SHALLOW
	var dock := w.place("dock",21,8,true,false)
	dock.staff = dock.def.workers
	w.recompute_layout()
	District.refresh(w)
	return w


func _case(view) -> void:
	var w := _town()
	var m := w.building_at(6,8)
	var home := w.building_at(3,ROAD_Y+1)
	var far_home := w.building_at(19,ROAD_Y+1)
	var dock := w.building_at(21,8)
	var d: Dictionary = w.districts[str(m.id)]
	d.stage = 5
	d.spec = STYLES[SettingDB.nation_of(_setting)][SettingDB.era_of(_setting)]
	d.last_arrival = w.day
	var rng_before := w.rng.state
	view.bind(w)
	var street = view.street
	var stall = street._fronts[m.id].stall
	var frame := func() -> void:
		street.animate(w,view.sorted,0.0,Color.WHITE,true)
		street.focus(w,home)
	frame.call()
	_check(stall.nation == SettingDB.nation_of(_setting) and stall.era == SettingDB.era_of(_setting),"regional appearance")
	_check(stall.spec == d.spec and stall.stage == 5,"specialty")
	_check(street._focus_id == m.id and street._rings.size() == 8,"home, market and pier catchment")
	_check(street._links.has(Iso.centre(CUT_X,ROAD_Y)) and not street._curbs.is_empty(),"road and lamps")
	_check(street._travellers.any(func(t): return t.cargo),"arrival porter")
	var original_homes: Array = d.homes
	var original_actor = street._travellers[0].sprite
	var original_position: Vector2 = original_actor.position
	frame.call()
	_check(is_same(original_homes,d.homes) and original_actor == street._travellers[0].sprite,"no cache or actor rebuild while idle")
	_check(original_actor.position == original_position,"travellers pause with the simulation")
	# No step or day change between any of these player edits.
	w.remove_road(CUT_X,ROAD_Y)
	frame.call()
	_check(not w.district_dirty and not w.district_owner.has(far_home.id),"paused road cut updates ownership")
	_check(street._rings.size() == 4 and not street._links.has(Iso.centre(CUT_X,ROAD_Y)),"cut removes remote marks")
	_check(not street._travellers.any(func(t): return t.cargo),"cut removes porter")
	w.place_road(CUT_X,ROAD_Y,Terrain.ROAD_DIRT,true)
	frame.call()
	_check(street._rings.size() == 8 and w.district_owner.get(far_home.id) == m.id,"paused repair restores links")
	dock.paused = true
	w.building_changed.emit(dock)
	frame.call()
	_check(street._rings.size() == 7 and d.dock < 0,"inactive dock")
	dock.paused = false
	frame.call()
	_check(d.dock == dock.id and street._rings.size() == 8,"dock reopened")
	m.paused = true
	w.building_changed.emit(m)
	frame.call()
	_check(stall.dormant and street._curbs.is_empty() and street._links.is_empty(),"market closed")
	m.paused = false
	frame.call()
	_check(not stall.dormant and not street._curbs.is_empty(),"market reopens")
	m.staff = 0 # assign_labor does not emit building_changed
	frame.call()
	_check(stall.dormant and street._travellers.is_empty() and street._rings.size() == 1,"unstaffed market")
	m.staff = m.def.workers
	frame.call()
	_check(not stall.dormant and street._rings.size() == 8 and w.tick == 0,"staff restored during pause")
	m.closed = true
	frame.call()
	_check(stall.dormant and street._links.is_empty(),"closed by lack of supplies")
	m.closed = false
	frame.call()
	_check(not stall.dormant and not street._links.is_empty(),"supplies restored")
	var porter = street._travellers[0].sprite
	var start: Vector2 = porter.position
	w.tick += 3
	frame.call()
	_check(porter.position != start,"porter moves after resuming")
	street.celebrate(true,0.0)
	frame.call()
	_check(stall.festival and street._curbs.size() > 4,"festival decorations")
	home.tier += 1
	w.building_changed.emit(home)
	_check(street._rises.has(home.id),"upgrade")
	street.animate(w,view.sorted,0.0,Color.WHITE,false)
	_check(not street.visible and not street._curbs[0].visible and stall.self_modulate.a == 0,"overlay hides street art")
	w.tick += 15*Balance.TICKS_PER_DAY
	w.day += 15
	street.celebrate(false,0.0)
	frame.call()
	_check(street.visible and street._rises.is_empty() and not stall.festival and not stall.arrival,"effects expire")
	for level in range(1,6):
		d.stage = level
		w.post("good","district.log.grow")
		frame.call()
		_check(stall.stage == level and street._curbs.size() == level-1,"stage %d" % level)
	d.bad = 2
	w.post("bad","district.log.stop")
	frame.call()
	_check(stall.dormant and street._travellers.is_empty() and street._curbs.is_empty() and street._links.is_empty(),"suspension")
	_check(w.rng.state == rng_before and w.walkers.is_empty(),"no RNG or simulated walkers")
	w.remove_building(m)
	frame.call()
	_check(street._rings.is_empty() and street._fronts.is_empty(),"demolition")
	_completed += 1
