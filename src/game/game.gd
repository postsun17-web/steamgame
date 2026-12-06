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
var selected_squad: Squad
var selected_ship := -1

var _acc: float = 0.0
var _months_since_autosave: int = 0
var _night_skip: Button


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
	map.festival.changed.connect(_night_controls)
	world.month_passed.connect(_on_month)
	world.squad_removed.connect(func(s: Squad) -> void:
		if s == selected_squad:
			clear_selection())
	world.fx.connect(_on_fx)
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
	if map.festival.active:
		if not is_instance_valid(_night_skip):
			_night_controls(true)
		_night_skip.visible = not modal and tools.mode == BuildTools.Mode.SELECT and map.overlay=="none"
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


func _night_controls(active: bool) -> void:
	if is_instance_valid(_night_skip):
		_night_skip.queue_free()
	_night_skip = null
	if not active:
		return
	var text := Lang.t("festival.night")+"    ·    "+Lang.t("festival.skip")+"   Esc"
	_night_skip = UI.button(text,map.festival.skip)
	_night_skip.name = "SkipFestivalNight"
	_night_skip.add_theme_color_override("font_color",UI.GOLD)
	_night_skip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_night_skip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_night_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_night_skip.offset_bottom = -96
	hud.root.add_child(_night_skip)


func _on_month() -> void:
	_months_since_autosave += 1
	if _months_since_autosave >= Settings.autosave_months and Settings.autosave_months > 0:
		_months_since_autosave = 0
		autosave()


func autosave() -> void:
	var slot := SaveStore.next_autosave_slot()
	if SaveStore.save_world(slot, world, Lang.t("save.autosave"), minimap_image()):
		saved.emit(slot)
	else:
		_save_error("save.autosave")


func _save_error(label: String) -> void:
	hud.toast(Lang.t(label) + " · " + Lang.t("save.failed"), 5.0)
	Sfx.play("error")


func minimap_image() -> Image:
	return Minimap.render(world)


# =======================================================================================
# Selection
# =======================================================================================

func select_building(b: Building) -> void:
	selected_ship = -1
	selected_building = b
	selected_squad = null
	map.army.selected = null
	selected_walker = null
	map.selected_walker = null
	tools.refresh()
	hud.show_selection()


func select_walker(wk: Walker) -> void:
	selected_ship = -1
	selected_walker = wk
	selected_squad = null
	map.army.selected = null
	selected_building = null
	map.selected_walker = wk
	tools.refresh()
	hud.show_selection()


func select_ship(id: int) -> void:
	clear_selection()
	selected_ship = id
	hud.show_selection()


func clear_selection() -> void:
	if selected_building == null and selected_walker == null and selected_squad == null and selected_ship < 0:
		return
	selected_ship = -1
	map.selected_walker = null
	map.army.selected = null
	selected_squad = null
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
				if tools.mode == BuildTools.Mode.SELECT and selected_squad != null and selected_squad.side == 0:
					order_squad(Iso.to_tile(cam.screen_to_map(mb.position)))
				else:
					cancel()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if _key(event as InputEventKey):
			get_viewport().set_input_as_handled()


## Right click / Esc: drop the drag, then the tool, then the selection, then open the menu.
func cancel(open_menu: bool = false) -> void:
	if tools.cancel():
		return
	if selected_building != null or selected_walker != null or selected_squad != null or selected_ship >= 0:
		clear_selection()
		return
	if hud.close_top_window():
		return
	if open_menu:
		menu_requested.emit()


func _key(k: InputEventKey) -> bool:
	match k.keycode:
		KEY_ESCAPE:
			if map.festival.active and tools.mode == BuildTools.Mode.SELECT and map.overlay=="none":
				map.festival.skip()
			else:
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
		KEY_J, KEY_F1:
			get_parent().call("open_journal")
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
				hud.toast(Lang.t("save.done"))
				saved.emit(slot)
			else:
				_save_error("save.quick")
		_:
			return false
	return true


# =======================================================================================
# Soldiers
# =======================================================================================

func select_squad(s: Squad) -> void:
	selected_ship = -1
	selected_squad = s
	selected_building = null
	selected_walker = null
	map.selected_walker = null
	map.army.selected = s
	tools.refresh()
	hud.show_selection()


## Sends the selected company to stand at a tile.
func order_squad(t: Vector2i) -> void:
	var s := selected_squad
	if s == null or s.dead or s.side != 0:
		return
	if MilitarySys.order_move(world, s, t):
		map.army.ping(s.post)
		Sfx.play("select")
	else:
		Sfx.play("error")
		hud.toast(Lang.t("notice.cant_reach"))


const FX_SOUND := {"arrow": "arrow", "gun": "gun", "clash": "clash", "fall": "fall", "ram": "demolish", "raze": "collapse", "fire": "ignite"}


func _on_fx(kind: String, a: Vector2, _b: Vector2) -> void:
	# Only what the player can see makes a noise.
	var p := map.to_global(Iso.ground(a.x + 0.5, a.y + 0.5))
	var vis := get_viewport().get_visible_rect()
	var sp := get_viewport().get_canvas_transform() * p
	if not vis.grow(120.0).has_point(sp):
		return
	Sfx.play(str(FX_SOUND.get(kind, "clash")), -8.0, 0.18)
