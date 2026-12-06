extends SceneTree
## godot --headless --path . -s res://tests/festival_night_test.gd
## To inspect real frames, omit --headless and append -- out=<directory>.
var _failures := 0
var _checks := 0
var _out := ""
var _main
var _music
var _completed := false

func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out=") and arg.length()>4:
			_out = ProjectSettings.globalize_path(arg.trim_prefix("out="))
	var temp := OS.get_environment("TEMP")
	if temp.is_empty():
		temp = OS.get_cache_dir()
	var base := temp.path_join("naru-lanterns-%d"%OS.get_process_id())
	Settings.PATH = base.path_join("settings.cfg")
	Profile.PATH = base.path_join("profile.cfg")
	SaveStore.DIR = base.path_join("saves")+"/"
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		printerr("FAIL ",label)
		_failures += 1


func _town() -> World:
	var w := World.new()
	w.init_map(56,48)
	w.setting_id = "korea_silla"
	w.city_name = "청해진"
	w.start = Vector2i(21,18)
	w.entry = Vector2i(1,19)
	w.terrain.fill(Terrain.GRASS)
	for y in range(20,w.h):
		for x in w.w:
			w.terrain[w.idx(x,y)] = Terrain.SHALLOW if y < 23 else Terrain.DEEP
	for x in range(1,36):
		w.place_road(x,19,Terrain.ROAD_DIRT,true)
	for x in range(14,32):
		w.place_road(x,15,Terrain.ROAD_DIRT,true)
	for y in range(15,20):
		w.place_road(22,y,Terrain.ROAD_DIRT,true)
	w.place("market",20,17,true,false)
	w.place("dock",22,20,true,false)
	w.place("plaza",23,16,true,false)
	w.place("foodstore",17,17,true,false)
	w.place("office",19,12,true,false)
	for x in range(15,31):
		if x<19 or x>21:
			var h := w.place("house",x,14,true,false)
			h.tier = 1+x%3
			h.pop = 4
	for x in range(26,31):
		var h := w.place("house",x,18,true,false)
		h.tier = 3
		h.pop = 6
	w.recompute_layout()
	EconomySys.assign_labor(w)
	World.District.refresh(w)
	return w


func _run() -> void:
	if not _out.is_empty() and (DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(_out)!=OK):
		quit(2)
		return
	root.size = Vector2i(1280,720)
	Settings.autosave_months = 0
	Settings.fullscreen = false
	root.get_node("Lang").locale = "ko"
	_music = root.get_node("Music")
	# Assert mixer targets without queuing samples in the Dummy driver.
	_music.set_process(false)
	root.get_node("Sfx").events.clear()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	await _exercise()
	_check(_completed,"test reached the end")
	_main.queue_free()
	await process_frame
	_music.stop()
	_music.set_process(false)
	for voice in root.get_node("Sfx").get_children()+_music.get_children():
		if voice is AudioStreamPlayer:
			voice.stop()
	await create_timer(0.15).timeout
	print("Festival night: %d checks, %d failures"%[_checks,_failures])
	quit(1 if _failures else 0)


func _capture(label: String) -> void:
	if _out.is_empty():
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_out.path_join(label+".png"))==OK,label+" capture")


