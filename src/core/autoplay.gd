class_name Autoplay
extends Node
## Developer harness: plays a scripted scenario and saves screenshots, so the game's
## look can be checked from the command line.
##   godot --path . -- --autoplay=<scenario> --shots=<folder>

var main: Node
var scenario: String = ""
var out_dir: String = ""


static func from_args(m: Node) -> Autoplay:
	var name_arg := ""
	var dir_arg := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay="):
			name_arg = a.trim_prefix("--autoplay=")
		elif a.begins_with("--shots="):
			dir_arg = a.trim_prefix("--shots=")
	if name_arg == "":
		return null
	var ap := Autoplay.new()
	ap.main = m
	ap.scenario = name_arg
	ap.out_dir = dir_arg if dir_arg != "" else OS.get_user_data_dir()
	return ap


func _ready() -> void:
	# Keep test runs away from the player's real saves.
	SaveStore.DIR = "user://autoplay_saves/"
	Settings.PATH = "user://autoplay_settings.cfg"
	Profile.PATH = "user://autoplay_profile.cfg"
	Profile.load_file()
	Profile.missions = {}
	Profile.achievements = {}
	Profile.save_file()
	for e in SaveStore.list():
		SaveStore.delete(e["slot"])
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(file: String) -> void:
	await frames(2)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s_%s.png" % [scenario, file])
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir)) != OK or img.save_png(path) != OK:
		_fails += 1
		push_error("Could not save screenshot: " + path)
		return
	print("shot: ", path)


func fast_forward(days: int) -> void:
	var w: World = main.game.world
	for i in days * Balance.TICKS_PER_DAY:
		w.step()


func _run() -> void:
	await frames(3)
	match scenario:
		"title":
			main.show_title()
			await frames(30)
			await shot("1_title")
			main.open_new_game()
			await shot("2_new_game")
			main.call("_close_dialogs")
			main.open_settings()
			await shot("3_settings")
		"village":
			await _village()
		"build":
			await _build()
		"ui":
			await _ui()
		"city":
			await _city()
		"stages":
			await _stages()
		"streets":
			await _street_life()
		"muster":
			await _muster()
		"safeguards":
			await _save_and_harbor()
		"households", "folios", "fit", "windows":
			await _folios()
		"homes":
			await _homes()
		"nations":
			await _nations()
		"letters":
			await _letters()
		"expressions":
			await _expressions()
		"affairs":
			await _affairs()
		"battle":
			await _battle()
		"campaign":
			await _campaign()
		"voices":
			await _local_voices()
		"input":
			await _scenario_input()
		"journal":
			await _journal()
		"playtest":
			await _playtest()
		"locales":
			await _locales()
		"all":
			main.show_title()
			await frames(30)
			await shot("0_title")
			main.open_new_game()
			await shot("0_new_game")
			await _village()
			await _build()
			await _ui()
		_:
			push_error("unknown autoplay scenario: " + scenario)
	main.set_process(false)
	if main.game != null:
		main.game.modal = true
	Music.stop()
	# Music.stop fades the score but leaves ambience running. End all test voices
	# before the audio driver is torn down, without letting the mixer restart them.
	Music.set_process(false)
	for voice in Sfx.get_children() + Music.get_children():
		if voice is AudioStreamPlayer:
			voice.stop()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit(1 if _fails > 0 else 0)


## Verify each book in the real viewport, including the input-blocking layer.
func _folios() -> void:
	# Render at the requested logical resolution even when the desktop caps a
	# window at its usable height. The final PNG must match this size too.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folio-size="):
			var dims := arg.trim_prefix("--folio-size=").split("x")
			var target := Vector2i(int(dims[0]),int(dims[1]))
			get_window().content_scale_size = target
			get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
			await frames(5)
			_check(Vector2i(get_viewport().get_visible_rect().size) == target,"requested logical size")
	var langs: Array = Lang.ORDER if scenario == "fit" else ["ko"]
	var ids: Array = SettingDB.ids() if scenario == "folios" else ["korea_silla"]
	var viewport := get_viewport().get_visible_rect()
	print("Folio viewport ",viewport.size)
	for language: String in langs:
		Lang.locale = language
		UI.reset_theme()
		main.ui.theme = UI.build_theme()
		for id: String in ids:
			var tag := language+"_"+id
			var w := Scenario.new_game({"setting":id,"seed":4242,"map_kind":"harbor","size":100,"city":Lang.t(SettingDB.city_key(id))})
			main.start_world(w)
			_calm()
			var g: Game = main.game
			var h := g.hud
			g.set_speed_index(0)
			await frames(5)
			if scenario == "households":
				fast_forward(25)
				await frames(5)
				for kind in ["house","market","office"]:
					for b: Building in w.buildings.values():
						if b.def_id != kind: continue
						g.select_building(b)
						await frames(5)
						_check(viewport.encloses(h._inspector_scroll.get_global_rect()),"ledger "+kind)
						if kind == "house": _check(b.ledger.get("spent", 0.0)>0 and b.ledger.get("income",0.0)>0, "paid work and shopping")
						await shot(kind)
						g.clear_selection()
						break
				h.open_finance()
				await shot("finance")
				h._close_sub()
				return
			if scenario == "windows":
				await _window_cycle(g)
				return
			for page in ["map","house","housing","stats","finance","labor","officers","army","graphs","civic","port","ships","goods","fleet","court","journal","settings","save"]:
				match page:
					"house": g.select_building(_find("house"))
					"housing": h._toggle_cat("housing")
					"stats": h.open_stats()
					"finance": h.open_finance()
					"labor": h.open_labor()
					"officers": h.open_officers()
					"army": h.open_army()
					"graphs": h.open_graphs()
					"civic": h.open_civic()
					"port","ships","goods","fleet","court": h.open_world(page)
					"journal": main.open_journal()
					"settings": main.open_settings()
					"save": main.open_saves("save")
				await frames(5)
				var label := tag+"_"+str(page)
				var area := viewport.grow(1.0)
				if page in ["map","house","housing"]:
					var pane: Control = h._sel if page == "house" else (h._sub if page == "housing" else h._rail)
					var valid := pane.is_visible_in_tree() and area.encloses(pane.get_global_rect()) and not pane.get_global_rect().intersects(h._bar.get_global_rect())
					_check(valid and not g.modal and area.encloses(h._speed_btns.back().get_global_rect()),label+" "+str(pane.get_global_rect()))
				else:
					var panel := (h._windows.back() if h.has_report() else main.ui.get_child(-1)) as Dialog
					_check(panel != null and g.modal and area.encloses(panel.frame.get_global_rect()),label+" "+str(panel.frame.get_global_rect() if panel else "missing"))
				if scenario == "folios" or language == "en" or _fails > 0 and language == "ko":
					await shot(label)
				g.clear_selection()
				h._close_sub()
				h.close_top_window()
				main._close_dialogs()
				await frames(2)
	print("Folio failures ",_fails)


func _window_cycle(g: Game) -> void:
	var h := g.hud
	g.set_speed_index(3)
	await _click(_centre(h.root.find_child("Resource_money",true,false)))
	await frames(3)
	var tick := g.world.tick
	await frames(10)
	_check(h.has_report() and g.modal and g.world.tick == tick,"counter opens report and pauses")
	main.open_settings()
	await frames(4)
	await _key(KEY_ESCAPE)
	_check(main._dialog_count() == 0 and h.has_report() and g.modal,"escape dismisses top dialog only")
	await _key(KEY_ESCAPE)
	await frames(5)
	_check(not g.modal and g.speed_index == 3 and not h.has_report(),"last close restores speed")
	g.set_speed_index(0)
	h.open_stats()
	await frames(5)
	var link := h.root.find_child("Advice1",true,false) as Button
	if link != null:
		await _click(_centre(link))
		await frames(4)
	_check(not is_instance_valid(link) or not link.is_visible_in_tree(),"advice navigates away")
	_check(h.has_report() and h._windows.back().title_label.text == Lang.t("labor.title"),"shortage opens labor report")
	h.close_top_window()
	h.open_officers()
	await frames(4)
	var compare := h.root.find_child("ComparePost",true,false) as OptionButton
	if compare != null:
		compare.select(1)
		compare.item_selected.emit(1)
		await frames(3)
	_check(compare != null and compare.selected == 1,"post comparison selected")
	var profile := h.root.find_child("OfficerProfile",true,false) as Button
	if profile != null:
		await _click(_centre(profile))
		await frames(9)
	var face := h.root.find_child("FullPortrait",true,false) as TextureRect
	_check(face != null and face.texture.get_size() == Vector2(160,192) and face.size == Vector2(160,192),"officer portrait at native size")
	if face != null:
		await shot("profile")
		await _key(KEY_ESCAPE)
		await frames(4)
		_check(h._windows.size() == 1 and g.modal,"profile returns to officer list")
	h.close_top_window()
	await frames(2)
	tick = g.world.tick
	for i in 100:
		h.open_finance()
		await frames(2)
		_check(g.modal and h._windows.size() == 1,"report "+str(i))
		h.close_top_window()
		await frames(2)
	_check(g.world.tick == tick and g.speed_index == 0 and not g.modal and h._windows.is_empty() and h._window_refresh.is_empty(),"100 cycles keep manual pause")
	print("Window failures ",_fails)


