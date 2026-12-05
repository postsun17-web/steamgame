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
	img.save_png(path)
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
		"input":
			await _scenario_input()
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
	get_tree().quit(1 if _fails > 0 else 0)


func _start(kind: String = "harbor", sd: int = 4242) -> void:
	main.start_new({"seed": sd, "map_kind": kind, "size": 120, "city": Lang.t("city.cheonghaejin")})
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
	var hud_scale: float = main.game.hud.root.ui_scale
	return c.get_global_rect().get_center() * hud_scale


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
	var plus: Control = null
	for c in hud._windows[0].body.get_child(0).get_children():
		if c is Button and (c as Button).text == "+":
			plus = c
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