func _exercise() -> void:
	var w := _town()
	_main.start_world(w)
	var game = _main.game
	game.set_speed_index(0)
	game.cam.set_zoom_index(3)
	game.cam.focus_tile(w.start)
	await process_frame
	var v = game.map
	var night = v.get("festival")
	_check(night != null,"festival renderer attached")
	if night == null:
		return
	v.set_process(false)
	v._process(0.1)
	_check(not night.active and night.amount==0.0,"ordinary day")
	_check(not v.harbor.lanes.is_empty() and v.harbor.lanes[0].sprite.has_node("Wake"),"harbor wake")
	_check(not w.hold_festival() and not night.active,"failed festival remains daylight")
	await _capture("01_day")
	var m := w.building_at(20,17)
	game.cam.focus_tile(Vector2i(m.x,m.y))
	_main._soundscape()
	var near_market := float(_music._amb_request.get("market",0.0))
	var near_sea := float(_music._amb_request.get("sea",0.0))
	m.ledger.today_sales = 120.0
	_main._soundscape()
	_check(float(_music._amb_request.get("market",0.0))>near_market,"more customers at trading stalls")
	m.ledger.erase("today_sales")
	game.cam.set_zoom_index(0)
	_main._soundscape()
	_check(float(_music._amb_request.get("market",0.0))<near_market,"quieter when zoomed out")
	game.cam.set_zoom_index(3)
	game.cam.focus_tile(Vector2i(6,5))
	_main._soundscape()
	_check(near_market > float(_music._amb_request.get("market",0.0)),"market follows camera")
	_check(near_sea > float(_music._amb_request.get("sea",0.0)),"shore follows camera")
	game.cam.focus_tile(Vector2i(m.x,m.y))
	m.paused = true
	_main._soundscape()
	_check(float(_music._amb_request.get("market",0.0))<near_market,"inactive stall quieter")
	m.paused = false
	game.cam.focus_tile(w.start)
	w.building_at(17,17).store.rice = 200
	var before := w.rng.state
	_check(w.hold_festival(),"successful festival")
	v._process(2.2)
	_check(night.active and night.amount>0.9,"festival reaches full light on real time")
	_main._soundscape()
	_check(_music._mood=="festive" and float(_music._amb_request.get("market",0.0))>near_market,"festival sound")
	_check(v.street._fronts[m.id].stall.festival,"market joins celebration")
	await _capture("02_lanterns")
	game.select_building(w.building_at(23,16))
	_check(game._night_skip != null and game._night_skip.visible,"skip available with plaza selected")
	await _capture("02_plaza")
	game.clear_selection()
	var copy := World.from_dict(bytes_to_var(var_to_bytes(w.to_dict())))
	var elapsed: float = night.elapsed
	w.post("good","notice.festival")
	_check(night.elapsed == elapsed,"duplicate notice ignored")
	w.tick += 300
	v._process(0.5)
	_check(night.active and night.elapsed < elapsed + 0.6,"high speed cannot consume the sequence")
	game.tools.set_road(Terrain.ROAD_DIRT)
	v._process(0.05)
	_check(night.amount == 0,"construction remains readable")
	await _capture("03_build")
	game.cam.focus_tile(Vector2i(18,19))
	w.sandbox = true
	game.tools.hover = Vector2i(15,17)
	game.tools.set_build("market")
	game.hud._close_sub()
	_check(game.hud._hint_label.text.contains("청록"),"market legend")
	var preview = v.get("market_preview")
	_check(preview != null and preview.visible,"market preview")
	if preview == null:
		return
	_check(preview.noise.get(Vector2i(14,17))==1 and preview.noise.get(Vector2i(13,17))==2,"two noise bands")
	_check(preview.steps.get(Vector2i(23,19))==8 and not preview.steps.has(Vector2i(24,19)),"eight road steps")
	_check(not preview.steps.has(Vector2i(15,15)),"no crossing gaps")
	await _capture("04_market")
	w.remove_road(17,19)
	v._process(0.01)
	_check(not preview.steps.has(Vector2i(18,19)),"preview follows road removal")
	w.place_road(17,19,Terrain.ROAD_DIRT,true)
	w.sandbox = false
	game.tools.set_select()
	_check(not preview.visible,"preview hidden after tool switch")
	v.set_overlay("water")
	v._process(0.05)
	_check(night.amount == 0,"overlay remains readable")
	v.set_overlay("none")
	v._process(0.2)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	game._key(esc)
	v._process(0.01)
	_main._soundscape()
	_check(not night.active and night.amount==0.0 and _music._mood!="festive","skip ends night and music")
	_check(not v.street._fronts[m.id].stall.festival,"skip removes festival street decorations")
	_check(w.rng.state==before,"effects use no simulation RNG")
	_main.start_world(copy)
	game = _main.game
	game.set_speed_index(0)
	v = game.map
	v.set_process(false)
	v._process(0.2)
	_check(not v.festival.active and _music._mood!="festive" and not v.street._fronts[m.id].stall.festival,"reload does not replay")
	copy.festival_cd = 0
	_check(copy.hold_festival(),"a later festival starts normally")
	v._process(2.2)
	_check(v.festival.active,"next festival visible")
	game._night_skip.pressed.emit()
	_check(not v.festival.active,"skip button")
	copy.festival_cd = 0
	copy.building_at(17,17).store.rice = 200
	_check(copy.hold_festival(),"subsequent festival")
	v._process(30.0)
	_check(not v.festival.active and v.festival.amount == 0.0,"day returns automatically")
	_completed = true