func _start(kind: String = "harbor", sd: int = 4242) -> void:
	main.start_new({"seed": sd, "map_kind": kind, "size": 120, "city": Lang.t("city.korea_silla")})
	_calm()
	await frames(4)


func _village() -> void:
	await _start()
	var g: Game = main.game
	await shot("1_start_zoom2")
	g.cam.set_zoom_index(1)
	await shot("2_start_zoom1")
	g.cam.set_zoom_index(4)
	await shot("3_start_zoom3")
	g.cam.set_zoom_index(3)
	fast_forward(100)
	await frames(20)
	await shot("4_summer")
	g.cam.set_zoom_index(0)
	await shot("5_far")
	g.cam.set_zoom_index(3)


func _build() -> void:
	if main.game == null:
		await _start()
	var g: Game = main.game
	var w := g.world
	var s := w.start
	# A new street with houses, a well, a garden and a lumber camp if one fits nearby.
	var road: Array[Vector2i] = []
	for k in range(6, 15):
		if w.place_road(s.x + k, s.y, Terrain.ROAD_DIRT):
			road.append(Vector2i(s.x + k, s.y))
	for k in range(1, 8):
		w.place_road(s.x + 10, s.y + k, Terrain.ROAD_PAVED)
	w.push_road_undo(road, road.size() * Balance.ROAD_COST)
	for k in range(7, 14):
		w.place("house", s.x + k, s.y - 1)
		w.place("house", s.x + k, s.y + 1)
	w.place("well", s.x + 9, s.y - 2)
	w.place("garden", s.x + 11, s.y - 2)
	w.place("garden", s.x + 12, s.y - 2)
	w.place("granary", s.x + 11, s.y + 3)
	w.place("warehouse", s.x + 8, s.y + 3)
	g.cam.focus_tile(Vector2i(s.x + 8, s.y + 1))
	g.hud.call("_toggle_cat", "food")
	await shot("1_built")
	fast_forward(120)
	await frames(30)
	g.tools.set_build("market")
	g.tools.hover = Vector2i(s.x + 13, s.y + 4)
	g.tools.refresh()
	await shot("2_place_preview")
	g.tools.set_road(Terrain.ROAD_DIRT)
	g.tools.dragging = true
	g.tools.drag_from = Vector2i(s.x + 15, s.y)
	g.tools.hover = Vector2i(s.x + 20, s.y + 4)
	g.tools.refresh()
	await shot("3_road_drag")
	g.tools.set_select()
	for b: Building in w.buildings.values():
		if b.def.is_house() and b.pop > 0:
			g.select_building(b)
			break
	await shot("4_house_info")
	if not w.walkers.is_empty():
		g.select_walker(w.walkers[0])
		g.cam.focus_point(g.map.walker_pos(w.walkers[0]))
		await shot("5_citizen_info")
	g.clear_selection()
	g.map.set_overlay("water")
	await shot("6_overlay_water")
	g.map.set_overlay("des")
	await shot("7_overlay_land")
	g.map.set_overlay("none")


func _ui() -> void:
	if main.game == null:
		await _start()
	var g: Game = main.game
	g.hud.open_stats()
	await shot("1_stats")
	g.hud.open_finance()
	await shot("2_finance")
	g.hud.close_top_window()
	main.save_to("autoplay_test", "Autoplay")
	main.open_pause_menu()
	await shot("3_menu")
	main.call("_close_dialogs")
	await frames(2)
	main.open_saves("save")
	await shot("4_saves")
	main.call("_close_dialogs")
	await frames(2)
	SaveStore.delete("autoplay_test")
	fast_forward(360 * 2)
	await frames(30)
	g.go_to_city()
	await shot("5_after_two_years")


# =======================================================================================
# Synthetic input: drives the real mouse / keyboard path to prove the controls work
# =======================================================================================

var _fails: int = 0


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	Input.parse_input_event(e)
	await frames(2)


