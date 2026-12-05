class_name Game
extends Node2D
## One running city: owns the simulation, the map view, the camera and the HUD, and
## advances the simulation at the chosen speed.

signal menu_requested
signal saved(slot: String)

const MAX_STEPS_PER_FRAME := 60

var world: World
var map: MapView
var cam: MapCamera
var tools: BuildTools
var hud: Hud

var speed_index: int = 1
var last_speed_index: int = 1
## Set while a modal window (menu, save dialog) is open: the simulation stands still.
var modal: bool = false
var selected_building: Building
var selected_walker: Walker

var _acc: float = 0.0
var _months_since_autosave: int = 0


func _init(w: World) -> void:
	world = w


func _ready() -> void:
	map = MapView.new()
	add_child(map)
	map.bind(world)
	cam = MapCamera.new()
	add_child(cam)
	cam.set_map(world.w, world.h)
	cam.edge_scroll = Settings.edge_scroll
	cam.make_current()
	tools = BuildTools.new(self)
	add_child(tools)
	hud = Hud.new(self)
	add_child(hud)
	world.month_passed.connect(_on_month)
	go_to_city()


func go_to_city() -> void:
	var t := world.start
	for b: Building in world.buildings.values():
		if b.def_id == "office":
			t = Vector2i(b.x + 1, b.y + 1)
			break
	cam.focus_tile(t)


# =======================================================================================
# Time
# =======================================================================================

func speed() -> int:
	return Balance.SPEEDS[speed_index]


func set_speed_index(i: int) -> void:
	i = clampi(i, 0, Balance.SPEEDS.size() - 1)
	if i == speed_index:
		return
	if i != 0:
		last_speed_index = i
	speed_index = i
	if hud != null:
		hud.refresh_speed()


func toggle_pause() -> void:
	set_speed_index(last_speed_index if speed_index == 0 else 0)


func _process(delta: float) -> void:
	if modal or speed() == 0:
		map.alpha = minf(_acc, 1.0)
		return
	_acc += minf(delta, 0.1) * speed() * Balance.TICKS_PER_SECOND
	var steps := 0
	while _acc >= 1.0 and steps < MAX_STEPS_PER_FRAME:
		world.step()
		_acc -= 1.0
		steps += 1
	if _acc > 1.0:
		_acc = 1.0
	map.alpha = _acc


func _on_month() -> void:
	_months_since_autosave += 1
	if _months_since_autosave >= Settings.autosave_months and Settings.autosave_months > 0:
		_months_since_autosave = 0
		autosave()


func autosave() -> void:
	var slot := SaveStore.next_autosave_slot()
	if SaveStore.save_world(slot, world, Lang.t("save.autosave"), minimap_image()):
		saved.emit(slot)


func minimap_image() -> Image:
	return Minimap.render(world)


# =======================================================================================
# Selection
# =======================================================================================

func select_building(b: Building) -> void:
	selected_building = b
	selected_walker = null
	map.selected_walker = null
	tools.refresh()
	hud.show_selection()


func select_walker(wk: Walker) -> void:
	selected_walker = wk
	selected_building = null
	map.selected_walker = wk
	tools.refresh()
	hud.show_selection()


func clear_selection() -> void:
	if selected_building == null and selected_walker == null:
		return
	map.selected_walker = null
	selected_building = null
	selected_walker = null
	tools.refresh()
	hud.show_selection()


# =======================================================================================
# Input
# =======================================================================================

func _unhandled_input(event: InputEvent) -> void:
	if modal:
		return
	if cam.handle_input(event):
		if event is InputEventMouse:
			tools.pointer_moved((event as InputEventMouse).position)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		tools.pointer_moved((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				tools.press(mb.position)
			else:
				tools.release(mb.position)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			if not cam.drag_was_pan():
				cancel()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if _key(event as InputEventKey):
			get_viewport().set_input_as_handled()


## Right click / Esc: drop the drag, then the tool, then the selection, then open the menu.
func cancel(open_menu: bool = false) -> void:
	if tools.cancel():
		return
	if selected_building != null or selected_walker != null:
		clear_selection()
		return
	if hud.close_top_window():
		return
	if open_menu:
		menu_requested.emit()


func _key(k: InputEventKey) -> bool:
	match k.keycode:
		KEY_ESCAPE:
			cancel(true)
		KEY_SPACE, KEY_P:
			toggle_pause()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			set_speed_index(k.keycode - KEY_1 + 1)
		KEY_EQUAL, KEY_KP_ADD:
			set_speed_index(maxi(1, speed_index + 1))
		KEY_MINUS, KEY_KP_SUBTRACT:
			set_speed_index(maxi(1, speed_index - 1))
		KEY_PAGEUP:
			cam.zoom_step(1)
		KEY_PAGEDOWN:
			cam.zoom_step(-1)
		KEY_HOME:
			go_to_city()
		KEY_R:
			tools.set_road(Terrain.ROAD_DIRT)
		KEY_H:
			tools.set_build("house")
		KEY_X, KEY_DELETE:
			tools.set_demolish()
		KEY_Z:
			if k.ctrl_pressed:
				tools.undo()
			else:
				return false
		KEY_F5:
			var slot := "quick"
			if SaveStore.save_world(slot, world, Lang.t("save.quick"), minimap_image()):
				saved.emit(slot)
				hud.toast(Lang.t("save.done"))
		_:
			return false
	return true