func _button(p: Vector2, pressed: bool, index: int = MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = index
	e.pressed = pressed
	Input.parse_input_event(e)
	await frames(2)


func _click(p: Vector2, index: int = MOUSE_BUTTON_LEFT) -> void:
	await _move(p)
	await _button(p, true, index)
	await _button(p, false, index)


func _drag(a: Vector2, b: Vector2) -> void:
	await _move(a)
	await _button(a, true)
	await _move(a.lerp(b, 0.5))
	await _move(b)
	await _button(b, false)


func _key(code: Key, ctrl: bool = false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		Input.parse_input_event(e)
		await frames(2)


func _centre(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _tile_screen(t: Vector2i) -> Vector2:
	return main.game.cam.map_to_screen(Iso.centre(t.x, t.y))


func _count(def_id: String) -> int:
	var n := 0
	for b: Building in main.game.world.buildings.values():
		if b.def_id == def_id:
			n += 1
	return n


func _roads() -> int:
	var n := 0
	for r in main.game.world.road:
		if r != 0:
			n += 1
	return n


## Free 1-wide strip of `len` buildable tiles along +x, searched around the start.
func _free_strip(len: int, min_dist: int) -> Vector2i:
	var w: World = main.game.world
	var house := BuildingDB.get_def("house")
	for r in range(min_dist, 16):
		for j in range(w.start.y - r, w.start.y + r + 1):
			for i in range(w.start.x - r, w.start.x + r + 1):
				if maxi(absi(i - w.start.x), absi(j - w.start.y)) != r:
					continue
				var ok := true
				for k in range(-1, len + 1):
					for jj in range(-1, 2):
						if w.can_place(house, i + k, j + jj) != "":
							ok = false
				if ok:
					return Vector2i(i, j)
	return Vector2i(-1, -1)


func _local_voices() -> void:
	var w := Scenario.new_game(CampaignDB.start_opts("korea_silla_1","청해진"))
	main.start_world(w)
	_calm()
	main.call("_close_dialogs")
	var g: Game = main.game
	g.set_speed_index(0)
	var h := g.hud
	await frames(5)
	var resident: Walker
	for day in 16:
		fast_forward(1)
		for wk in w.walkers:
			var home := w.buildings.get(wk.home) as Building
			if home != null and home.def.is_house() and wk.kind in [Walker.Kind.STROLLER,Walker.Kind.SHOPPER]:
				resident = wk
				break
		if resident != null: break
	_check(resident != null,"resident on foot")
	if resident == null: return
	g.cam.focus_tile(Vector2i(resident.x,resident.y))
	await frames(4)
	await _click(g.cam.map_to_screen(g.map.walker_pos(resident)-Vector2(0,9)))
	_check(g.selected_walker != null and h._sel_body.has_node("LocalOpinion"),"click walker for local opinion")
	await shot("walker")
	var visit := h._sel_body.get_node_or_null("VisitHome") as Button
	_check(visit != null,"link to own home")
	if visit == null: return
	var id := g.selected_walker.home
	await _click(_centre(visit))
	_check(g.selected_building == w.buildings.get(id),"visit selected household")
	await shot("house")
	var market := _find("market")
	var poor := w.buildings.get(id) as Building
	poor.ledger.erase("shopping")
	poor.store.clear()
	poor.ledger.cash = 0
	market.store.rice = 25
	market.staff = 3
	g.select_building(market)
	await frames(6)
	var find := h._sel_body.find_child("Find_money",true,false) as Button
	_check(find != null and not find.disabled,"market finds cash barrier")
	await shot("market")
	if find == null: return
	await _click(_centre(find))
	_check(g.selected_building == poor and g.map.overlay == "need_money","locate affected home")
	await shot("shortfall")
	g.clear_selection()
	h._show_overlay("none")
	g.select_building(_find("dock"))
	await frames(5)
	var link := h._sel_body.get_node_or_null("LocalGoal") as Button
	_check(link != null,"local harbour objective")
	if link != null:
		await _click(_centre(link))
		_check(h.has_report(),"open schedule")
		await shot("schedule")


func _scenario_input() -> void:
	await _start()
	var g: Game = main.game
	var w := g.world
	var hud := g.hud
	var site := _free_strip(6, 4)
	_check(site.x >= 0, "found an empty site near the village")
	g.cam.focus_tile(site + Vector2i(3, 0))
	await frames(3)

	# Build menu -> housing -> plot, then one click on the map.
	await _click(_centre(hud._cat_btns["housing"]))
	_check(hud._open_cat == "housing", "housing category opens")
	await _click(_centre(hud._sub_row.get_child(0)))
	_check(g.tools.mode == BuildTools.Mode.BUILD and g.tools.def.id == "house", "house tool selected")
	var before := _count("house")
	var money := w.money
	await _click(_tile_screen(site))
	_check(_count("house") == before + 1, "click places one house plot")
	_check(w.money == money - BuildingDB.get_def("house").cost, "its cost is paid")
	# Drag places a row.
	before = _count("house")
	await _drag(_tile_screen(site + Vector2i(1, 0)), _tile_screen(site + Vector2i(4, 0)))
	_check(_count("house") == before + 4, "drag places a row of plots")
	await shot("1_houses")

	# Road tool: drag an L.
	await _click(_centre(hud._cat_btns["road"]))
	await _click(_centre(hud._sub_row.get_child(0)))
	_check(g.tools.mode == BuildTools.Mode.ROAD, "road tool selected")
	var roads := _roads()
	await _drag(_tile_screen(site + Vector2i(0, 1)), _tile_screen(site + Vector2i(5, 1)))
	_check(_roads() == roads + 6, "drag lays six road tiles")
	await shot("2_road")

	# Undo with Ctrl+Z removes that road again.
	await _key(KEY_Z, true)
	_check(_roads() == roads, "Ctrl+Z undoes the road")

	# Right click drops the tool; clicking a building selects it.
	await _click(_tile_screen(site + Vector2i(8, 3)), MOUSE_BUTTON_RIGHT)
	_check(g.tools.mode == BuildTools.Mode.SELECT, "right click returns to select")
	await _click(_tile_screen(site))
	_check(g.selected_building != null and g.selected_building.def_id == "house", "clicking a plot selects it")
	await shot("3_selected")
	await _key(KEY_ESCAPE)
	_check(g.selected_building == null, "Esc clears the selection")

	# Demolish by dragging over the row.
	await _click(_centre(hud._cat_btns["demolish"]))
	_check(g.tools.mode == BuildTools.Mode.DEMOLISH, "demolish tool selected")
	before = _count("house")
	await _drag(_tile_screen(site), _tile_screen(site + Vector2i(4, 0)))
	_check(_count("house") == before - 5, "drag demolishes the row")
	await _click(_tile_screen(site + Vector2i(8, 3)), MOUSE_BUTTON_RIGHT)

	# Time controls.
	await _key(KEY_SPACE)
	_check(g.speed() == 0, "Space pauses")
	await _key(KEY_SPACE)
	_check(g.speed() == 1, "Space resumes")
	await _click(_centre(hud._speed_btns[3]))
	_check(g.speed() == 3, "speed button sets 3x")
	await _click(_centre(hud._speed_btns[1]))

	# Camera: wheel zoom and minimap click.
	var z := g.cam.zoom_index
	await _button(Vector2(800, 450), true, MOUSE_BUTTON_WHEEL_DOWN)
	_check(g.cam.zoom_index == z - 1, "mouse wheel zooms out")
	await _button(Vector2(800, 450), true, MOUSE_BUTTON_WHEEL_UP)
	var cam_before := g.cam.position
	await _click(_centre(hud._mini) + Vector2(-40, 0))
	_check(g.cam.position.distance_to(cam_before) > 50.0, "minimap click moves the camera")
	g.go_to_city()

	# Windows and menu.
	hud.open_finance()
	await frames(3)
	var tax := w.tax_rate
	var plus: Control = hud._windows[0].body.find_child("TaxIncrease", true, false)
	if plus != null:
		await _click(_centre(plus))
	_check(w.tax_rate == tax + 1, "finance window raises the tax rate")
	await _key(KEY_ESCAPE)
	_check(hud._windows.is_empty(), "Esc closes the finance window")
	await _key(KEY_ESCAPE)
	_check(main.call("_dialog_count") == 1, "Esc opens the menu")
	await shot("4_menu")
	await _key(KEY_ESCAPE)
	await frames(3)
	_check(main.call("_dialog_count") == 0, "Esc closes the menu")
	print("input checks failed: %d" % _fails)


func _playtest() -> void:
	Settings.last_setting = "korea_silla"
	main.show_title()
	await frames(10)
	var custom := main.ui.find_child("CustomGame", true, false) as Button
	await _click(_centre(custom))
	await frames(5)
	var launch := main.ui.find_child("FoundCity", true, false) as Button
	_check(launch != null, "title opens custom game")
	await _click(_centre(launch))
	await frames(10)
	_check(main.game != null and main.game.world.setting_id == "korea_silla", "custom game starts in Silla")
	_check(main.game.modal and main.ui.find_child("Tab_guide", true, false) != null, "guide opens on first city")
	await shot("guide")
	await _key(KEY_ESCAPE)
	await _key(KEY_SPACE)
	_check(main.game.speed() == 0, "return from tutorial and pause")
	var w: World = main.game.world
	var seed_before := w.map_seed
	await _key(KEY_F5)
	_check(SaveStore.exists("quick"), "quick save on disk")
	main.show_title()
	await frames(8)
	var resume := main.ui.find_child("ContinueCity", true, false) as Button
	_check(resume != null, "title offers continue")
	await _click(_centre(resume))
	await frames(4)
	_check(main.game.world != w and main.game.world.map_seed == seed_before and main.game.world.money == w.money, "continue restores the saved city")
	await shot("resume")
	main.start_new({"mode": "challenge", "city": "Test", "seed": 828})
	await frames(5)
	await _key(KEY_ESCAPE)
	w = main.game.world
	w.pop = 100
	w.sentiment = 75
	MissionSys.monthly(w)
	w.month_passed.emit()
	Profile.load_file()
	_check(Profile.has_achievement("challenge") and Profile.has_achievement("town"), "titles persist in isolated profile")
	_check(not Profile.is_won(""), "challenge never writes an empty campaign ID")


func _journal() -> void:
	main.show_title()
	await frames(8)
	main.open_new_game()
	await frames(14)
	await shot("setup")
	main.start_new({"mode": "challenge", "city": Lang.t("city.korea_silla"), "seed": 828})
	await frames(14)
	var w: World = main.game.world
	var tick := w.tick
	await shot("challenge")
	_check(main.game.modal and w.tick == tick, "reading pauses the city")
	await _key(KEY_ESCAPE)
	await frames(6)
	OfficerSys.hire(w, int(w.candidates[0]["id"]))
	await _key(KEY_J)
	await frames(12)
	for id in ["guide", "buildings", "people", "history", "honours"]:
		var btn := main.ui.find_child("Tab_" + id, true, false) as Button
		_check(btn != null, "journal tab " + id)
		if btn != null:
			await _click(_centre(btn))
			await frames(4)
			_check(btn.button_pressed, "selected " + id)
			await shot(id)
	await _key(KEY_ESCAPE)
	await frames(6)
	_check(not main.game.modal, "closing journal returns control")
	w.months = MissionSys.CHALLENGE_MONTHS
	MissionSys.monthly(w)
	await frames(12)
	_check(w.mission_state == "lost" and main.game.modal, "challenge deadline result")
	await shot("deadline")


# =======================================================================================
# City-management showcase: one of every building on three streets, then the screens
# =======================================================================================

const DISTRICT := Vector2i(34, 27)

var _district_at := Vector2i(-1, -1)


## Nearest patch of dry land to the village that holds the whole district.
func _free_block(w: World, size: Vector2i) -> Vector2i:
	for r in range(10, 60, 2):
		for j in range(w.start.y - r, w.start.y + r + 1, 2):
			for i in range(w.start.x - r, w.start.x + r + 1, 2):
				if maxi(absi(i - w.start.x), absi(j - w.start.y)) != r:
					continue
				var ox := i - size.x / 2
				var oy := j - size.y / 2
				if ox < 2 or oy < 2 or ox + size.x > w.w - 2 or oy + size.y > w.h - 2:
					continue
				var ok := true
				for y in range(oy, oy + size.y):
					for x in range(ox, ox + size.x):
						var k := y * w.w + x
						if not Terrain.is_land(w.terrain[k]) or w.bmap[k] != 0 or w.road[k] != 0:
							ok = false
							break
					if not ok:
						break
				if ok:
					return Vector2i(ox, oy)
	return Vector2i(-1, -1)


## Places buildings side by side along a street (above or below the road at row `y`).
func _row(w: World, ids: Array, x: int, y: int, above: bool) -> Array[Building]:
	var out: Array[Building] = []
	var cx := x
	for id: String in ids:
		var def := BuildingDB.get_def(id)
		var by := y - def.size if above else y + 1
		var b := w.place(id, cx, by, true, false)
		if b == null:
			push_error("showcase: %s does not fit at %d,%d (%s)" % [id, cx, by, w.can_place(def, cx, by)])
		else:
			out.append(b)
		cx += def.size + 1
	return out


func _district_world(setting: String = "korea_silla") -> World:
	var w := Scenario.new_game({"seed": 4242, "map_kind": "harbor", "size": 120, "setting": setting, "city": Lang.t(SettingDB.city_key(setting))})
	w.money = 50000
	var o := _free_block(w, DISTRICT)
	_district_at = o
	if o.x < 0:
		push_error("showcase: no room for the district")
		return w
	for y in range(o.y, o.y + DISTRICT.y):
		for x in range(o.x, o.x + DISTRICT.x):
			w.terrain[y * w.w + x] = Terrain.GRASS
			w.fert[y * w.w + x] = 2
	var y1 := o.y + 5
	var y2 := o.y + 12
	var y3 := o.y + 19
	# A pond, a rock outcrop and a grove for the buildings that need them.
	for y in range(y3 + 3, y3 + 6):
		for x in range(o.x + 2, o.x + 12):
			w.terrain[y * w.w + x] = Terrain.SHALLOW
		for x in range(o.x + 21, o.x + 28):
			w.terrain[y * w.w + x] = Terrain.FOREST
	for y in range(y3 + 3, y3 + 5):
		for x in range(o.x + 14, o.x + 20):
			w.terrain[y * w.w + x] = Terrain.ROCK

	# Link to the village first, then lay the streets.
	var passable := func(x: int, y: int) -> bool:
		var k := y * w.w + x
		var t := w.terrain[k]
		return (t == Terrain.GRASS or t == Terrain.SAND or t == Terrain.FOREST) and w.bmap[k] == 0
	var to_town := MapGen.bfs(w, Vector2i(o.x, y2), passable, func(x: int, y: int) -> bool: return w.road_at(x, y) != 0)
	Scenario._lay_road(w, to_town)
	for x in range(o.x, o.x + DISTRICT.x):
		for y: int in [y1, y2, y3]:
			w.place_road(x, y, Terrain.ROAD_PAVED if y == y2 else Terrain.ROAD_DIRT, true)
	for y in range(y1, y3 + 1):
		w.place_road(o.x, y, Terrain.ROAD_DIRT, true)

	var homes := _row(w, ["manor", "manor", "house", "house", "house", "house", "house", "house", "house", "house"], o.x + 2, y1, true)
	for wx: int in [6, 16, 26]:
		w.place("well", o.x + wx, y1 - 4, true, false)
	_row(w, ["market", "shop", "tavern", "clinic", "firehouse", "guardpost", "taxoffice", "roadoffice", "school"], o.x + 2, y1, false)
	_row(w, ["library", "temple", "theatre", "plaza", "park", "pagoda", "garden", "garden"], o.x + 2, y2, true)
	_row(w, ["granary", "foodstore", "warehouse", "depot", "smithy", "carpentry", "pottery", "weaver"], o.x + 2, y2, false)
	_row(w, ["orchard", "ranch", "reservoir"], o.x + 2, y3, true)
	for x in range(o.x + 12, o.x + 19):
		w.place("canal", x, y3 - 2, true, false)
	w.place("canal", o.x + 16, y3 - 3, true, false)
	w.place("canal", o.x + 30, y3 - 2, true, false)
	w.place("paddy", o.x + 19, y3 - 3, true, false)
	w.place("field", o.x + 23, y3 - 3, true, false)
	_row(w, ["fishery", "fishmarket", "papermill"], o.x + 2, y3, false)
	_row(w, ["quarry", "ironmine"], o.x + 14, y3, false)
	_row(w, ["lumber"], o.x + 22, y3, false)

	# People, larders and stock so everything is at work when the pictures are taken.
	var tiers: Array[int] = [4, 5, 3, 3, 3, 2, 2, 1, 1, 0]
	for i in homes.size():
		var h := homes[i]
		h.tier = tiers[i]
		h.pop = HousingDB.cap(h.tier)
		h.variant = (h.id + h.tier) % int(HousingDB.tier(h.tier)["variants"])
		w.pop += h.pop
		if h.pop <= 0:
			continue
		h.store = {"rice": 40, "fish": 20, "cloth": 8, "pottery": 6}
		for s: String in ["market", "health", "safety", "edu", "religion", "culture", "book", "goods", "fun", "tax"]:
			h.svc[s] = Balance.SERVICE_DAYS
	for b: Building in w.buildings.values():
		if not Rect2i(o, DISTRICT).has_point(Vector2i(b.x, b.y)):
			continue
		match b.def_id:
			"warehouse":
				b.store = {"wood": 120, "stone": 80, "iron": 90}
			"depot":
				b.store = {"cloth": 120, "pottery": 100, "paper": 60, "wood": 200}
			"granary":
				b.store = {"rice": 700}
			"foodstore":
				b.store = {"fish": 220, "meat": 180, "fruit": 140}
	w.tools = 12
	w.materials = 40
	w.recompute_layout()
	EconomySys.assign_labor(w)
	return w


func _find(def_id: String, tier: int = -1) -> Building:
	for b: Building in main.game.world.buildings.values():
		if b.def_id == def_id and (tier < 0 or b.tier == tier):
			if _district_at.x < 0 or Rect2i(_district_at, DISTRICT).has_point(Vector2i(b.x, b.y)):
				return b
	return null


func _city() -> void:
	var w := _district_world()
	main.start_world(w)
	_calm()
	await frames(4)
	var g: Game = main.game
	var o := _district_at
	if o.x < 0:
		_fails += 1
		return
	fast_forward(50)
	await frames(20)
	var mid := o + DISTRICT / 2
	g.cam.set_zoom_index(1)
	g.cam.focus_tile(mid)
	await shot("01_district")
	g.cam.set_zoom_index(3)
	var views := {
		"02_homes": Vector2i(o.x + 8, o.y + 5), "03_services": Vector2i(o.x + 21, o.y + 6),
		"04_culture": Vector2i(o.x + 8, o.y + 11), "05_industry": Vector2i(o.x + 20, o.y + 13),
		"06_farms": Vector2i(o.x + 10, o.y + 18), "07_canal": Vector2i(o.x + 20, o.y + 18),
		"08_shore": Vector2i(o.x + 8, o.y + 21), "09_mines": Vector2i(o.x + 20, o.y + 21),
	}
	for name: String in views:
		g.cam.focus_tile(views[name])
		await shot(name)

	# Overlays, seen from far enough to take in the whole district.
	g.cam.set_zoom_index(1)
	g.cam.focus_tile(mid)
	for ov: String in MenuData.OVERLAYS:
		if ov == "none":
			continue
		g.map.set_overlay(ov)
		await shot("10_overlay_" + ov)
	g.map.set_overlay("none")

	# Info panels of the buildings with something new to say.
	g.cam.set_zoom_index(2)
	var picks := {
		"20_info_manor": _find("manor", 4), "21_info_mansion": _find("manor", 5), "22_info_house": _find("house", 3),
		"23_info_smithy": _find("smithy"), "24_info_library": _find("library"), "25_info_plaza": _find("plaza"),
		"26_info_canal": _find("canal"), "27_info_shop": _find("shop"), "28_info_orchard": _find("orchard"),
		"29_info_roadoffice": _find("roadoffice"), "30_info_taxoffice": _find("taxoffice"), "31_info_paddy": _find("paddy"),
	}
	for name: String in picks:
		var b: Building = picks[name]
		if b == null:
			push_error("showcase: nothing to select for " + name)
			_fails += 1
			continue
		g.select_building(b)
		g.cam.focus_tile(Vector2i(b.x, b.y))
		await shot(name)
	for wk in w.walkers:
		if wk.kind == Walker.Kind.ROAMER or wk.kind == Walker.Kind.BUYER:
			g.select_walker(wk)
			g.cam.focus_point(g.map.walker_pos(wk))
			await shot("32_info_walker_%d" % wk.kind)
			if wk.kind == Walker.Kind.BUYER:
				break
	g.clear_selection()

	# A resident speaking up.
	g.cam.focus_tile(Vector2i(o.x + 12, o.y + 5))
	g.hud.set("_bubble_left", -100.0)
	await frames(4)
	await shot("33_speech")

	# Build menu: every category row must fit on screen.
	for cat: String in MenuData.CATS:
		if not g.hud._cat_btns.has(cat):
			continue
		g.hud.call("_toggle_cat", cat)
		await frames(2)
		var sub: Control = g.hud._sub
		var edge := sub.get_global_rect().end.x * g.hud.root.ui_scale
		_check(edge <= get_viewport().get_visible_rect().size.x, "build menu '%s' fits the screen (right edge %d)" % [cat, int(edge)])
		await shot("40_menu_" + cat)
	g.hud.call("_close_sub")

	# Windows.
	g.hud.open_stats()
	await shot("50_stats")
	g.hud.close_top_window()
	g.hud.open_finance()
	await shot("51_finance")
	g.hud.close_top_window()
	w.take_loan()
	fast_forward(31)
	g.hud.open_finance()
	await shot("52_finance_with_loan")
	g.hud.close_top_window()
	g.hud.open_labor()
	await shot("53_labor")
	g.hud.close_top_window()
	print("showcase checks failed: %d" % _fails)


# =======================================================================================
# The twelve stages: the same district drawn in every style, plus the new-game screen
# =======================================================================================

func _nations() -> void:
	# Each book is reached via the overview using the actual on-screen controls.
	for locale in Lang.ORDER:
		Lang.locale = locale
		UI.reset_theme()
		for id: String in ["korea_silla", "china_song", "japan_edo"]:
			var tag := locale + "_" + id
			var w := Scenario.new_game({"setting": id, "city": Lang.t(SettingDB.city_key(id)), "seed": 828, "size": 100})
			main.start_world(w)
			var g: Game = main.game
			g.set_speed_index(0)
			await frames(5)
			var hud := g.hud
			var city := hud.root.find_child("CityOverview", true, false) as Button
			await _click(_centre(city))
			await frames(4)
			var entry := hud.root.find_child("CivicFromReport", true, false) as Button
			_check(entry != null, tag + " overview offers the local book")
			if entry == null:
				continue
			if locale == "ko":
				await shot(tag + "_overview")
			await _click(_centre(entry))
			await frames(6)
			var book := hud.root.find_child("CivicWindow", true, false) as Dialog
			if book == null:
				_check(false, tag + " book opens")
				continue
			var pick := book.find_child("CivicTarget", true, false) as OptionButton
			_check(pick.item_count == CivicSys.options(w).size() and pick.item_count > 0, tag + " target list")
			if pick.item_count > 1:
				var start := pick.get_selected_id()
				await _click(_centre(book.find_child("NextTarget", true, false)))
				_check(pick.get_selected_id() != start, tag + " change target")
				await _click(_centre(book.find_child("PreviousTarget", true, false)))
				_check(pick.get_selected_id() == start, tag + " restore target")
			var available: Button
			for i in 3:
				var b := book.find_child("CivicAction%d" % i, true, false) as Button
				if b != null and not b.disabled and available == null:
					available = b
			_check(get_viewport().get_visible_rect().encloses(book.frame.get_global_rect()), tag + " fits on screen")
			await shot(tag)
			if available != null:
				var result := book.find_child("CivicResult", true, false) as Label
				var before := result.text
				await _click(_centre(available))
				await frames(4)
				_check(result.text != before and result.get_theme_color("font_color") == UI.GREEN, tag + " accepts order and shows receipt")
				_check(available.disabled and available.has_theme_stylebox_override("disabled"), tag + " marks active order")
				if locale == "ko":
					await shot(tag + "_receipt")
				var undo := book.find_child("CivicCancel", true, false) as Button
				_check(undo != null and undo.visible, tag + " booking can be withdrawn")
				if undo != null and undo.visible:
					await _click(_centre(undo))
					await frames(3)
					_check(w.civic.jobs.is_empty() and not available.disabled, tag + " releases booking")
					await _click(_centre(book.find_child("CivicTerms",true,false)))
					await _click(_centre(available))
					await frames(3)
					_check(w.civic.jobs.size() == 1 and available.disabled, tag + " signs alternative terms")
					_check(get_viewport().get_visible_rect().encloses(book.frame.get_global_rect()), tag + " booked window fits")
					if id == "korea_silla":
						await _click(_centre(book.find_child("NextTarget", true, false)))
						await _click(_centre(available))
						await frames(3)
						var queued := book.find_child("Queue1", true, false) as Button
						_check(queued.visible and w.civic.jobs.size() == 2, tag + " two ports due")
						await _click(_centre(queued))
						await frames(3)
						_check(pick.get_selected_id() == w.civic.jobs[1].target, tag + " inspect queued port")
						if locale == "ko":
							await shot(tag + "_schedule")
						await _click(_centre(book.get("priority")))
						await frames(3)
						_check(w.civic.jobs[0].target == pick.get_selected_id(), tag + " advances arrival")
			await _key(KEY_ESCAPE)
			await frames(3)
			_check(hud._windows.is_empty(), tag + " Esc returns to city")
			await _click(_centre(hud.root.find_child("CivicOpen", true, false)))
			await frames(4)
			var locate := hud.root.find_child("CivicLocate", true, false) as Button
			_check(locate != null, tag + " HUD opens book directly")
			if locate != null:
				await _click(_centre(locate))
				await frames(3)
				if id == "japan_edo":
					_check(g.tools.mode == BuildTools.Mode.BUILD and g.tools.def.id == "lumber", tag + " missing workshop opens placement")
				else:
					var building := g.selected_building
					var expected := "dock" if id == "korea_silla" else "office"
					_check(building != null and building.def_id == expected, tag + " locates " + expected)
	print("nation checks failed: %d" % _fails)


func _homes() -> void:
	var hashes := {}
	for sid in SettingDB.ids():
		main.start_world(Scenario.new_game({"setting":sid, "mode":"free", "seed":828, "city":Lang.t(SettingDB.city_key(sid))}))
		_calm()
		await frames(6)
		main.open_journal()
		await frames(6)
		var tab := main.ui.find_child("Tab_buildings",true,false) as Button
		_check(tab != null, "buildings journal " + sid)
		if tab:
			await _click(_centre(tab))
			await frames(4)
			for tier in range(1,7):
				var sprite := Assets.sprite("house%d_0" % tier)
				var data := sprite.get_image().get_data()
				var digest := hash(data)
				_check(not hashes.has(digest), "%s house %d distinct" % [sid,tier])
				hashes[digest] = sid
			await shot(sid)
		main.call("_close_dialogs")
		await frames(2)
	print("Distinct homes: ", hashes.size(), " / 72")


## Use player actions while paused. The next day must not mask a stale berth.
func _save_and_harbor() -> void:
	var w := Scenario.new_game({"seed":4242,"setting":"korea_silla","map_kind":"harbor","threat":1})
	for kind in ["merchant","war"]:
		w.ships.append({"id":w.next_ship,"kind":kind,"state":"home","dest":"","t":0,"days":12,
			"cargo":{},"wait":0,"trips":0,"earned":0,"met":false})
		w.next_ship += 1
	main.start_world(w)
	_calm()
	var g: Game = main.game
	g.set_speed_index(0)
	await frames(5)
	var dock := _find("dock")
	g.cam.set_zoom_index(4)
	g.cam.focus_tile(Vector2i(dock.x+1,dock.y+1))
	await shot("berths")
	var harbor = g.map.harbor
	_check(harbor.lanes.any(func(l): return l.merchant) and harbor.lanes.any(func(l): return l.warship), "both classes at home")
	for lane in harbor.lanes:
		if lane.id <= 0:
			continue
		var sp: Sprite2D = lane.sprite
		var point := sp.get_rect().get_center()
		await _click(g.cam.map_to_screen(sp.position + point))
		await frames(4)
		_check(g.selected_ship == lane.id and g.hud._sel.visible and not g.modal,"inspect vessel "+str(lane.id))
		g.clear_selection()
	main.save_to("baseline","Harbor")
	_check(not main._dirty_since_save and SaveStore.exists("baseline"), "baseline saved")
	g.hud.open_finance()
	await frames(2)
	var plus := g.hud._windows[0].body.find_child("TaxIncrease",true,false) as Button
	if plus != null:
		plus.pressed.emit()
	_check(plus != null and main._dirty_since_save,"paused tax change counted as unsaved")
	g.hud.close_top_window()
	main.save_to("baseline","Harbor")
	_check(TradeSys.sell_ship(w,w.ships[0].id),"sell merchant")
	await frames(3)
	_check(not harbor.lanes.any(func(l): return l.merchant), "sold ship disappears while paused")
	_check(main._dirty_since_save, "sale counted as unsaved")
	_check(TradeSys.launch(w,str(w.dens.keys()[0]),0),"launch fleet")
	await frames(3)
	_check(not harbor.lanes.any(func(l): return l.warship),"fleet disappears while paused")
	# An existing directory in place of the temporary file forces an isolated write failure.
	for slot in ["quick",SaveStore.next_autosave_slot()]:
		var blocked := ProjectSettings.globalize_path(SaveStore._path(slot)+".tmp")
		var made := DirAccess.make_dir_absolute(blocked) == OK
		_check(made,"create isolated failure fixture")
		if not made:
			continue
		g.hud._toast_label.text = ""
		if slot == "quick":
			await _key(KEY_F5)
		else:
			g.autosave()
		_check(g.hud._toast_label.text.contains(Lang.t("save.failed")),slot+" failure visible")
		_check(main._dirty_since_save,slot+" failure keeps dirty flag")
		DirAccess.remove_absolute(blocked)
	main.load_slot("baseline")
	await frames(2)
	_check(main.game == g and main._dialog_count() == 1,"loading asks before discarding progress")
	if main.game == g and main._dialog_count() == 1:
		await _key(KEY_ESCAPE)
		_check(main.game == g and main._dialog_count() == 0 and main._dirty_since_save,"cancel keeps city")
		main.load_slot("baseline")
		for child in main.ui.get_children():
			if child is Dialog and not child.is_queued_for_deletion():
				var buttons: Array[Button] = []
				_buttons_in(child,buttons)
				for button in buttons:
					if button.text == Lang.t("ui.yes"):
						button.pressed.emit()
						break
		await frames(3)
		_check(main.game != g and main.game.world.ships.size() == 2,"confirmed load restores city")
	var tmp := ProjectSettings.globalize_path(Profile.PATH + ".tmp")
	if DirAccess.make_dir_absolute(tmp) == OK:
		_check(not Profile.record_win("korea_silla_1",17),"profile write failure reported")
		main.save_to("baseline","Harbor")
		_check(Profile.save_failed and main.game.hud._toast_label.text == Lang.t("legacy.profile_error"),"city save warns about pending profile")
		DirAccess.remove_absolute(tmp)
		main.save_to("baseline","Harbor")
		Profile.load_file()
		_check(not Profile.save_failed and Profile.missions.get("korea_silla_1") == 17,"city save retries profile")
	else:
		_check(false,"profile failure fixture")
	print("Save and harbor checks failed: ",_fails)


## An isolated fixture with a berthed merchant, then the same ship at sea.
func _street_life() -> void:
	for id in SettingDB.ids():
		var w := Scenario.new_game({"seed":4242,"setting":id,"map_kind":"harbor","city":Lang.t(SettingDB.city_key(id))})
		var ship := {"id":w.next_ship,"kind":"merchant","state":"home","dest":"","t":0,"days":12,
			"cargo":{},"wait":0,"trips":0,"earned":0,"met":false}
		w.ships.append(ship)
		w.next_ship += 1
		main.start_world(w)
		_calm()
		var g: Game = main.game
		g.set_speed_index(0)
		await frames(5)
		var dock := _find("dock")
		_check(dock != null,id+" village dock")
		if dock == null:
			continue
		var rd := g.map.roads.tile_set.get_source(Assets.SRC_ROADS) as TileSetAtlasSource
		_check(rd != null and rd.texture != null and rd.texture == Assets.roads_tex and rd.texture.resource_path.ends_with("roads_"+id+".png"),id+" road atlas")
		_check(Assets.walkers_tex != null and Assets.walkers_tex.get_height() == AtlasLayout.WALKER_H * AtlasLayout.walker_rows() and Assets.walker_icon(Roles.CITIZEN).atlas.resource_path.ends_with("walkers_"+id+".png"),id+" resident atlas")
		var moored := false
		for lane in g.map.harbor.lanes:
			if lane.merchant:
				moored = true
		_check(moored,id+" home ship on water")
		g.cam.set_zoom_index(4)
		g.cam.focus_tile(Vector2i(dock.x+1,dock.y+1))
		await shot(id+"_port")
		ship.state = "out"
		ship.dest = str(w.known_ports[0])
		ship.t = 6
		g.map.harbor.day(w)
		await frames(3)
		_check(not g.map.harbor.lanes.is_empty() and not g.map.harbor.lanes[0].merchant,id+" departure replaces home ship")
		if SettingDB.era_of(id) in [0,3]:
			g.hud.open_world("ships")
			await frames(4)
			await shot(id+"_route")
	print("Street life checks failed: ",_fails)


## Find an unobstructed patch in front of the village, without clearing any scenery.
func _muster_green(w: World) -> Vector2i:
	for r in range(2, 25):
		for dy in range(r, -r - 1, -1):
			for dx in range(r, -r - 1, -1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var centre := w.start + Vector2i(dx, dy)
				var clear := true
				for y in range(centre.y - 2, centre.y + 3):
					for x in range(centre.x - 2, centre.x + 3):
						if not w.is_free_land(x, y):
							clear = false
							break
					if not clear:
						break
				if clear:
					return centre
	return Vector2i(-1, -1)


## A paused, disposable scene. No campaign, ship purchase or voyage is advanced.
func _muster() -> void:
	for id: String in SettingDB.ids():
		var w := Scenario.new_game({"seed":4242, "setting":id, "map_kind":"harbor",
			"city":Lang.t(SettingDB.city_key(id)), "threat":1})
		var ship := {"id":w.next_ship, "kind":"war", "state":"home", "dest":"",
			"t":0, "days":12, "cargo":{}, "wait":0, "trips":0, "earned":0, "met":false}
		w.ships.append(ship)
		w.next_ship += 1
		var green := _muster_green(w)
		_check(green.x >= 0, id + " village green")
		if green.x < 0:
			continue
		var kinds := UnitDB.available(id)
		for i in kinds.size():
			var sq := Squad.new()
			sq.id = w.next_sid
			w.next_sid += 1
			sq.kind = kinds[i]
			sq.side = 0
			sq.n = 12
			sq.n_max = sq.n
			sq.hp = sq.n * float(sq.unit()["hp"])
			sq.face = i % 2
			sq.seed = 41 + i
			sq.post = green + Vector2i(i - 1, 1 - i)
			sq.x = sq.post.x
			sq.y = sq.post.y
			w.squads.append(sq)
		main.start_world(w)
		_calm()
		var g: Game = main.game
		g.set_speed_index(0)
		g.cam.set_zoom_index(4)
		await frames(5)
		var dock := _find("dock")
		_check(dock != null and not w.dens.is_empty(), id + " dock and chart destination")
		if dock == null or w.dens.is_empty():
			continue
		var moored := false
		for lane: Dictionary in g.map.harbor.lanes:
			if lane.pier == dock.id and lane.get("warship", false):
				var sp := lane.sprite as Sprite2D
				moored = sp.is_visible_in_tree() and sp.texture != null and (
					sp.texture == Assets.sprite("warship_0") or sp.texture == Assets.sprite("warship_1"))
		_check(moored, id + " fleet ship visibly berthed")
		g.cam.focus_tile(Vector2i(dock.x + 1, dock.y + 1))
		await shot(id + "_dock")
		var den := str(w.dens.keys()[0])
		_check(TradeSys.launch(w,den,0),id+" departure order accepted")
		if w.fleet.is_empty():
			continue
		w.fleet.t = maxi(1,int(w.fleet.days)/2)
		await frames(3)
		var departed := false
		for lane: Dictionary in g.map.harbor.lanes:
			if lane.pier == dock.id:
				departed = not lane.get("warship", true) and not lane.merchant
		_check(departed and TradeSys.ship_pos(w, ship) != PortDB.lonlat(TradeSys.home(w)),
			id + " ship leaves its berth and appears at sea")
		await shot(id + "_departure")
		g.cam.focus_tile(green)
		await frames(3)
		_check(g.map.army._flags.size() == 4 and not g.map.army._flags.has(null),
			id + " four company flag animation frames")
		for sq in w.squads:
			var figures: Array = g.map.army._men.get(sq.id, [])
			_check(figures.size() == sq.n and figures[0].is_visible_in_tree()
				and get_viewport().get_visible_rect().has_point(_tile_screen(sq.post)),
				id + " visible friendly group " + sq.kind)
		await shot(id + "_green")
		if id in ["korea_silla", "china_ming", "japan_edo"]:
			g.hud.open_world("ships")
			await frames(4)
			await shot(id + "_world")
			g.hud.close_top_window()
			await frames(2)
	print("Muster checks failed: ", _fails)


func _stages() -> void:
	main.show_title()
	await frames(20)
	for sid: String in ["korea_silla", "china_song", "japan_edo"]:
		Settings.last_setting = sid
		main.call("_close_dialogs")
		await frames(2)
		main.open_new_game()
		await shot("00_new_game_" + sid)
	main.call("_close_dialogs")
	Settings.last_setting = "korea_silla"
	for sid in SettingDB.ids():
		var w := _district_world(sid)
		main.start_world(w)
		_calm()
		await frames(4)
		var g: Game = main.game
		var o := _district_at
		if o.x < 0:
			_fails += 1
			continue
		fast_forward(40)
		await frames(12)
		_check(Assets.style_id == SettingDB.style_of(sid), "style of %s is loaded" % sid)
		g.cam.set_zoom_index(1)
		g.cam.focus_tile(o + DISTRICT / 2)
		await shot("%s_1_far" % sid)
		g.cam.set_zoom_index(3)
		g.cam.focus_tile(Vector2i(o.x + 12, o.y + 7))
		await shot("%s_2_street" % sid)
		var b := _find("tavern")
		if b != null:
			g.select_building(b)
			g.cam.focus_tile(Vector2i(b.x, b.y))
			await shot("%s_3_info" % sid)
		g.clear_selection()
	print("stage checks failed: %d" % _fails)


# =======================================================================================
# Campaign: mission list, briefing, goals window, result
# =======================================================================================

func _locales() -> void:
	Settings.last_setting = "korea_silla"
	for language in Lang.ORDER:
		_check(language in Lang.available, language + " ready")
		Lang.locale = language
		main.show_title()
		main.call("_on_language")
		await frames(3)
		main.open_campaign()
		await frames(6)
		var start := main.ui.find_child("CampaignStart", true, false) as Button
		_check(start != null and get_viewport().get_visible_rect().encloses(start.get_global_rect()), language + " start on screen")
		var chapter := main.ui.find_child("korea_silla_5", true, false) as Button
		if chapter != null:
			await _click(_centre(chapter))
			_check(start.disabled, language + " locked fifth chapter")
			await shot(language + "_five")
		main.call("_close_dialogs")
		await frames(3)
		main.open_new_game()
		await frames(6)
		for child in main.ui.get_children():
			if child is Dialog:
				_check(get_viewport().get_visible_rect().encloses(child.frame.get_global_rect()), language + " custom game fits")
		await shot(language + "_new")
		main.call("_close_dialogs")
		await frames(3)


func _campaign() -> void:
	main.show_title()
	await frames(20)
	await shot("1_title")
	Settings.last_setting = "korea_silla"
	main.open_campaign()
	await frames(5)
	var start := main.ui.find_child("CampaignStart", true, false) as Button
	_check(start != null and get_viewport().get_visible_rect().encloses(start.get_global_rect()), "campaign start button visible")
	await shot("2_list_korea")
	main.call("_close_dialogs")
	Profile.record_win("china_tang_1", 40)
	Settings.last_setting = "china_tang"
	await frames(2)
	main.open_campaign()
	await shot("3_list_china")
	main.call("_close_dialogs")
	Settings.last_setting = "japan_edo"
	await frames(2)
	main.open_campaign()
	await shot("3_list_japan")
	main.call("_close_dialogs")
	Settings.last_setting = "korea_silla"
	await frames(2)
	main.start_mission("china_tang_2")
	_calm()
	await frames(6)
	_check(main.game != null and main.game.world.mission == "china_tang_2", "mission starts")
	await shot("4_briefing")
	main.call("_close_dialogs")
	await frames(3)
	var g: Game = main.game
	var w := g.world
	g.hud.open_mission()
	await shot("5_goals")
	g.hud.close_top_window()
	# Meet every goal by decree and let the month turn.
	var s := w.start
	var need := {"tavern": 2, "theatre": 1}
	for id: String in need:
		var left: int = need[id]
		for j in range(-24, 25, 3):
			for i in range(-24, 25, 3):
				if left > 0 and w.place(id, s.x + i, s.y + j, true) != null:
					left -= 1
		_check(left == 0, "%s placed for the mission" % id)
	for n in 2:
		_check(CivicSys.order(w, 0), "reserve grain at the office")
		for day in 14:
			CivicSys.daily(w)
	w.pop = 400
	w.sentiment = 80.0
	MissionSys.monthly(w)
	await frames(6)
	_check(w.mission_state == "won", "mission is won")
	_check(Profile.is_won("china_tang_2"), "the win is recorded")
	await shot("6_won")
	main.call("_close_dialogs")
	await frames(2)
	# A lost mission.
	main.start_mission("korea_silla_1")
	_calm()
	await frames(4)
	main.call("_close_dialogs")
	main.game.world.months = 6 * Balance.MONTHS_PER_YEAR
	MissionSys.monthly(main.game.world)
	await frames(6)
	_check(main.game.world.mission_state == "lost", "mission is lost when time runs out")
	await shot("7_lost")
	main.call("_close_dialogs")
	print("campaign checks failed: %d" % _fails)


func _battle() -> void:
	await _start("harbor", 4242)
	var g: Game = main.game
	var w := g.world
	w.money = 50000
	w.threat = 2
	w.raid_cd = 999
	var s := w.start
	# A wall round the village, with gates where the roads cross it.
	var r := 12
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			if maxi(absi(i), absi(j)) != r:
				continue
			var x := s.x + i
			var y := s.y + j
			if w.road_at(x, y) != 0:
				w.place("gate", x, y, true)
			else:
				w.place("wall", x, y, true)
	_check(_count("gate") >= 1 and _count("wall") > 30, "wall and gates are built (%d, %d)" % [_count("wall"), _count("gate")])
	Scenario._place_near(w, "barracks", s, 11)
	Scenario._place_near(w, "armory", s, 11)
	var camps: Array[Building] = []
	for i in 3:
		var c := Scenario._place_near(w, "camp", s, 11)
		if c != null:
			camps.append(c)
	if camps.size() >= 2:
		camps[1].unit = "archer"
	Scenario._place_near(w, "tower", s + Vector2i(r - 1, 2), 3, false)
	Scenario._place_near(w, "tower", s + Vector2i(-r + 1, -2), 3, false)
	Scenario._place_near(w, "beacon", s + Vector2i(3, -r + 2), 3, false)
	w.labor_priority.erase("defense")
	w.labor_priority.insert(0, "defense")
	w.weapons = 60
	fast_forward(120)
	_check(w.troops() >= 24, "companies are raised (%d men)" % w.troops())
	g.cam.set_zoom_index(1)
	g.cam.focus_tile(s)
	await frames(6)
	await shot("1_defences")
	g.hud.call("_toggle_cat", "defense")
	await shot("2_menu")
	g.hud.call("_close_sub")
	if not camps.is_empty():
		g.select_building(camps[0])
		await shot("3_camp")
	var sq := MilitarySys.squad_of(w, camps[0]) if not camps.is_empty() else null
	_check(sq != null, "the first camp has a company")
	if sq == null:
		return
	# Click the company, then right-click a spot to send it there.
	g.cam.focus_tile(sq.tile())
	await frames(45)
	g.clear_selection()
	await _click(_tile_screen(sq.tile()) + Vector2(0, -6))
	await frames(3)
	_check(g.selected_squad == sq, "a click selects the company")
	var to := sq.tile() + Vector2i(3, 2)
	for k in 6:
		if w.building_at(to.x, to.y) == null:
			break
		to += Vector2i(1, 0)
	await _click(_tile_screen(to), MOUSE_BUTTON_RIGHT)
	await frames(3)
	_check(sq.post == to and sq.state == Squad.State.MOVE, "a right-click sends it to stand there (%s -> %s)" % [str(sq.post), str(to)])
	await shot("4_company")
	fast_forward(4)
	g.hud.open_army()
	await shot("5_army_window")
	g.hud.close_top_window()
	g.clear_selection()
	# The raid.
	_check(MilitarySys.schedule_raid(w, "", 30, 1), "a raid is planned")
	fast_forward(31)
	_check(MilitarySys.raid_active(w), "the raiders land")
	for q in w.squads:
		if q.side == 0:
			q.stance = Squad.Stance.ATTACK
		elif q.side == 1:
			g.cam.focus_tile(q.tile())
	await frames(4)
	await shot("6_landing")
	var days := 0
	var fighting: Squad = null
	while fighting == null and days < 200 and MilitarySys.raid_active(w):
		fast_forward(1)
		days += 1
		for q in w.squads:
			if q.side == 0 and q.state == Squad.State.FIGHT:
				fighting = q
	if fighting != null:
		g.cam.set_zoom_index(2)
		g.cam.focus_tile(fighting.tile())
		for k in 3:
			fast_forward(1)
			await frames(1)
		await shot("7_fight")
	g.hud.open_army()
	await shot("8_army_during")
	g.hud.close_top_window()
	days = 0
	while MilitarySys.raid_active(w) and days < 400:
		fast_forward(1)
		days += 1
	_check(w.raid.is_empty(), "the raid ends (%d days)" % days)
	g.cam.set_zoom_index(1)
	g.cam.focus_tile(s)
	await frames(10)
	await shot("9_after")
	print("battle: repelled %d, troops left %d, walls %d" % [w.raids_repelled, w.troops(), w.wall_count()])


# =======================================================================================
# Events, omens, officials, weather and seasons
# =======================================================================================

## Keeps chance events and calamities out of a scenario that is about something else.
func _calm() -> void:
	if main.game == null:
		return
	var w: World = main.game.world
	w.event_cd = 9999
	w.disaster_cd = 9999


func _decision_dialog() -> Dialog:
	for c in main.ui.get_children():
		if c.has_meta("decision") and not c.is_queued_for_deletion():
			return c as Dialog
	return null


func _buttons_in(n: Node, out: Array[Button]) -> void:
	for c in n.get_children():
		if c is Button and (c as Button).is_visible_in_tree():
			out.append(c)
		_buttons_in(c, out)


## Clicks the n-th button that can be pressed inside a dialog's body.
func _press_in(d: Dialog, n: int) -> bool:
	if d == null:
		return false
	var list: Array[Button] = []
	_buttons_in(d.body, list)
	var k := 0
	for b in list:
		if b.disabled:
			continue
		if k == n:
			await _click(_centre(b))
			return true
		k += 1
	return false


func _expressions() -> void:
	Lang.locale = "ko"
	UI.reset_theme()
	main.ui.theme = UI.build_theme()
	await _start("harbor",828)
	var g: Game = main.game
	g.set_speed_index(0)
	var w := g.world
	var options := {"new_seed":"neutral","bumper_harvest":"pleased","drought":"worried","workshop_fire":"alert","court_inspector":"resolved"}
	for id: String in options:
		EventSys.raise_event(w,id)
		await get_tree().create_timer(0.3).timeout
		var letter := _decision_dialog()
		_check(letter != null,id+" letter")
		if letter == null:
			continue
		var face := letter.find_child("ReaderPortrait",true,false) as TextureRect
		_check(face!=null and face.get_meta("expression","")==options[id],id+" expression")
		await shot(options[id])
		_check(await _press_in(letter,0),id+" choice")
		await get_tree().create_timer(0.4).timeout
		var reply := _decision_dialog()
		if reply!=null:
			var answer := reply.find_child("ReaderPortrait",true,false) as TextureRect
			_check(answer==null or not answer.has_node("PreviousExpression"),id+" fade completed")
			await shot(options[id]+"_reply")
			await _press_in(reply,0)
			await frames(5)
		_check(_decision_dialog()==null,id+" dismissed")
	print("Expression UI failures ",_fails)


func _letters() -> void:
	var cases := {"korea_silla": "silla_tang_quarter", "china_ming": "ming_rival_missions", "japan_edo": "edo_chinese_junks"}
	for locale in Lang.ORDER:
		Lang.locale = locale
		UI.reset_theme()
		for id: String in cases:
			var tag := locale + "_" + id
			var w := Scenario.new_game({"setting": id, "city": Lang.t(SettingDB.city_key(id)), "seed": 828, "size": 100})
			main.start_world(w)
			main.game.set_speed_index(0)
			await frames(5)
			EventSys.raise_event(w, cases[id])
			var state := w.rng.state
			await frames(12)
			var d := _decision_dialog()
			_check(d != null and w.rng.state == state, tag + " no random draw in preview")
			if d == null:
				continue
			var count := 0
			for c: Dictionary in EventDB.get_event(cases[id]).choices:
				count += c.outcomes.size()
			var lines := d.body.find_children("Forecast*", "HBoxContainer", true, false)
			_check(lines.size() == count, tag + " all branches visible")
			var fits := get_viewport().get_visible_rect().encloses(d.frame.get_global_rect())
			for line: Control in lines:
				fits = fits and line.get_parent().get_parent().get_global_rect().encloses(line.get_global_rect())
			_check(fits, tag + " bounds")
			await shot(tag)
			await _press_in(d, 0)
			await frames(10)
			_check(w.decision.is_empty(), tag + " clicked decision")
			if locale == "ko":
				await shot(tag + "_result")
			await _press_in(d, 0)
			await frames(5)
			_check(_decision_dialog() == null, tag + " closed report")


func _affairs() -> void:
	var w := _district_world()
	main.start_world(w)
	await frames(4)
	_calm()
	var g: Game = main.game
	var o := _district_at
	if o.x < 0:
		_fails += 1
		return
	fast_forward(40)
	g.cam.set_zoom_index(2)
	g.cam.focus_tile(o + DISTRICT / 2)
	await frames(45)

	# A chance event, answered with the mouse.
	var id := EventSys.pick(w)
	_check(id != "", "an event is ready for this town (%s)" % id)
	EventSys.raise_event(w, id)
	await frames(8)
	var d := _decision_dialog()
	_check(d != null, "the question appears on screen")
	await shot("01_event")
	_check(await _press_in(d, 0), "a choice can be clicked")
	await frames(6)
	_check(w.decision.is_empty(), "the click answers it")
	await shot("02_outcome")
	await _press_in(d, 0)
	await frames(10)
	_check(_decision_dialog() == null, "and the report closes")

	# An omen, a preparation, and the storm itself.
	DisasterSys.start(w, "typhoon")
	await frames(8)
	d = _decision_dialog()
	_check(d != null, "an omen asks what to do")
	await shot("03_omen")
	var money := w.money
	await _press_in(d, 0)
	await frames(6)
	_check(w.money < money and float(w.disaster.get("factor", 1.0)) < 1.0, "preparing is paid for")
	await _press_in(d, 0)
	await frames(10)
	fast_forward(13)
	_check(w.disaster.is_empty() and w.weather == "storm", "the typhoon arrives (%s)" % w.weather)
	await frames(150)
	await shot("04_storm")

	# The year turns.
	g.cam.set_zoom_index(1)
	g.cam.focus_tile(o + DISTRICT / 2)
	w.month = 1
	DisasterSys.set_weather(w, "snow", 6)
	await frames(200)
	await shot("05_winter")
	g.cam.set_zoom_index(2)
	await frames(30)
	await shot("06_winter_close")
	w.month = 10
	DisasterSys.set_weather(w, "clear", 0)
	await frames(200)
	await shot("07_autumn")
	w.month = 4
	DisasterSys.set_weather(w, "rain", 6)
	await frames(200)
	await shot("08_spring_rain")
	w.month = 6
	DisasterSys.set_weather(w, "clear", 0)
	await frames(120)

	# Officials.
	g.hud.open_officers()
	await frames(6)
	await shot("09_candidates")
	var win: Dialog = g.hud._windows.back()
	var list: Array[Button] = []
	_buttons_in(win.body, list)
	_check(list.size() >= 3, "each candidate has a hire button (%d)" % list.size())
	money = w.money
	await _click(_centre(list[0]))
	await frames(6)
	_check(w.officers.size() == 1 and w.money < money, "a click hires the first candidate")
	if not w.candidates.is_empty():
		OfficerSys.hire(w, int(w.candidates[0]["id"]))
	if not w.candidates.is_empty():
		OfficerSys.hire(w, int(w.candidates[0]["id"]))
	var posts := ["admin", "army", "rites"]
	for i in mini(posts.size(), w.officers.size()):
		OfficerSys.appoint(w, int(w.officers[i]["id"]), posts[i])
	_check(w.bonus("admin") > 0.0, "an appointed official lifts the tax take")
	await frames(45)
	await shot("10_officials")
	g.hud.close_top_window()
	await frames(4)

	# A hand in the treasury.
	if not w.officers.is_empty():
		EventSys.ask(w, {"kind": "officer", "id": "embezzle", "oid": int(w.officers[0]["id"]), "amount": 180})
		await frames(8)
		d = _decision_dialog()
		_check(d != null, "embezzlement is brought before the player")
		await shot("11_embezzle")
		var n := w.officers.size()
		await _press_in(d, 0)
		await frames(6)
		_check(w.officers.size() == n - 1, "the culprit is dismissed")
		await _press_in(d, 0)
		await frames(10)

	# Trends.
	_calm()
	fast_forward(30 * 14)
	await frames(3)
	for step in 4:
		var pending := _decision_dialog()
		if pending == null:
			break
		await _press_in(pending,0)
		await frames(6)
	_check(_decision_dialog() == null,"trends visible after outstanding correspondence")
	g.hud.open_graphs()
	await frames(8)
	await shot("12_graphs")
	g.hud.close_top_window()
	await frames(4)
