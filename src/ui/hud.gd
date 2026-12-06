class_name Hud
extends CanvasLayer
## In-game interface: top bar (city, resources, date, speed), notices on the left,
## minimap and city buttons on the right, build menu along the bottom, and the info
## panel for whatever is selected.

signal city_policy_changed

const CivicWindow = preload("res://src/ui/civic_window.gd")
const DistrictWindow = preload("res://src/ui/district_window.gd")
const BuildEmblems = preload("res://src/ui/build_emblems.gd")
const MENU_CATS := MenuData.CATS
const NOTICE_SECONDS := 28.0
const MAX_NOTICES := 6
const KIND_COLOR := {"good": UI.GREEN, "warn": UI.YELLOW, "bad": UI.RED, "info": UI.PAPER}

var game: Game
var root: UiRoot

var _stat: Dictionary = {}
var _date: Label
var _season: TextureRect
var _rail: PanelContainer
var _commands: VBoxContainer
var _inspector_scroll: ScrollContainer
var _selected_key := 0
var _city: Label
var _speed_btns: Array[Button] = []
var _notices: VBoxContainer
var _bar: PanelContainer
var _cat_btns: Dictionary = {}
var _sub: PanelContainer
var _sub_layout: BoxContainer
var _sub_row: HBoxContainer
var _sub_desc: Label
var _open_cat: String = ""
var _sel: PanelContainer
var _sel_body: VBoxContainer
var _hint: PanelContainer
var _hint_label: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_left: float = 0.0
var _mini: MinimapView
var _overlay_btn: OptionButton
var _mission_btn: Button
var _army_btn: Button
var _row3: HBoxContainer
var _windows: Array[Dialog] = []
var _window_refresh: Dictionary = {}
var _tick: float = 0.0
var _slow: float = 0.0
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_wk: Walker
var _bubble_left: float = -4.0

const BUBBLE_SECONDS := 4.5
const BUBBLE_GAP := 6.0


func _init(g: Game) -> void:
	game = g
	layer = 10


func _ready() -> void:
	root = UiRoot.new()
	add_child(root)
	_build()
	game.world.notice.connect(_on_notice)
	game.tools.tool_changed.connect(_on_tool_changed)
	game.tools.hint.connect(_on_hint)
	Lang.changed.connect(rebuild)


func world() -> World:
	return game.world


func rebuild() -> void:
	for d in _windows:
		if is_instance_valid(d):
			d.queue_free()
	_windows.clear()
	_window_refresh.clear()
	UI.clear(root)
	_stat.clear()
	_speed_btns.clear()
	_cat_btns.clear()
	_open_cat = ""
	_build()
	show_selection()


# =======================================================================================
# Construction of the interface
# =======================================================================================

func _build() -> void:
	_build_top()
	_build_right()
	_build_left()
	_build_bottom()
	_build_floating()
	refresh_speed()
	_refresh_top()


func _stat_item(parent: Node, id: String, icon_name: String, tip_key: String, min_w: float) -> void:
	var action := open_finance if id == "money" else (open_graphs if id == "mood" else open_stats)
	var box := UI.button("",action)
	box.name = "Resource_"+id
	box.flat = true
	box.tooltip_text = Lang.t(tip_key)
	box.set_meta("label",Lang.t(tip_key))
	box.icon = UI.Folio.sign_texture(icon_name)
	box.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	box.custom_minimum_size = Vector2(min_w+35,34)
	var l := UI.label("0", 16)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.offset_left = 38
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	box.add_child(l)
	_stat[id] = l
	parent.add_child(box)


func _build_top() -> void:
	var top := UI.panel("bar", 4)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(top)
	var h := UI.hbox(4)
	top.add_child(h)
	var menu := UI.button(Lang.t("hud.menu"), func() -> void: game.menu_requested.emit(), 70)
	menu.tooltip_text = "Esc"
	h.add_child(menu)
	var stamp := UI.icon_rect(UI.Folio.seal(Assets.skin,SettingDB.era_of(world().setting_id)),Vector2(32,32))
	h.add_child(stamp)
	_city = UI.heading(world().city_name, 18)
	_city.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_city.custom_minimum_size.x = 90
	_city.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_city.tooltip_text = Lang.t(SettingDB.name_key(world().setting_id))+" · "+world().city_name
	_city.mouse_filter = Control.MOUSE_FILTER_STOP
	h.add_child(_city)
	h.add_child(VSeparator.new())
	_stat_item(h, "money", "coin", "hud.money", 70)
	_stat_item(h, "pop", "pop", "hud.pop", 90)
	_stat_item(h, "food", "food", "hud.food", 50)
	_stat_item(h, "mood", "mood", "hud.mood", 34)
	_stat_item(h, "wood", "wood", "hud.wood", 40)
	_stat_item(h, "stone", "stone", "hud.stone", 40)
	h.add_child(VSeparator.new())
	_season = UI.icon_rect(UI.Folio.sign_texture("spring"),Vector2(24,24))
	h.add_child(_season)
	_date = UI.label("", 15, UI.GOLD)
	_date.custom_minimum_size.x = 145
	_date.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_date.mouse_filter = Control.MOUSE_FILTER_STOP
	_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(_date)
	var sp := UI.hbox(2)
	h.add_child(sp)
	for i in Balance.SPEEDS.size():
		var caption := "||" if i == 0 else "%d×" % Balance.SPEEDS[i]
		var b := UI.button(caption, game.set_speed_index.bind(i))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(38, 28)
		b.tooltip_text = Lang.t("hud.pause") if i == 0 else Lang.t("hud.speed", [str(Balance.SPEEDS[i])])
		sp.add_child(b)
		_speed_btns.append(b)


func _command(b: Button, glyph: String) -> Button:
	b.icon = UI.Folio.sign_texture(glyph)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",22)
	b.add_theme_constant_override("h_separation",4)
	b.add_theme_font_size_override("font_size",14)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.custom_minimum_size = Vector2(119,32)
	b.tooltip_text = b.text
	var idle := UI.surface(UI.lacquer().lerp(UI.accent(),0.065),Color(UI.GOLD,0.21),5,7)
	idle.set_border_width_all(0)
	idle.border_width_bottom = 1
	b.add_theme_stylebox_override("normal",idle)
	return b


func _build_right() -> void:
	var p := UI.panel("panel", 6)
	_rail = p
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -6
	p.offset_top = 61
	root.add_child(p)
	var v := UI.vbox(6)
	p.add_child(v)
	_mini = MinimapView.new(game)
	v.add_child(_mini)
	var row := UI.hbox(4)
	v.add_child(row)
	var zo := UI.button("−", func() -> void: game.cam.zoom_step(-1))
	zo.tooltip_text = Lang.t("hud.zoom_out")
	zo.custom_minimum_size = Vector2(34, 28)
	row.add_child(zo)
	var zi := UI.button("+", func() -> void: game.cam.zoom_step(1))
	zi.tooltip_text = Lang.t("hud.zoom_in")
	zi.custom_minimum_size = Vector2(34, 28)
	row.add_child(zi)
	var home := UI.button(Lang.t("hud.go_city"), game.go_to_city)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home.tooltip_text = "Home"
	row.add_child(home)
	_commands = UI.vbox(3)
	v.add_child(_commands)
	var local := _civic_button("CivicOpen")
	local.icon = UI.crest()
	local.add_theme_stylebox_override("normal",UI.surface(UI.lacquer().lerp(UI.accent(),0.14),Color(UI.GOLD,0.62),5,8))
	_commands.add_child(local)
	var row2 := UI.hbox(3)
	_commands.add_child(row2)
	var st := _command(UI.button(Lang.t("hud.stats"), open_stats),"city")
	st.name = "CityOverview"
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(st)
	var fin := _command(UI.button(Lang.t("hud.finance"), open_finance),"coin")
	fin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(fin)
	_row3 = UI.hbox(3)
	_commands.add_child(_row3)
	_row3.add_child(_command(UI.button(Lang.t("hud.labor"),open_labor),"labor"))
	var off_btn := _command(UI.button(Lang.t("hud.officers"), open_officers),"officer")
	_row3.add_child(off_btn)
	var row4 := UI.hbox(3)
	_commands.add_child(row4)
	_army_btn = _command(UI.button(Lang.t("hud.army"), open_army),"army")
	row4.add_child(_army_btn)
	var trade_btn := _command(UI.button(Lang.t("hud.trade"), open_world),"trade")
	row4.add_child(trade_btn)
	var row5 := UI.hbox(3)
	_commands.add_child(row5)
	row5.add_child(_command(UI.button(Lang.t("stats.graphs"), open_graphs),"graphs"))
	var journal := UI.button(Lang.t("journal.title"), func() -> void: game.get_parent().call("open_journal"))
	row5.add_child(_command(journal,"journal"))
	_mission_btn = null
	if world().mission != "":
		_mission_btn = UI.button(Lang.t("hud.mission"), open_mission)
		_mission_btn.add_theme_color_override("font_color", UI.GOLD)
		_commands.add_child(_mission_btn)
	_overlay_btn = OptionButton.new()
	_overlay_btn.focus_mode = Control.FOCUS_NONE
	_overlay_btn.tooltip_text = Lang.t("hud.overlay")
	for i in MapView.OVERLAYS.size():
		_overlay_btn.add_item(Lang.t("overlay." + MapView.OVERLAYS[i]), i)
	_overlay_btn.selected = maxi(0, MapView.OVERLAYS.find(game.map.overlay))
	_overlay_btn.item_selected.connect(func(i: int) -> void:
		Sfx.play("click")
		_show_overlay(MapView.OVERLAYS[i]))
	v.add_child(_overlay_btn)


func _show_overlay(id: String) -> void:
	var index := MapView.OVERLAYS.find(id)
	if index >= 0:
		_overlay_btn.select(index)
		game.map.set_overlay(id)


func _build_left() -> void:
	_notices = UI.vbox(4)
	_notices.position = Vector2(8, 62)
	root.add_child(_notices)


func _road_icon() -> Texture2D:
	var at := AtlasTexture.new()
	at.atlas = Assets.roads_tex
	var c := AtlasLayout.road_cell(0, 5)
	at.region = Rect2(c.x * 64, c.y * 32, 64, 32)
	return at


func _menu_button(caption: String, tex: Texture2D, on_press: Callable, size: Vector2) -> Button:
	var b := UI.button(caption, on_press)
	b.icon = tex
	b.expand_icon = true
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_constant_override("icon_max_width", int(size.x - 12) if size.y > 70 else 48)
	b.add_theme_constant_override("h_separation", 1)
	var tint := UI.accent()
	var wood := UI.surface(UI.lacquer().lerp(Color("593627"),0.23),Color("957249"),3,3)
	wood.border_width_bottom = 2
	var inlay := UI.surface(UI.lacquer().lerp(tint,0.23),UI.GOLD,3,3)
	inlay.border_width_top = 3
	inlay.border_width_bottom = 2
	b.add_theme_color_override("font_pressed_color", Color("ffeb9e"))
	b.add_theme_color_override("font_hover_pressed_color", Color("ffeb9e"))
	b.add_theme_stylebox_override("normal",wood)
	b.add_theme_stylebox_override("pressed",inlay)
	b.add_theme_stylebox_override("hover_pressed",inlay)
	b.add_theme_stylebox_override("hover",UI.surface(UI.lacquer().lerp(tint,0.15),tint,3,3))
	b.tooltip_text = caption
	b.clip_text = true
	return b


func _build_bottom() -> void:
	_bar = UI.panel("bar", 4)
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -6
	root.add_child(_bar)
	var h := UI.hbox(5)
	_bar.add_child(h)
	for cat in MENU_CATS:
		if cat != "road" and BuildingDB.in_category(cat).is_empty():
			continue
		var tex := BuildEmblems.icon(cat,Assets.skin)
		var b := _menu_button(Lang.t("cat." + cat), tex, _pick_category.bind(cat), Vector2(84, 66))
		var entries := PackedStringArray()
		if cat == "road":
			for kind in ["road","paved","bridge"]:
				entries.append(Lang.t("tool."+kind))
		else:
			for d in BuildingDB.in_category(cat):
				entries.append(Lang.t(d.name_key()))
		while not entries.is_empty():
			b.tooltip_text += "\n" + " · ".join(entries.slice(0,3))
			entries = entries.slice(3)
		b.toggle_mode = true
		h.add_child(b)
		_cat_btns[cat] = b
	h.add_child(UI.gap(6))
	h.add_child(VSeparator.new())
	h.add_child(UI.gap(6))
	var undo := _menu_button(Lang.t("hud.undo"), BuildEmblems.icon("undo", Assets.skin), game.tools.undo, Vector2(84, 66))
	undo.tooltip_text += "   Ctrl+Z"
	h.add_child(undo)
	var dem := _menu_button(Lang.t("cat.demolish"), BuildEmblems.icon("demolish", Assets.skin), func() -> void:
		_close_sub()
		if game.tools.mode == BuildTools.Mode.DEMOLISH:
			game.tools.set_select()
		else:
			game.tools.set_demolish(), Vector2(84, 66))
	dem.toggle_mode = true
	dem.tooltip_text += "   X"
	h.add_child(dem)
	_cat_btns["demolish"] = dem

	_sub = UI.panel("panel", 6)
	_sub.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sub.offset_left = 6
	_sub.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub.offset_bottom = -86
	_sub.visible = false
	root.add_child(_sub)
	_sub_layout = BoxContainer.new()
	_sub_layout.add_theme_constant_override("separation", 8)
	_sub.add_child(_sub_layout)
	_sub_row = UI.hbox(4)
	_sub_layout.add_child(_sub_row)
	_sub_desc = UI.text("", 410, 14, UI.PAPER)
	_sub_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sub_layout.add_child(_sub_desc)


func _build_floating() -> void:
	_sel = UI.panel("panel", 8)
	_sel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_sel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sel.offset_right = -6
	_sel.offset_bottom = -86
	_sel.custom_minimum_size.x = 320
	_sel.visible = false
	root.add_child(_sel)
	_inspector_scroll = ScrollContainer.new()
	_inspector_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_inspector_scroll.custom_minimum_size.x = 318
	_sel.add_child(_inspector_scroll)
	_sel_body = UI.vbox(5)
	_sel_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_inspector_scroll.add_child(_sel_body)

	_hint = UI.panel("tip", 4)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.visible = false
	root.add_child(_hint)
	_hint_label = UI.label("", 14)
	_hint.add_child(_hint_label)

	_toast = UI.panel("tip", 8)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 60
	_toast.visible = false
	root.add_child(_toast)
	_toast_label = UI.label("", 16, UI.GOLD)
	_toast.add_child(_toast_label)

	_bubble = UI.panel("tip", 4)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	root.add_child(_bubble)
	root.move_child(_bubble, 0)
	_bubble_label = UI.label("", 13)
	_bubble.add_child(_bubble_label)
	_bubble_wk = null


# =======================================================================================
# Build menu
# =======================================================================================

func _pick_category(cat: String) -> void:
	# A closed palette must never leave the previous brush active on the map.
	var closing := cat == _open_cat
	if game.tools.mode != BuildTools.Mode.SELECT:
		game.tools.set_select()
	if closing:
		_close_sub()
	else:
		_toggle_cat(cat)


func _toggle_cat(cat: String) -> void:
	if _open_cat == cat:
		_close_sub()
		return
	_open_cat = cat
	for c in _cat_btns:
		(_cat_btns[c] as Button).set_pressed_no_signal(c == cat)
	UI.clear(_sub_row)
	_sub_desc.text = ""
	_sub_layout.vertical = cat != "housing"
	_sub_desc.custom_minimum_size.x = 304 if cat == "housing" else 410
	if cat == "road":
		_add_item(Terrain.ROAD_DIRT, Lang.t("tool.road"), Balance.ROAD_COST, _road_icon(), func() -> void: game.tools.set_road(Terrain.ROAD_DIRT), Lang.t("tool.road.desc"))
		_add_item(Terrain.ROAD_PAVED, Lang.t("tool.paved"), Balance.PAVED_ROAD_COST, _paved_icon(), func() -> void: game.tools.set_road(Terrain.ROAD_PAVED),
			Lang.t("tool.paved.desc", [Balance.PAVED_ROAD_STONE]),0,Balance.PAVED_ROAD_STONE)
		_add_item(Terrain.ROAD_BRIDGE, Lang.t("tool.bridge"), Balance.BRIDGE_COST, Assets.sprite("bridge_0"), func() -> void: game.tools.set_road(Terrain.ROAD_BRIDGE),
			Lang.t("tool.bridge.desc", [Balance.BRIDGE_WOOD]),Balance.BRIDGE_WOOD)
	else:
		for d in BuildingDB.in_category(cat):
			var sp := d.sprite + "_0"
			if d.farm != "":
				sp = d.sprite + "_2"
			_add_item(d.id, Lang.t(d.name_key()), world().cost_of(d), Assets.sprite(sp), game.tools.set_build.bind(d.id), describe_def(d),d.wood,d.stone)
	_sync_palette()
	_sub.visible = true
	_sub.reset_size()
	UI.reveal(_sub)


func _input(event: InputEvent) -> void:
	# Right-click still dismisses a construction palette when the pointer is over
	# its controls. Those controls consume the mouse event before Game normally sees it.
	if game.modal or not _sub or not _sub.visible or not event is InputEventMouseButton:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_RIGHT or mb.pressed:
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and (hovered == _sub or _sub.is_ancestor_of(hovered) or hovered == _bar or _bar.is_ancestor_of(hovered)):
		game.cancel()
		_close_sub()
		get_viewport().set_input_as_handled()


func _paved_icon() -> Texture2D:
	var at := AtlasTexture.new()
	at.atlas = Assets.roads_tex
	var c := AtlasLayout.road_cell(1, 5)
	at.region = Rect2(c.x * 64, c.y * 32, 64, 32)
	return at


func _add_item(id: Variant, caption: String, cost: int, tex: Texture2D, on_press: Callable, desc: String, wood: int = 0, stone: int = 0) -> void:
	var b := _menu_button("%s\n%s" % [caption, Lang.t("unit.coins", [cost])], tex, on_press, Vector2(112, 100))
	b.toggle_mode = true
	b.set_meta("tool_id",id)
	b.set_meta("description",caption+"  ·  "+desc)
	b.tooltip_text = caption+"\n"+desc if id is String else b.tooltip_text+"\n"+desc
	b.custom_minimum_size.x = clampf(ceilf(UI.font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+12,112,144)
	b.set_meta("costs",Vector3i(cost,wood,stone))
	b.mouse_entered.connect(func() -> void: _sub_desc.text = b.get_meta("description"))
	b.mouse_exited.connect(_sync_palette)
	_sub_row.add_child(b)


func _sync_palette() -> void:
	var t := game.tools
	for b: Button in _sub_row.get_children():
		var id: Variant = b.get_meta("tool_id")
		var picked: bool = t.mode == BuildTools.Mode.BUILD and id is String and id == t.def.id
		if t.mode == BuildTools.Mode.ROAD:
			picked = id is int and id == t.road_kind
		b.set_pressed_no_signal(picked)
		if picked or b.get_index() == 0:
			_sub_desc.text = b.get_meta("description")


func _close_sub() -> void:
	_open_cat = ""
	_sub.visible = false
	for c in _cat_btns:
		if c != "demolish":
			(_cat_btns[c] as Button).set_pressed_no_signal(false)


func _on_tool_changed() -> void:
	var t := game.tools
	(_cat_btns["demolish"] as Button).set_pressed_no_signal(t.mode == BuildTools.Mode.DEMOLISH)
	if t.mode in [BuildTools.Mode.SELECT,BuildTools.Mode.DEMOLISH,BuildTools.Mode.ORDER]:
		_close_sub()
	elif t.mode == BuildTools.Mode.BUILD and _open_cat != t.def.cat:
		_open_cat = ""
		_toggle_cat(t.def.cat)
	elif t.mode == BuildTools.Mode.ROAD and _open_cat != "road":
		_open_cat = ""
		_toggle_cat("road")
	if _sub.visible:
		_sync_palette()


## One paragraph describing a building type: cost, workers, upkeep and where it can go.
func describe_def(d: BuildingDef) -> String:
	var parts: Array[String] = []
	var cost := Lang.t("unit.coins", [world().cost_of(d)])
	if d.wood > 0:
		cost += " · " + Lang.t("info.wood_n", [d.wood])
	if d.stone > 0:
		cost += " · " + Lang.t("info.stone_n", [d.stone])
	parts.append(Lang.t("info.cost", [cost]))
	if d.workers > 0:
		parts.append(Lang.t("info.workers_need", [d.workers]))
	if d.upkeep > 0:
		parts.append(Lang.t("info.upkeep", [d.upkeep]))
	if d.consume != "":
		parts.append(Lang.t("info.uses", [Goods.name_key(d.consume), d.consume_n]))
	if d.supply != "":
		parts.append(Lang.t("info.supply", [Goods.name_key(d.supply), d.supply_n]))
	var s := Lang.t(d.desc_key()) + "\n" + "  ·  ".join(parts)
	if d.place != "land":
		s += "\n" + Lang.t("place." + d.place)
	return s


# =======================================================================================
# Per-frame refresh
# =======================================================================================

func _process(delta: float) -> void:
	_tick += delta
	_slow += delta
	if _tick >= 0.2:
		_tick = 0.0
		_refresh_top()
	var bar_off := -(_bar.size.y + 12.0)
	if _sub.visible:
		var anchor: Button = _cat_btns[_open_cat]
		var centre := root.to_ui(anchor.get_global_rect().get_center()).x
		_sub.position = Vector2(clampf(centre-_sub.size.x/2,6.0,maxf(6.0,root.size.x-_sub.size.x-6.0)),root.size.y+bar_off-_sub.size.y).round()
	if _sel.visible:
		var available := root.size.y + bar_off - _rail.offset_top - 44
		var desired := _sel_body.get_combined_minimum_size().y
		_commands.visible = desired + _commands.get_combined_minimum_size().y + 226 < available
		var room := maxf(96,available-_rail.get_combined_minimum_size().y)
		_inspector_scroll.custom_minimum_size.y = minf(desired,room)
		_sel.reset_size()
		_rail.reset_size()
		_sel.position = Vector2(root.size.x-6-_sel.size.x,root.size.y+bar_off-_sel.size.y).round()
		_rail.position.x = roundf(root.size.x-6-_rail.size.x)
	if _slow >= 0.5 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_slow = 0.0
		_refresh_selection()
		for d in _window_refresh.keys():
			if is_instance_valid(d):
				(_window_refresh[d] as Callable).call()
			else:
				_window_refresh.erase(d)
	_update_bubble(delta)
	# Notices fade out after a while.
	for n in _notices.get_children():
		var left: float = n.get_meta("ttl", 0.0) - delta
		n.set_meta("ttl", left)
		if left <= 0.0:
			n.queue_free()
		elif left < 1.5:
			(n as Control).modulate.a = left / 1.5
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left / 0.6, 0.0, 1.0)
		if _toast_left <= 0.0:
			_toast.visible = false
	# Cost / error hint follows the mouse while it is over the map.
	if _hint_label.text != "" and get_viewport().gui_get_hovered_control() == null:
		_hint.visible = true
		_hint.reset_size()
		var m := root.to_ui(get_viewport().get_mouse_position()) + Vector2(20, 22)
		m.x = minf(m.x, root.size.x - _hint.size.x - 4)
		m.y = minf(m.y, root.size.y - _hint.size.y - 4)
		_hint.position = m
	else:
		_hint.visible = false


func _refresh_top() -> void:
	var w := world()
	_season.texture = UI.Folio.sign_texture(["spring","summer","autumn","winter"][w.season()])
	if _sub.visible:
		for b: Button in _sub_row.get_children():
			var need: Vector3i = b.get_meta("costs")
			var shortfall: Array[String] = []
			if not w.can_afford(need.x,need.y,need.z):
				for item in [["money",need.x-w.money],["wood",need.y-w.stock("wood")],["stone",need.z-w.stock("stone")]]:
					if item[1] > 0:
						shortfall.append(Lang.t("hud."+item[0])+" −"+str(item[1]))
			if not b.has_meta("base_tip"):
				b.set_meta("base_tip",b.tooltip_text)
			b.tooltip_text = str(b.get_meta("base_tip"))+("\n"+", ".join(shortfall) if not shortfall.is_empty() else "")
			b.add_theme_color_override("font_color",UI.RED if not shortfall.is_empty() else UI.PAPER)
	_set_stat("money", Lang.num(w.money), UI.RED if w.money < 0 else UI.PAPER)
	_set_stat("pop", "%s / %s" % [Lang.num(w.pop), Lang.num(maxi(w.housing_cap, w.pop))], UI.PAPER)
	var food := w.food_total()
	var months := float(food) / maxf(1.0, w.pop * Balance.FOOD_PER_PERSON_MONTH)
	_set_stat("food", Lang.num(food), UI.RED if months < 1.0 else UI.PAPER)
	var mood := int(w.sentiment)
	_set_stat("mood", str(mood), UI.RED if mood < 35 else (UI.GREEN if mood >= 70 else UI.PAPER))
	_set_stat("wood", Lang.num(w.stock("wood")), UI.PAPER)
	_set_stat("stone", Lang.num(w.stock("stone")), UI.PAPER)
	var when := "%s · %s" % [Lang.date(w.year, w.month), Lang.season_name(w.season())]
	if w.weather != "clear":
		when += " · " + Lang.t("weather." + w.weather)
	_date.text = when
	_date.tooltip_text = when
	_date.custom_minimum_size.x = clampf(_date.get_theme_font("font").get_string_size(when,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+4,145,220)
	if _army_btn != null:
		var alarm := MilitarySys.raid_active(w) or bool(w.raid.get("warned", false))
		_army_btn.add_theme_color_override("font_color", UI.RED if alarm else UI.PAPER)
	if _mission_btn != null:
		var total := MissionSys.goals(w).size()
		_mission_btn.text = "%s  %d/%d" % [Lang.t("hud.mission"), MissionSys.met_count(w), total]


func _set_stat(id: String, value: String, color: Color) -> void:
	var l: Label = _stat.get(id)
	if l == null:
		return
	l.text = value
	var b := l.get_parent() as Button
	var history := world().history
	var key := "sent" if id == "mood" else id
	b.tooltip_text = str(b.get_meta("label")) + "   " + value
	if id == "food":
		var depot := world().food_stock()
		b.tooltip_text += "\n"+Lang.t("voice.food",[depot,world().food_total()-depot,world().stock("rice")])
	if not history.is_empty() and history.back().has(key):
		var now := int(world().sentiment) if id == "mood" else (world().food_total() if id == "food" else int(world().get(id)))
		var delta := now-int(history.back()[key])
		b.tooltip_text += "\n"+Lang.t("folio.since_month")+"  "+_signed(delta)
	var width := l.get_theme_font("font").get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	l.add_theme_font_size_override("font_size",clampi(int(16*(b.custom_minimum_size.x-35)/maxf(1,width)),12,16))
	l.add_theme_color_override("font_color", color)


func refresh_speed() -> void:
	for i in _speed_btns.size():
		_speed_btns[i].set_pressed_no_signal(i == (0 if game.modal else game.speed_index))


func _on_hint(text: String, ok: bool) -> void:
	_hint_label.text = text
	_hint_label.add_theme_color_override("font_color", UI.PAPER if ok else UI.RED)


func toast(text: String, seconds: float = 2.5) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast.reset_size()
	_toast_left = seconds


# =======================================================================================
# Notices
# =======================================================================================

func _on_notice(kind: String, key: String, args: Array, tile: Vector2i) -> void:
	var text := Lang.t(key, args)
	# The same message again just renews the existing line.
	for n in _notices.get_children():
		if n.get_meta("text", "") == text and (n.get_meta("tile",Vector2i(-1,-1)) == tile or kind == "good"):
			var count := int(n.get_meta("count",1))+1
			n.set_meta("count",count)
			(n as Button).text = text+"  ×"+str(count)
			n.set_meta("ttl", NOTICE_SECONDS)
			(n as Control).modulate.a = 1.0
			return
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	var col: Color = KIND_COLOR.get(kind, UI.PAPER)
	var flag := UI.surface(UI.lacquer().darkened(0.2), col, 7, 12)
	flag.set_border_width_all(0)
	flag.border_width_left = 3
	b.add_theme_stylebox_override("normal", flag)
	if tile.x < 0:
		b.add_theme_stylebox_override("hover", flag)
		b.add_theme_stylebox_override("pressed", flag)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", col.lightened(0.3))
	b.set_meta("ttl", NOTICE_SECONDS)
	b.set_meta("text", text)
	b.set_meta("tile",tile)
	if tile.x >= 0:
		b.tooltip_text = Lang.t("hud.notice_go")
		if key == "notice.fire_risk":
			b.tooltip_text = Lang.t("folio.place", ["b.firehouse"])
			b.pressed.connect(func() -> void:
				game.cam.focus_tile(tile)
				game.tools.set_build("firehouse"))
		elif key in ["notice.fire","notice.torched"] and args.has("b.market"):
			b.tooltip_text = Lang.t("folio.place", ["b.market"])
			b.pressed.connect(func() -> void:
				game.cam.focus_tile(tile)
				game.tools.set_build("market"))
		else:
			b.pressed.connect(func() -> void: game.cam.focus_tile(tile))
	_notices.add_child(b)
	while _notices.get_child_count() > MAX_NOTICES:
		var first := _notices.get_child(0)
		_notices.remove_child(first)
		first.queue_free()
	if key == "civic.arrived":
		var cue := {"korea":"coin", "china":"page", "japan":"build"}
		Sfx.play(cue[SettingDB.nation_of(world().setting_id)], -3.0, 0.5)
	else:
		Sfx.play("harvest" if key == "notice.harvest" else "notice_" + kind, 0.0, 0.5)


# =======================================================================================
# Selection panel
# =======================================================================================

func show_selection() -> void:
	_refresh_selection()
	if _sel.visible:
		UI.reveal(_sel)


func _line(text: String, color: Color = UI.PAPER, size: int = 14) -> void:
	var label := UI.text(text, 300, maxi(14, size), color)
	if color == UI.YELLOW or color == UI.RED:
		var strip := PanelContainer.new()
		var style := UI.surface(UI.lacquer().darkened(0.32), color, 5, 8)
		style.set_border_width_all(0)
		style.border_width_left = 2
		strip.add_theme_stylebox_override("panel", style)
		label.custom_minimum_size.x = 284
		strip.add_child(label)
		_sel_body.add_child(strip)
	else:
		_sel_body.add_child(label)


func _refresh_selection() -> void:
	if game.selected_ship >= 0:
		var ship := TradeSys.find(world(),game.selected_ship)
		if not ship.is_empty():
			UI.clear(_sel_body)
			_head(Lang.t("ship.name",["ship."+str(ship.kind),int(ship.id)]),Assets.sprite("warship_0" if ship.kind == "war" else "ship_0"))
			_line(WorldWindow._ship_status(ship),UI.GOLD)
			for good in ship.cargo:
				_line(Lang.t(Goods.name_key(good))+"    "+Lang.num(ship.cargo[good]))
			_sel_body.add_child(UI.button(Lang.t("port.open_ships"),open_world.bind("ships")))
			_sel.visible = true
			return
		game.selected_ship = -1
	var b := game.selected_building
	var wk := game.selected_walker
	var sq := game.selected_squad
	if sq != null and sq.dead:
		game.selected_squad = null
		game.map.army.selected = null
		sq = null
	if b != null and not world().buildings.has(b.id):
		game.selected_building = null
		b = null
	if wk != null and (wk.dead or not world().walkers.has(wk)):
		# Hold the last conversation while the player reads it, even at 10x.
		game.map.selected_walker = null
		if _selected_key == wk.get_instance_id(): return
		game.selected_walker = null
		wk = null
	if b == null and wk == null and sq == null:
		_sel.visible = false
		_commands.visible = true
		_rail.reset_size()
		_rail.position.x = roundf(root.size.x-6-_rail.size.x)
		_selected_key = 0
		return
	var selected: Object = sq if sq != null else (b if b != null else wk)
	if _selected_key != selected.get_instance_id():
		_selected_key = selected.get_instance_id()
		_inspector_scroll.scroll_vertical = 0
	UI.clear(_sel_body)
	if sq != null:
		_fill_squad(sq)
	elif b != null:
		_fill_building(b)
	else:
		_fill_walker(wk)
	_sel.visible = true
	_sel.reset_size()


func _head(title: String, tex: Texture2D) -> void:
	var page := UI.paper(6)
	_sel_body.add_child(page)
	var h := UI.hbox(8)
	page.add_child(h)
	if tex != null:
		h.add_child(UI.icon_rect(tex, Vector2(64, 52)))
	var name_l := UI.ink(title, 17,true)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_l.custom_minimum_size.x = 135
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name_l)
	var x := UI.button("×", game.clear_selection)
	x.custom_minimum_size = Vector2(28, 24)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(x)
	_sel_body.add_child(HSeparator.new())


const HomeEconomy = preload("res://src/sim/household.gd")


const LocalVoice = preload("res://src/sim/local_voice.gd")
const HouseLife = preload("res://src/sim/house_life.gd")


func _focus_local(id: int, overlay: String = "") -> void:
	var site := world().buildings.get(id) as Building
	if site == null: return
	game.tools.set_select()
	if overlay != "": _show_overlay(overlay)
	game.select_building(site)
	game.cam.focus_tile(Vector2i(site.x,site.y) + Vector2i.ONE * (site.def.size / 2))


func _voice_note(words: String) -> void:
	if words.is_empty(): return
	var panel := PanelContainer.new()
	panel.name = "LocalOpinion"
	var style := UI.surface(UI.lacquer().lightened(0.065), UI.GOLD, 7, 9)
	style.set_border_width_all(0)
	style.border_width_left = 2
	panel.add_theme_stylebox_override("panel",style)
	panel.add_child(UI.text("“" + words + "”", 278, 14, UI.PAPER))
	_sel_body.add_child(panel)


func _opinion(b: Building) -> String:
	var w := world()
	var d := b.def
	if b.paused: return ""
	if d.needs_road and not b.has_road: return Lang.t("voice.road")
	if d.is_house():
		if b.pop <= 0: return ""
		if not w.linked_to_entry(b.access): return Lang.t("voice.entry")
		var reason := LocalVoice.problem(w,b)
		if reason == "money" and EconomySys.worker_count(b) > 0:
			return Lang.t("voice.payday")
		if reason != "": return Lang.t("voice." + reason)
		if not HousingSys.watered(w,b): return Lang.t("voice.water")
		if b.ledger.has("shopping"): return Lang.t("voice.shopping")
		if EconomySys.worker_count(b) == 0: return Lang.t("voice.jobless")
		if b.tier < HousingDB.MAX_TIER:
			for need: String in HousingDB.tier(b.tier+1).needs:
				if HousingSys.met(w,b,need,b.tier+1): continue
				if Lang.has("voice.want."+need): return Lang.t("voice.want."+need)
				return Lang.t("voice.need",[Lang.t("need."+need)])
		if w.pop >= w.housing_cap: return Lang.t("voice.full")
		return Lang.t("voice.settled")
	if d.workers > 0 and b.staff == 0: return ""
	if b.closed: return Lang.t("voice.closed")
	if d.consume != "" and b.in_stock < d.consume_n: return Lang.t("voice.input",[Goods.name_key(d.consume)])
	if b.def_id == "market":
		return Lang.t("voice.empty" if b.stored_food() == 0 else "voice.market")
	if d.workers > b.staff: return Lang.t("voice.short",[d.workers-b.staff])
	if b.def_id == "dock" and w.pop > 0: return Lang.t("voice.dock",[w.food_stock() * Balance.DAYS_PER_MONTH / maxi(1,w.pop)])
	if d.is_depot(): return Lang.t("voice.depot",[b.stored("rice"),w.stock("rice")])
	if d.farm != "": return Lang.t("voice.crop",[int(b.grow*100)])
	if d.produce != "": return Lang.t("voice.craft",[Goods.name_key(d.produce)])
	if d.workers > 0: return Lang.t("voice.team",[b.staff])
	return ""


func _local_goal(b: Building) -> void:
	var w := world()
	var goal := LocalVoice.objective(w,b)
	if goal.is_empty(): return
	var line := Screens.goal_text(goal)+"  ·  "+Lang.t("camp.count",[MissionSys.value(w,goal),MissionSys.target(goal)])
	var action := open_mission
	match goal[0]:
		"civic", "civic_path":
			action = open_civic
			if goal[0] == "civic" and w.civic.get("done",0) == 0 and w.civic.get("jobs",[]).is_empty():
				var nation := SettingDB.nation_of(w.setting_id)
				var source: String = {"korea":"dock","japan":"market","china":"office"}[nation]
				if b.def_id == source: _line(Lang.t("voice.first."+nation),UI.GOLD,13)
		"stock": action = open_world.bind("goods")
		"pop":
			if b.def.is_house() and (b.pop <= 0 or LocalVoice.problem(w,b) != "" or not HousingSys.watered(w,b)):
				return
			if w.housing_cap < MissionSys.target(goal):
				line = Lang.t("voice.capacity",[w.housing_cap,MissionSys.target(goal)-w.housing_cap])
				action = game.tools.set_build.bind("house")
			else:
				action = _show_overlay.bind("growth")
		"tier": action = _show_overlay.bind("growth")
	var link := UI.button(line,action)
	link.name = "LocalGoal"
	link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	link.custom_minimum_size.x = 287
	link.add_theme_color_override("font_color",UI.GOLD)
	_sel_body.add_child(link)


func _market_neighbours(b: Building) -> void:
	var report := LocalVoice.scan(world(),b.id)
	_line(Lang.t("voice.customers",[report.customers]),UI.GOLD)
	_line(Lang.t("voice.census"),UI.DIM,13)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.name = "MarketHouseholds"
	_sel_body.add_child(grid)
	for reason: String in LocalVoice.FILTERS:
		var ids: Array = report[reason]
		var btn := UI.button(Lang.t("overlay.need_"+reason)+"  "+str(ids.size()),_focus_local.bind(int(ids.front()) if ids else 0,"need_"+reason))
		btn.name = "Find_"+reason
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.custom_minimum_size.x = 145
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = ids.is_empty()
		if not btn.disabled: btn.add_theme_color_override("font_color",UI.YELLOW)
		grid.add_child(btn)


func _house_account(w: World, b: Building) -> void:
	var a := b.ledger
	_line(Lang.t("home.cash", ["%.1f" % float(a.get("cash", b.pop * HomeEconomy.SAVINGS))]), UI.GOLD)
	_line(Lang.t("home.month", ["%.1f" % a.get("income", 0), "%.1f" % a.get("spent", 0), "%.1f" % a.get("tax", 0)]), UI.PAPER, 13)
	var jobs: Dictionary = a.get("jobs", {})
	if jobs.is_empty(): _line(Lang.t("home.nojob"), UI.YELLOW, 13)
	for id in jobs:
		var job := w.buildings.get(int(id)) as Building
		if job != null:
			_line(Lang.t("home.job", [job.def.name_key(), jobs[id], maxi(1,EconomySys.commute(w,b,job))]), UI.GOLD, 13)
	var steps := HousingSys.market_distance(w,b)
	if steps >= 0: _line(Lang.t("home.market", [steps]), UI.DIM, 13)
	var seller := w.buildings.get(int(a.get("last_shop", -1))) as Building
	if seller != null:
		_line(Lang.t("home.bought", [Goods.name_key(a.last_good),seller.def.name_key()]), UI.GREEN, 13)
	var memories := HouseLife.entries(b,2)
	if not memories.is_empty():
		_line(Lang.t("voice.memory"), UI.GOLD)
		for event: Dictionary in memories:
			_line(Lang.date(event.y,event.m)+"  ·  "+Lang.t(event.key,event.args),UI.PAPER,13)
	for market: Building in w.buildings.values():
		if market.def_id == "market" and not market.paused and market.rect().grow(2).intersects(b.rect()):
			_line(Lang.t("home.noise"),UI.YELLOW,13)
			break


func _firm_account(w: World, b: Building) -> void:
	var a := b.ledger
	if HomeEconomy.private_firm(b) and a.has("cash"):
		_line(Lang.t("home.firm", ["%.1f" % a.cash]), UI.GOLD)
		_line(Lang.t("home.sales", ["%.1f" % a.get("sales",0), "%.1f" % a.get("last_costs",0)]), UI.DIM, 13)
		_line(Lang.t("home.rate", ["%.1f" % a.get("today_sales",0), "%.1f" % HomeEconomy.monthly_rate(w,b)]), UI.PAPER, 13)
		for g: String in b.def.sells:
			if b.stored(g) > 0:
				_line(Lang.t("home.price", [Goods.name_key(g),"%.2f" % HomeEconomy.price(b,g)]), UI.DIM,13)
	if b.def.is_depot():
		var total := 0
		var owned := 0
		for g: String in b.store:
			total += b.stored(g)
			owned += HomeEconomy.public_units(b,g)
		_line(Lang.t("home.public",[owned,total-owned]),UI.GOLD,13)


func _fill_building(b: Building) -> void:
	var w := world()
	var d := b.def
	var title := Lang.t(HousingDB.tier(b.tier)["key"]) if d.is_house() else Lang.t(d.name_key())
	_head(title, Assets.sprite(game.map.sprite_name(b)))
	_voice_note(_opinion(b))
	_local_goal(b)
	if b.def_id == "market":
		var district := UI.button(Lang.t("district.ui.open"),open_district.bind(b.id))
		district.name = "OpenDistrict"
		district.add_theme_color_override("font_color",UI.GOLD)
		_sel_body.add_child(district)
		_market_neighbours(b)
	if not d.is_house():
		_line(Lang.t(d.desc_key()), UI.DIM, 13)
	if d.needs_road and not b.has_road:
		_line(Lang.t("info.no_road"), UI.RED)
	elif d.needs_road and not w.linked_to_entry(b.access) and d.is_house():
		_line(Lang.t("info.not_linked"), UI.YELLOW)
	if b.paused:
		_line(Lang.t("info.paused"), UI.YELLOW)

	if d.is_house():
		var cap := HousingDB.cap(maxi(1, b.tier))
		_line(Lang.t("info.residents", [b.pop, cap]))
		_sel_body.add_child(UI.meter(float(b.pop) / maxi(1, cap)))
		if b.pop > 0:
			var months := float(b.stored_food()) / maxf(1.0, b.pop * Balance.FOOD_PER_PERSON_MONTH)
			_line(Lang.t("info.larder", [b.stored_food(), "%.1f" % months]), UI.RED if months < 0.3 else UI.PAPER)
			if not HousingSys.watered(w, b):
				_line(Lang.t("info.no_water"), UI.YELLOW)
			if b.tier >= 3:
				_line(Lang.t("info.house_goods", [b.stored("cloth"), b.stored("pottery")]), UI.DIM, 13)
			_house_account(w,b)
		else:
			_line(Lang.t("info.empty_lot"), UI.DIM)
		if b.tier >= HousingDB.MAX_TIER:
			_line(Lang.t("info.top_tier"), UI.GREEN)
		else:
			var target := HousingDB.tier(b.tier+1)
			_line(Lang.t("folio.next_home",[target.key]),UI.GOLD)
			for m: String in target.needs:
				var met := HousingSys.met(w,b,m,b.tier+1)
				var label := Lang.t("need.des_n",[HousingDB.des_need(b.tier+1),HousingSys.land_value(w,b)]) if m == "des" else Lang.t("need."+m)
				if met:
					_line("✓  "+label,UI.GREEN)
				else:
					var overlay := m if MapView.OVERLAYS.has(m) else ("food" if m in ["market","variety"] else "growth")
					var link := UI.button("!  "+label, _show_overlay.bind(overlay))
					link.tooltip_text = Lang.t("overlay."+overlay)
					link.alignment = HORIZONTAL_ALIGNMENT_LEFT
					link.add_theme_color_override("font_color",UI.YELLOW)
					link.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					_sel_body.add_child(link)
		if b.fire_risk >= 30.0:
			_line(Lang.t("info.fire_risk", [int(b.fire_risk)]), UI.RED if b.fire_risk >= Balance.FIRE_WARN_RISK else UI.YELLOW, 13)
	else:
		if d.workers > 0:
			_line(Lang.t("info.workers", [b.staff, d.workers]), UI.YELLOW if b.staff < d.workers else UI.PAPER)
			_sel_body.add_child(UI.meter(b.staff_ratio(), UI.GOLD if b.staff < d.workers else UI.GREEN))
		_firm_account(w,b)
		if d.farm != "":
			_line(Lang.t("info.crop", [int(b.grow * 100.0), int(w.soil_quality(b) * 100.0)]))
			_sel_body.add_child(UI.meter(b.grow, UI.GREEN))
			if w.effects.has("drought") and not w.irrigated(b):
				_line(Lang.t("info.drought"), UI.YELLOW, 13)
			var months: Array[String] = []
			if d.farm == "field":
				for m in Balance.FIELD_HARVEST_MONTHS:
					months.append(Lang.t("date.m%d" % m))
			else:
				months.append(Lang.t("date.m%d" % Balance.PADDY_HARVEST_MONTH))
			_line(Lang.t("info.harvest_in", [", ".join(months)]), UI.DIM, 13)
			if w.irrigated(b):
				_line(Lang.t("info.irrigated"), UI.GREEN, 13)
		elif d.produce != "" and d.cycle_days > 0:
			_line(Lang.t("info.producing", [Goods.name_key(d.produce), int(b.prog * 100.0)]))
			_sel_body.add_child(UI.meter(b.prog, UI.GREEN))
			if d.consume != "":
				_line(Lang.t("info.input", [Goods.name_key(d.consume), b.in_stock, d.consume_n]),
					UI.YELLOW if b.in_stock < d.consume_n else UI.PAPER)
		if d.supply != "":
			_line(Lang.t("info.closed" if b.closed else "info.supplied", [Goods.name_key(d.supply), d.supply_n]),
				UI.RED if b.closed else UI.DIM, 13)
		if d.effect == "canal":
			_line(Lang.t("info.canal_flow" if b.stage > 0 else "info.canal_dry"), UI.GREEN if b.stage > 0 else UI.YELLOW)
		if d.effect == "shipyard" or d.effect == "tradepost" or d.id == "dock":
			_fill_port(b)
		if d.effect == "camp":
			_fill_camp(b)
		if d.effect == "tower" and b.staff <= 0:
			_line(Lang.t("tower.idle"), UI.YELLOW, 13)
		if d.radius_service == "roads":
			_line(Lang.t("info.road_radius", [d.radius]), UI.DIM, 13)
		if d.effect == "festival":
			var why := w.festival_block()
			if why == "festival.cooldown":
				_line(Lang.t(why, [w.festival_cd]), UI.DIM, 13)
			elif why != "":
				_line(Lang.t(why), UI.YELLOW, 13)
			var fb := UI.button(Lang.t("festival.hold", [Balance.FESTIVAL_COST, Balance.FESTIVAL_FOOD]), func() -> void:
				if w.hold_festival():
					Sfx.play("notice_good")
				else:
					Sfx.play("error")
				_refresh_selection())
			fb.disabled = why != ""
			_sel_body.add_child(fb)
		if b.fire_risk >= 30.0:
			_line(Lang.t("info.fire_risk", [int(b.fire_risk)]), UI.RED if b.fire_risk >= Balance.FIRE_WARN_RISK else UI.YELLOW, 13)
		if b.out_stock > 0:
			_line(Lang.t("info.waiting", [Goods.name_key(d.produce), b.out_stock]))
		if d.is_storage():
			var items: Array[String] = []
			for g in Goods.ALL:
				if b.stored(g) > 0:
					items.append("%s %s" % [Lang.t(Goods.name_key(g)), Lang.num(b.stored(g))])
			_line(Lang.t("info.stock", [", ".join(items) if not items.is_empty() else Lang.t("info.nothing")]))
			if d.store_food > 0:
				_line(Lang.t("info.cap_food", [b.stored_food(), d.store_food]), UI.DIM, 13)
			if d.store_goods > 0:
				_line(Lang.t("info.cap_goods", [b.stored_goods(), d.store_goods]), UI.DIM, 13)
		if d.radius_service == "water":
			_line(Lang.t("info.water_radius", [d.radius]), UI.DIM, 13)
		if d.upkeep > 0:
			_line(Lang.t("info.upkeep", [d.upkeep]), UI.DIM, 13)

	var row := UI.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_END
	_sel_body.add_child(row)
	if d.workers > 0:
		row.add_child(UI.button(Lang.t("info.resume") if b.paused else Lang.t("info.pause"), func() -> void:
			b.paused = not b.paused
			w.layout_dirty = true
			w.labor_dirty = true
			w.building_changed.emit(b)
			_refresh_selection()))
	if not d.unique:
		var demolish := UI.button(Lang.t("info.demolish"), func() -> void:
			w.demolish(b.x, b.y)
			Sfx.play("demolish")
			game.clear_selection())
		demolish.add_theme_color_override("font_color", UI.RED)
		row.add_child(demolish)


func _fill_walker(wk: Walker) -> void:
	var w := world()
	var who := Names.person(wk.seed, wk.role, Lang.locale, SettingDB.nation_of(world().setting_id))
	var title: String = who["name"]
	if wk.count > 1:
		title = Lang.t("info.group", [title, wk.count - 1])
	_head(title, Assets.walker_icon(AtlasLayout.outfit_row(wk.role,wk.seed)))
	_line(Lang.t("info.age_job", [str(who["age"]), "role." + Roles.id_of(wk.role)]))
	var home: Building = w.buildings.get(wk.home)
	var dest: Building = w.buildings.get(wk.dest)
	var words := ""
	if wk.kind == Walker.Kind.SHOPPER:
		words = Lang.t("voice.basket" if wk.state == Walker.State.BACK else "voice.buy",[Goods.name_key(wk.good)])
	elif home != null and home.def.is_house() and wk.kind == Walker.Kind.STROLLER:
		words = _opinion(home)
	_voice_note(words if words != "" else say_line(wk))
	if home != null and home.def.is_house():
		var visit := UI.button(Lang.t("voice.visit"),_focus_local.bind(home.id))
		visit.name = "VisitHome"
		_sel_body.add_child(visit)
	match wk.kind:
		Walker.Kind.STROLLER, Walker.Kind.EMIGRANT, Walker.Kind.SHOPPER:
			if home != null:
				_line(Lang.t("info.home", [HousingDB.tier(home.tier)["key"]]))
		Walker.Kind.IMMIGRANT:
			_line(Lang.t("info.home_new"))
		_:
			if home != null:
				_line(Lang.t("info.workplace", [home.def.name_key()]))
	var act := "act.stroll"
	match wk.kind:
		Walker.Kind.ROAMER:
			act = "act.roam_" + wk.svc if Lang.has("act.roam_" + wk.svc) else "act.roam"
			if wk.state == Walker.State.BACK:
				act = "act.return"
		Walker.Kind.IMMIGRANT:
			act = "act.immigrate"
		Walker.Kind.EMIGRANT:
			act = "act.emigrate"
		Walker.Kind.PORTER:
			act = "act.carry" if wk.state == Walker.State.OUT else "act.return"
		Walker.Kind.BUYER:
			act = ("act.buy" if wk.state == Walker.State.OUT else "act.buy_back") if wk.good == "" else ("act.fetch" if wk.state == Walker.State.OUT else "act.fetch_back")
		Walker.Kind.SHOPPER:
			act = "home.to_market" if wk.state == Walker.State.OUT else "home.return"
		Walker.Kind.STROLLER:
			if dest != null: act = "home.commute"
	var act_args: Array = []
	if act == "home.commute": act_args = [dest.def.name_key()]
	if wk.kind == Walker.Kind.SHOPPER: act_args = [Goods.name_key(wk.good)]
	if wk.kind == Walker.Kind.PORTER:
		act_args = [Goods.name_key(wk.good), wk.amount, dest.def.name_key() if dest != null else "b.warehouse"]
	_line(Lang.t("info.doing", [Lang.t(act, act_args)]))

	# Mood follows the city's sentiment, nudged by the person's own household.
	var mood := w.sentiment
	var complaints: Array[String] = []
	var house: Building = home if home != null and home.def.is_house() else null
	if house != null:
		if house.hungry_days > 3:
			mood -= 25.0
			complaints.append(Lang.t("gripe.food"))
		if not HousingSys.watered(w, house):
			mood -= 8.0
			complaints.append(Lang.t("gripe.water"))
		for m in house.missing:
			if Lang.has("gripe." + m) and not complaints.has(Lang.t("gripe." + m)):
				complaints.append(Lang.t("gripe." + m))
	if w.tax_rate > Balance.BASE_TAX_RATE + 3:
		complaints.append(Lang.t("gripe.tax"))
	if w.workforce > 0 and float(w.workforce - w.employed) / w.workforce > 0.15:
		complaints.append(Lang.t("gripe.jobs"))
	var mood_key := "mood.4"
	if mood < 25.0:
		mood_key = "mood.0"
	elif mood < 45.0:
		mood_key = "mood.1"
	elif mood < 60.0:
		mood_key = "mood.2"
	elif mood < 78.0:
		mood_key = "mood.3"
	_line(Lang.t("info.mood", [mood_key]), UI.RED if mood < 35.0 else UI.PAPER)
	if not complaints.is_empty():
		_line(Lang.t("info.gripes", [" / ".join(complaints.slice(0, 3))]), UI.YELLOW, 13)



## A line of speech for the walker; changes every few game days.
func say_line(wk: Walker) -> String:
	var role := Roles.id_of(wk.role)
	var pool: Array[String] = []
	for i in range(1, 6):
		var k := "say.%s.%d" % [role, i]
		if Lang.has(k):
			pool.append(k)
	for i in range(1, 6):
		var k := "say.any.%d" % i
		if Lang.has(k):
			pool.append(k)
	if world().sentiment < 35.0 and Lang.has("say.low.1"):
		pool = ["say.low.1", "say.low.2"]
	if pool.is_empty():
		return "..."
	var pick := (wk.seed / 7 + world().year * 12 + world().month + world().day / 6) % pool.size()
	return Lang.t(pool[absi(pick)])


# =======================================================================================
# Windows
# =======================================================================================

func has_report() -> bool:
	for window in _windows:
		if is_instance_valid(window) and not window.is_queued_for_deletion() and window.visible:
			return true
	return false


func _open_window(d: Dialog, refresh: Callable) -> void:
	root.add_child(d)
	_windows.append(d)
	_window_refresh[d] = refresh
	d.closed.connect(func() -> void:
		_windows.erase(d)
		_window_refresh.erase(d))
	refresh.call()


func close_top_window() -> bool:
	while not _windows.is_empty():
		var d: Dialog = _windows.pop_back()
		if is_instance_valid(d):
			d.close()
			return true
	return false


const AdvisorReport = preload("res://src/ui/advisor_report.gd")
const INK_LOSS := Color("#883627")
const INK_GAIN := Color("#1c5a49")
const INK_OCHRE := Color("#794911")


func _kv(grid: GridContainer, key: String, value: String, color: Color = UI.PAPER, strong: bool = false) -> void:
	var k := UI.ink(key, 15 if strong else 14, strong)
	grid.add_child(k)
	var v := UI.ink(value, 15, strong)
	if color != UI.PAPER:
		v.add_theme_color_override("font_color", INK_LOSS if color == UI.RED else (INK_GAIN if color == UI.GREEN else INK_OCHRE))
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)


func _paper_rule(parent: Node) -> void:
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(1, 1)
	rule.color = Color("#80552760")
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)


func _report_scroll(parent: Node, height: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	return scroll


func _resolve_issue(issue: Dictionary) -> void:
	close_top_window()
	var action := str(issue.action)
	var site: Building = world().buildings.get(int(issue.target))
	match action:
		"finance": open_finance()
		"labor": open_labor()
		"officers": open_officers()
		_:
			if action == "market" and site == null:
				game.tools.set_build("market")
				return
			game.tools.set_select()
			_show_overlay("road" if action == "market" else action)
			if site != null:
				game.select_building(site)
				game.cam.focus_tile(Vector2i(site.x, site.y) + Vector2i.ONE * (site.def.size / 2))


func _priorities(panel: VBoxContainer, issues: Array[Dictionary]) -> void:
	var signature := str(issues)
	if panel.get_meta("shown", "") == signature:
		return
	panel.set_meta("shown", signature)
	UI.clear(panel)
	for i in issues.size():
		var issue := issues[i]
		var action := str(issue.action)
		if i > 0:
			_paper_rule(panel)
		var heading := UI.hbox(12)
		panel.add_child(heading)
		var mark := ColorRect.new()
		mark.custom_minimum_size = Vector2(3,14)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.color = INK_LOSS if issue.urgent else INK_GAIN
		heading.add_child(mark)
		var status := UI.label(Lang.t("atelier.urgent" if issue.urgent else "atelier.watch"), 13, INK_LOSS if issue.urgent else INK_GAIN)
		status.custom_minimum_size.x = 68
		heading.add_child(status)
		var message := UI.ink_text(issue.text, 350, 15)
		message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		heading.add_child(message)
		var link := "overlay." + action
		if action in ["finance", "labor", "officers"]:
			link = "hud." + action
		elif action == "market":
			link = "report.market" if int(issue.target) == 0 else "report.locate"
		var button := UI.button(Lang.t(link)+"   ›", _resolve_issue.bind(issue))
		button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		button.add_theme_font_override("font",UI.font_bold)
		var quiet := UI.surface(Color.TRANSPARENT,Color.TRANSPARENT,3,7)
		button.add_theme_stylebox_override("normal",quiet)
		button.add_theme_color_override("font_color",UI.lacquer())
		button.add_theme_color_override("font_focus_color",UI.lacquer())
		button.add_theme_color_override("font_hover_color",UI.PAPER)
		button.name = "Advice%d" % (i + 1)
		button.custom_minimum_size = Vector2(166, 32)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heading.add_child(button)


func _mounted_portrait(face: TextureRect) -> PanelContainer:
	var mount := PanelContainer.new()
	mount.add_theme_stylebox_override("panel", UI.surface(UI.lacquer(), INK_OCHRE, 3, 3))
	mount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mount.add_child(face)
	return mount


func open_stats() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("stats.title") + "    ·    " + world().city_name, Vector2(972, 0), false)
	var notes := UI.paper(13)
	d.body.add_child(notes)
	var letter := UI.hbox(16)
	notes.add_child(letter)
	letter.add_child(UI.icon_rect(UI.crest(),Vector2(48,48)))
	var entries := UI.vbox(4)
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	letter.add_child(entries)
	var byline := UI.hbox(12)
	entries.add_child(byline)
	var author := UI.ink("", 16, true)
	byline.add_child(author)
	byline.add_child(UI.spacer())
	byline.add_child(UI.label(Lang.date(world().year, world().month), 14, INK_OCHRE))
	_paper_rule(entries)
	var priorities := UI.vbox(3)
	entries.add_child(priorities)
	var local := UI.hbox(14)
	d.body.add_child(local)
	local.add_child(UI.icon_rect(UI.crest(), Vector2(34, 34)))
	var summary := UI.vbox(2)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	local.add_child(summary)
	var line := UI.text("", 515, 15, UI.GOLD)
	var advice := UI.text("", 515, 14, UI.PAPER)
	summary.add_child(line)
	summary.add_child(advice)
	var book := _civic_button("CivicFromReport")
	book.icon = null
	book.custom_minimum_size.x = 162
	book.size_flags_horizontal = Control.SIZE_SHRINK_END
	book.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	local.add_child(book)
	var districts := UI.button(Lang.t("district.ui.title"),open_district)
	districts.name = "DistrictFromReport"
	districts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	local.add_child(districts)
	var page := UI.paper(12)
	d.body.add_child(page)
	var scroll := _report_scroll(page, 188)
	var cols := UI.hbox(16)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cols)
	cols.minimum_size_changed.connect(func() -> void:
		scroll.custom_minimum_size.y = clampf(cols.get_combined_minimum_size().y + 2, 188, 286))
	var grid := _report_column(cols, Lang.t("cat.housing"), 275)
	var services := _report_column(cols, Lang.t("folio.coverage"), 215)
	services.columns = 1
	var goods := _report_column(cols, Lang.t("stats.stock"), 190)
	_open_window(d, func() -> void:
		var w := world()
		var issues := AdvisorReport.priorities(w)
		_priorities(priorities, issues)
		author.text = Lang.t("voice.city")
		var jobs: Array = w.civic.get("jobs", [])
		var info := CivicSys.lines(w, 0 if jobs.is_empty() else int(jobs[0].target))
		line.text = info[0]
		advice.text = Lang.t("voice.click") if jobs.is_empty() else info[2]
		UI.clear(grid)
		UI.clear(services)
		UI.clear(goods)
		_kv(grid, Lang.t("stats.pop"), "%s / %s" % [Lang.num(w.pop), Lang.num(maxi(w.pop, w.housing_cap))], UI.PAPER, true)
		var tiers := {}
		for b: Building in w.buildings.values():
			if b.def.is_house():
				tiers[b.tier] = int(tiers.get(b.tier, 0)) + 1
		for t in range(HousingDB.MAX_TIER, -1, -1):
			if tiers.has(t):
				_kv(grid, "  " + Lang.t(HousingDB.tier(t)["key"]), Lang.num(tiers[t]))
		_paper_rule(grid)
		_paper_rule(grid)
		_kv(grid, Lang.t("stats.workforce"), Lang.num(w.workforce))
		_kv(grid, Lang.t("stats.employed"), "%s / %s" % [Lang.num(w.employed), Lang.num(w.jobs)],
			UI.YELLOW if w.jobs > w.workforce else UI.PAPER)
		var idle := maxi(0, w.workforce - w.employed)
		_kv(grid, Lang.t("stats.unemployed"), Lang.num(idle), UI.YELLOW if w.workforce > 0 and idle * 100 / maxi(1, w.workforce) > 15 else UI.PAPER)
		_kv(grid, Lang.t("stats.mood"), str(int(w.sentiment)), UI.RED if w.sentiment < 35 else UI.PAPER, true)
		var cov := FinanceSys.coverage(w)
		var absent: Array[String] = []
		for s: String in MenuData.STAT_SERVICES:
			var fraction := float(cov.get(s, 0.0))
			var caption := Lang.t("svc." + s)
			if fraction <= 0:
				absent.append(caption)
				continue
			var row := UI.hbox(6)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var title := UI.ink(caption, 14)
			title.custom_minimum_size.x = 76
			row.add_child(title)
			var tint := INK_GAIN if fraction >= 1.0 else INK_OCHRE
			var meter := UI.meter(fraction, tint)
			meter.add_theme_stylebox_override("background", UI.surface(Color("#cbbb98"), Color("#cbbb98"), 0, 0))
			meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			meter.custom_minimum_size = Vector2(62, 5)
			row.add_child(meter)
			var rate := UI.label("%d%%" % roundi(fraction * 100.0), 15, tint)
			rate.custom_minimum_size.x = 46
			rate.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(rate)
			services.add_child(row)
		if not absent.is_empty():
			services.add_child(UI.gap(0, 4))
			services.add_child(UI.label(Lang.t("folio.unserved"), 14, INK_LOSS))
			services.add_child(UI.ink_text(" · ".join(absent), 210, 14))
		if w.tools > 0:
			_kv(goods, "  " + Lang.t("good.tools"), Lang.num(w.tools))
		if w.materials > 0:
			_kv(goods, "  " + Lang.t("good.materials"), Lang.num(w.materials))
		for g in Goods.ALL:
			var n := w.stock(g)
			if Goods.is_food(g):
				n = 0
				for b: Building in w.buildings.values():
					if b.def.store_food > 0:
						n += b.stored(g)
			if n > 0:
				_kv(goods, Lang.t(Goods.name_key(g)), Lang.num(n))
		if goods.get_child_count() == 0:
			goods.add_child(UI.ink(Lang.t("info.nothing"), 14)))


func _civic_button(node_name: String) -> Button:
	var nation := SettingDB.nation_of(world().setting_id)
	var b := UI.button(Lang.t("folio." + nation), open_civic)
	b.name = node_name
	b.tooltip_text = Lang.t("folio." + nation + ".hint")
	b.add_theme_color_override("font_color", UI.GOLD)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if node_name == "CivicFromReport":
		b.icon = UI.crest(nation)
	return b


func open_district(market_id: int = -1) -> void:
	close_top_window()
	var book := DistrictWindow.new(world(),market_id)
	book.changed.connect(func() -> void:
		_refresh_top()
		_refresh_selection()
		city_policy_changed.emit())
	book.locate.connect(func(site: Building) -> void:
		game.tools.set_select()
		game.select_building(site)
		game.cam.focus_tile(Vector2i(site.x,site.y) + Vector2i.ONE * (site.def.size / 2)))
	_open_window(book,book.refresh)


func open_civic() -> void:
	close_top_window()
	var book := CivicWindow.new(world())
	book.ordered.connect(func() -> void:
		_refresh_top()
		city_policy_changed.emit())
	book.locate.connect(func(site: Building, kind: String) -> void:
		if site == null:
			game.tools.set_build(kind)
		else:
			game.tools.set_select()
			game.select_building(site)
			game.cam.focus_tile(Vector2i(site.x, site.y) + Vector2i.ONE * (site.def.size / 2)))
	_open_window(book, book.refresh)


func _report_column(parent: HBoxContainer, title: String, width: float) -> GridContainer:
	if parent.get_child_count() > 0:
		_paper_rule(parent)
	var section := UI.vbox(6)
	section.custom_minimum_size.x = width
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(section)
	section.add_child(UI.ink(title, 16, true))
	_paper_rule(section)
	var grid := _stat_grid(section)
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_theme_constant_override("h_separation", 12)
	return grid


func _stat_grid(parent: Node) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	parent.add_child(grid)
	return grid


func _step_row(parent: Node, caption: String, value: Label, change: Callable, refresh: Callable) -> void:
	var row := UI.hbox(8)
	parent.add_child(row)
	var name_l := UI.label(caption, 15)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	var minus := UI.button("−", func() -> void:
		change.call(-1)
		refresh.call())
	minus.custom_minimum_size = Vector2(32, 26)
	row.add_child(minus)
	value.custom_minimum_size.x = 64
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(value)
	var plus := UI.button("+", func() -> void:
		change.call(1)
		refresh.call())
	plus.name = "TaxIncrease" if caption == Lang.t("fin.tax_rate") else "WageIncrease"
	plus.custom_minimum_size = Vector2(32, 26)
	row.add_child(plus)


func _signed(v: int) -> String:
	return ("+" if v > 0 else "") + Lang.num(v)


func _ledger_row(grid: GridContainer, caption: String, incoming: String, outgoing: String, strong: bool = false) -> void:
	var label := UI.ink(caption, 14, strong)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)
	for i in 2:
		var amount := UI.ink(incoming if i == 0 else outgoing, 14, strong)
		amount.custom_minimum_size.x = 90
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.add_theme_color_override("font_color", INK_GAIN if i == 0 else INK_LOSS)
		grid.add_child(amount)


## The three estimates mirror FinanceSys.monthly at today's population and staff.
## Keep them separate from cash transactions and from unforecast trade revenue.
func _month_preview(w: World) -> Array[int]:
	if w.sandbox:
		return [0, 0, 0, 0]
	var tax := 0.0
	var public_pay := 0.0
	var upkeep := World.District.upkeep(w) + TradeSys.upkeep(w)
	var staff := 0
	for b: Building in w.buildings.values():
		if not b.paused and not HomeEconomy.private_firm(b):
			upkeep += b.def.upkeep
			public_pay += b.staff * HomeEconomy.monthly_rate(w,b)
			staff += b.staff
		if b.def.is_house() and b.pop > 0:
			var jobs: Dictionary = b.ledger.get("jobs",{})
			for id in jobs:
				var site := w.buildings.get(int(id)) as Building
				if site == null or site.paused: continue
				var gross := HomeEconomy.monthly_rate(w,site) * int(jobs[id])
				tax += gross * w.tax_rate / 100.0 / (1.0 if b.svc.has("tax") else 1.0 + Balance.TAX_OFFICE_BONUS)
	return [roundi(tax), -roundi(public_pay), -upkeep, staff]


func _report_measure(parent: Node, caption: String, value: String, tint: Color) -> Label:
	var stack := UI.vbox(2)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(stack)
	var tag := UI.ink(caption, 13)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(tag)
	var number := UI.ink(value, 18, true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.add_theme_color_override("font_color", tint)
	stack.add_child(number)
	return number


func _ink_meter(fraction: float, tint: Color, width: float = 96) -> ProgressBar:
	var meter := UI.meter(fraction, tint)
	meter.add_theme_stylebox_override("background", UI.surface(Color("#cbbb98"), Color("#cbbb98"), 0, 0))
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meter.custom_minimum_size = Vector2(width, 6)
	return meter


func open_finance() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("fin.title"), Vector2(946, 0), false)
	var cols := UI.hbox(18)
	d.body.add_child(cols)
	var policy := UI.vbox(9)
	policy.custom_minimum_size.x = 396
	cols.add_child(policy)
	var page := UI.paper(16)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(page)
	var report := UI.vbox(8)
	page.add_child(report)
	var treasury := UI.hbox(10)
	policy.add_child(treasury)
	treasury.add_child(UI.icon_rect(Assets.sprite("taxoffice_0"), Vector2(88, 66)))
	var cash := UI.vbox(1)
	cash.alignment = BoxContainer.ALIGNMENT_CENTER
	treasury.add_child(cash)
	cash.add_child(UI.label(Lang.t("fin.treasury"), 14, UI.DIM))
	var amount := UI.heading("", 24)
	cash.add_child(amount)
	policy.add_child(HSeparator.new())
	policy.add_child(UI.heading(Lang.t("report.policy"), 16))
	var tax_l := UI.label("", 15)
	var wage_l := UI.label("", 15)
	var forecast := UI.paper(12)
	var glimpse := UI.vbox(7)
	forecast.add_child(glimpse)
	glimpse.add_child(UI.ink(Lang.t("atelier.forecast"), 14, true))
	_paper_rule(glimpse)
	var metrics := UI.hbox(10)
	glimpse.add_child(metrics)
	var receipts := _report_measure(metrics, Lang.t("fin.cat.tax"), "", INK_GAIN)
	_paper_rule(metrics)
	var wages := _report_measure(metrics, Lang.t("fin.cat.wage"), "", INK_LOSS)
	_paper_rule(metrics)
	var upkeep := _report_measure(metrics, Lang.t("fin.cat.upkeep"), "", INK_LOSS)
	forecast.tooltip_text = Lang.t("atelier.forecast_note")
	var traffic := UI.ink("", 13)
	traffic.mouse_filter = Control.MOUSE_FILTER_PASS
	traffic.tooltip_text = Lang.t("fin.pass.note")
	glimpse.add_child(traffic)
	var loan_l := UI.label("", 14)
	var credit := UI.label("", 13, UI.DIM)
	var borrow := UI.button(Lang.t("fin.borrow", [Balance.LOAN_UNIT]), func() -> void: pass)
	var repay := UI.button(Lang.t("fin.repay", [Balance.LOAN_UNIT]), func() -> void: pass)
	var period := OptionButton.new()
	period.focus_mode = Control.FOCUS_NONE
	period.add_item(Lang.t("fin.last_month"), 0)
	period.add_item(Lang.t("fin.this_month"), 1)
	period.add_item(Lang.t("fin.last_year"), 2)
	period.select(1 if world().history.is_empty() else 0)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	var empty := UI.ink_text("", 320, 14)
	var totals := GridContainer.new()
	totals.columns = 2
	totals.add_theme_constant_override("v_separation", 5)
	var refresh := func() -> void:
		var w := world()
		tax_l.text = "%d%%" % w.tax_rate
		wage_l.text = str(w.wage)
		var estimate := _month_preview(w)
		receipts.text = _signed(estimate[0])
		wages.text = _signed(estimate[1])
		upkeep.text = _signed(estimate[2])
		var fees := FinanceSys.visitor_fees(w)
		var net := estimate[0] + estimate[1] + estimate[2] + fees - FinanceSys.interest_due(w)
		traffic.text = Lang.t("fin.pass.estimate", [_signed(fees),_signed(net)])
		traffic.add_theme_color_override("font_color", INK_LOSS if net < 0 else INK_GAIN)
		wages.tooltip_text = Lang.t("report.wages", [estimate[3], -estimate[1]])
		wages.mouse_filter = Control.MOUSE_FILTER_PASS
		credit.text = Lang.t("atelier.limit", [maxi(0, Balance.LOAN_UNIT * Balance.LOAN_MAX_UNITS - w.loan)])
		loan_l.text = Lang.t("fin.loan", [w.loan, int(Balance.LOAN_INTEREST_YEAR * 100.0)])
		loan_l.add_theme_color_override("font_color", UI.YELLOW if w.loan > 0 else UI.DIM)
		borrow.disabled = not w.can_borrow()
		repay.disabled = w.loan <= 0 or w.money < Balance.LOAN_UNIT
		UI.clear(grid)
		UI.clear(totals)
		amount.text = Lang.t("unit.coins", [Lang.num(w.money)])
		amount.add_theme_color_override("font_color", UI.RED if w.money < 0 else UI.GOLD)
		var book: Dictionary = w.last_ledger
		if period.selected == 1:
			book = w.ledger
		elif period.selected == 2:
			book = FinanceSys.report(w, 12)
		var income := 0
		var spending := 0
		_ledger_row(grid, Lang.t("report.entry"), Lang.t("report.in"), Lang.t("report.out"), true)
		empty.visible = book.is_empty()
		empty.text = Lang.t("report.now" if period.selected == 1 else ("report.empty" if w.history.is_empty() else "atelier.notrades"))
		for cat in MenuData.LEDGER:
			var v := int(book.get(cat, 0))
			if v > 0:
				income += v
			else:
				spending += v
			if v != 0 or cat == "tax" or cat == "wage" or cat == "upkeep":
				var is_income: bool = v > 0 or (v == 0 and cat == "tax")
				_ledger_row(grid, Lang.t("fin.cat." + cat), _signed(v) if is_income else "", "" if is_income else _signed(v))
		_kv(totals, Lang.t("fin.income"), _signed(income), UI.GREEN)
		_kv(totals, Lang.t("fin.spending"), _signed(spending), UI.RED if spending < 0 else UI.PAPER)
		var total := income + spending
		_kv(totals, Lang.t("fin.balance"), _signed(total), UI.GREEN if total >= 0 else UI.RED, true)
	_step_row(policy, Lang.t("fin.tax_rate"), tax_l, func(dv: int) -> void:
		var rate := clampi(world().tax_rate + dv, Balance.TAX_MIN, Balance.TAX_MAX)
		if rate != world().tax_rate:
			world().tax_rate = rate
			city_policy_changed.emit(), refresh)
	_step_row(policy, Lang.t("home.wage"), wage_l, func(dv: int) -> void:
		var wage := clampi(world().wage + dv, 4, 30)
		if wage != world().wage:
			world().wage = wage
			city_policy_changed.emit(), refresh)
	policy.add_child(forecast)
	policy.add_child(UI.text(Lang.t("fin.hint"), 330, 14, UI.DIM))
	policy.add_child(HSeparator.new())
	policy.add_child(UI.heading(Lang.t("report.credit"), 16))
	policy.add_child(loan_l)
	policy.add_child(credit)
	var loan_row := UI.hbox(8)
	policy.add_child(loan_row)
	borrow.pressed.connect(func() -> void:
		if world().take_loan():
			city_policy_changed.emit()
			Sfx.play("coin")
		refresh.call())
	repay.pressed.connect(func() -> void:
		if world().repay_loan():
			city_policy_changed.emit()
			Sfx.play("coin")
		refresh.call())
	borrow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loan_row.add_child(borrow)
	loan_row.add_child(repay)
	period.item_selected.connect(func(_i: int) -> void:
		Sfx.play("click")
		refresh.call())
	report.add_child(period)
	_paper_rule(report)
	report.add_child(grid)
	report.add_child(empty)
	var gap := UI.gap(0, 2)
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	report.add_child(gap)
	_paper_rule(report)
	report.add_child(totals)
	_open_window(d, refresh)


## Campaign: the mission's goals with how far each has come, and the time left.
func open_mission() -> void:
	close_top_window()
	var w := world()
	var d := Dialog.new(Lang.t(CampaignDB.title_key(w.mission)), Vector2(700, 0), false)
	var brief := UI.paper(14)
	d.body.add_child(brief)
	brief.add_child(UI.ink_text(Lang.t(CampaignDB.brief_key(w.mission)), 580, 15))
	var list := UI.vbox(8)
	d.body.add_child(list)
	var left := UI.label("", 14, UI.GOLD)
	d.body.add_child(left)
	_open_window(d, func() -> void:
		UI.clear(list)
		for g: Array in MissionSys.goals(w):
			var current := MissionSys.value(w, g)
			var target := MissionSys.target(g)
			var ok := current >= target
			var row := UI.hbox(8)
			list.add_child(row)
			var name_l := UI.label(("● " if ok else "○ ") + Screens.goal_text(g), 14, UI.GREEN if ok else UI.PAPER)
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_l)
			row.add_child(UI.label(Lang.t("camp.count", [current, target]), 15, UI.GREEN if ok else UI.PAPER))
			list.add_child(UI.meter(float(current) / maxi(1, target), UI.GREEN if ok else UI.GOLD))
		Screens.mission_extras(w, list, city_policy_changed.emit)
		if w.mission_state == "won":
			left.text = Lang.t("camp.result.won")
		elif w.mission_state == "lost":
			left.text = Lang.t("camp.result.lost")
		else:
			var m := MissionSys.months_left(w)
			left.text = "" if m < 0 else Lang.t("camp.left", [m / Balance.MONTHS_PER_YEAR, m % Balance.MONTHS_PER_YEAR])
			left.add_theme_color_override("font_color", UI.RED if m >= 0 and m <= 12 else UI.GOLD))


## Which trades get workers first when hands are short.
func open_labor() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("labor.title"), Vector2(730, 0), false)
	var summary := UI.heading("", 16)
	d.body.add_child(summary)
	d.body.add_child(UI.text(Lang.t("labor.hint"), 590, 14, UI.DIM))
	var page := UI.paper(14)
	d.body.add_child(page)
	var sheet := UI.vbox(9)
	page.add_child(sheet)
	var totals := UI.hbox(12)
	sheet.add_child(totals)
	var active := _report_measure(totals, Lang.t("atelier.ready"), "", UI.INK)
	_paper_rule(totals)
	var vacancies := _report_measure(totals, Lang.t("atelier.missing"), "", INK_LOSS)
	_paper_rule(totals)
	var idle := _report_measure(totals, Lang.t("atelier.idle"), "", INK_GAIN)
	_paper_rule(sheet)
	var list := UI.vbox(4)
	sheet.add_child(list)
	var inactive := UI.label("", 14, UI.YELLOW)
	d.body.add_child(inactive)
	var shown: Array = [[]]
	var refresh := func() -> void:
		var w := world()
		summary.text = Lang.t("labor.summary", [w.employed, w.workforce, w.jobs])
		var staff := {}
		var need := {}
		var blocked := 0
		for b: Building in w.buildings.values():
			if b.def.workers > 0:
				staff[b.def.cat] = int(staff.get(b.def.cat, 0)) + b.staff
				var offline := b.paused or not b.has_road
				if offline:
					blocked += b.def.workers
				need[b.def.cat] = int(need.get(b.def.cat, 0)) + (0 if offline else b.def.workers)
		inactive.visible = blocked > 0
		inactive.text = Lang.t("report.inactive", [blocked])
		var jobs := maxi(0, w.jobs - blocked)
		active.text = Lang.num(jobs)
		vacancies.text = Lang.num(maxi(0, jobs - w.employed))
		idle.text = Lang.num(maxi(0, w.workforce - w.employed))
		var order: Array = []
		for cat in w.labor_priority:
			if need.has(cat):
				order.append(cat)
		var sig: Array = [order, staff, need]
		if str(sig) == str(shown[0]):
			return
		shown[0] = sig
		UI.clear(list)
		for i in order.size():
			var cat: String = order[i]
			if i > 0:
				_paper_rule(list)
			var row := UI.hbox(8)
			list.add_child(row)
			row.add_child(UI.ink("%02d" % (i + 1), 14, true))
			row.add_child(UI.icon_rect(BuildEmblems.icon(cat, Assets.skin), Vector2(36, 36)))
			var name_l := UI.ink(Lang.t("cat." + cat), 15, true)
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_l)
			var full: bool = int(staff[cat]) >= int(need[cat])
			var fill := float(staff[cat]) / maxi(1, int(need[cat]))
			row.add_child(_ink_meter(fill, INK_GAIN if full else INK_LOSS, 136))
			var cnt := UI.label("%d / %d" % [staff[cat], need[cat]], 15, INK_GAIN if full else INK_LOSS)
			cnt.custom_minimum_size.x = 70
			cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(cnt)
			var up := UI.button("▲", move_labor.bind(cat, -1))
			up.tooltip_text = Lang.t("atelier.up", ["cat." + cat])
			up.accessibility_name = up.tooltip_text
			up.custom_minimum_size = Vector2(32, 26)
			up.disabled = i == 0
			row.add_child(up)
			var down := UI.button("▼", move_labor.bind(cat, 1))
			down.tooltip_text = Lang.t("atelier.down", ["cat." + cat])
			down.accessibility_name = down.tooltip_text
			down.custom_minimum_size = Vector2(32, 26)
			down.disabled = i == order.size() - 1
			row.add_child(down)
		if order.is_empty():
			list.add_child(UI.ink(Lang.t("labor.none"), 14))
	_open_window(d, refresh)


## Moves a category one place up (-1) or down (+1) among the categories that have jobs.
func move_labor(cat: String, dir: int) -> void:
	var w := world()
	var used := {}
	for b: Building in w.buildings.values():
		if b.def.workers > 0:
			used[b.def.cat] = true
	var lp := w.labor_priority
	var i := lp.find(cat)
	var j := i + dir
	while j >= 0 and j < lp.size() and not used.has(lp[j]):
		j += dir
	if i < 0 or j < 0 or j >= lp.size():
		return
	lp[i] = lp[j]
	lp[j] = cat
	w.labor_dirty = true
	city_policy_changed.emit()
	EconomySys.assign_labor(w)
	for d in _window_refresh.keys():
		if is_instance_valid(d):
			(_window_refresh[d] as Callable).call()


# =======================================================================================
# Speech bubbles
# =======================================================================================

## What a townsperson says out loud: their household's most pressing want, else small talk.
func bubble_line(wk: Walker) -> String:
	var home: Building = world().buildings.get(wk.home)
	if home != null and home.def.is_house():
		if home.hungry_days > 3 and Lang.has("say.need.food"):
			return Lang.t("say.need.food")
		for m in home.missing:
			if Lang.has("say.need." + m):
				return Lang.t("say.need." + m)
	return say_line(wk)


func _update_bubble(delta: float) -> void:
	_bubble_left -= delta
	if _bubble_left <= 0.0:
		_bubble.visible = false
		_bubble_wk = null
		if _bubble_left < -BUBBLE_GAP and game.speed() > 0 and not game.modal:
			_bubble_left = 0.0
			var pool: Array[Walker] = []
			var view := game.cam.view_rect().grow(-40.0)
			for wk in world().walkers:
				if wk.kind == Walker.Kind.STROLLER and view.has_point(game.map.walker_pos(wk)):
					pool.append(wk)
			if not pool.is_empty():
				_bubble_wk = pool[randi() % pool.size()]
				_bubble_label.text = bubble_line(_bubble_wk)
				_bubble_left = BUBBLE_SECONDS
				_bubble.visible = true
				_bubble.reset_size()
	if _bubble_wk != null:
		if _bubble_wk.dead:
			_bubble_left = 0.0
			return
		var p := root.to_ui(game.cam.map_to_screen(game.map.walker_pos(_bubble_wk) - Vector2(0, 30)))
		_bubble.position = (p - Vector2(_bubble.size.x * 0.5, _bubble.size.y)).round()
		_bubble.modulate.a = clampf(_bubble_left / 0.5, 0.0, 1.0)


# =======================================================================================
# Soldiers
# =======================================================================================

func _fill_squad(s: Squad) -> void:
	var w := world()
	_head(Lang.t(UnitDB.name_key(s.kind)), Assets.walker_icon(int(s.unit()["role"])))
	_line(Lang.t("squad.count", [s.n, s.n_max]) + "  ·  " + Lang.t("squad.state.%d" % clampi(s.state, 0, 4)),
		UI.PAPER if s.side == 0 else UI.RED)
	if s.side != 0:
		return
	_line(Lang.t("unit." + s.kind + ".desc"), UI.DIM, 13)
	_line(Lang.t("squad.stance"), UI.DIM, 13)
	var row := UI.hbox(4)
	_sel_body.add_child(row)
	for i in 3:
		var b := UI.button(Lang.t("stance.%d" % i), func() -> void:
			s.stance = i
			_refresh_selection())
		b.toggle_mode = true
		b.set_pressed_no_signal(s.stance == i)
		b.tooltip_text = Lang.t("stance.%d.desc" % i)
		row.add_child(b)
	_line(Lang.t("stance.%d.desc" % clampi(s.stance, 0, 2)), UI.DIM, 13)
	var row2 := UI.hbox(6)
	_sel_body.add_child(row2)
	row2.add_child(UI.button(Lang.t("squad.move"), game.tools.set_order))
	var camp := w.buildings.get(s.home) as Building
	if camp != null:
		row2.add_child(UI.button(Lang.t("squad.return"), func() -> void:
			game.order_squad(MilitarySys.camp_post(w, camp))))
	_line(Lang.t("squad.hint"), UI.DIM, 13)


func _fill_camp(b: Building) -> void:
	var w := world()
	var s := MilitarySys.squad_of(w, b)
	_line(Lang.t("garrison.count", [s.n if s != null else 0, b.def.garrison]))
	if MilitarySys.barracks_ratio(w) <= 0.0 or w.weapons <= 0:
		_line(Lang.t("garrison.need"), UI.YELLOW, 13)
	_line(Lang.t("garrison.unit"), UI.DIM, 13)
	var row := UI.hbox(4)
	_sel_body.add_child(row)
	for id: String in UnitDB.available(w.setting_id):
		var ub := UI.button(Lang.t(UnitDB.name_key(id)), func() -> void:
			b.unit = id
			_refresh_selection())
		ub.toggle_mode = true
		ub.set_pressed_no_signal(b.unit == id)
		ub.tooltip_text = Lang.t("unit." + id + ".desc")
		row.add_child(ub)
	if s != null:
		_sel_body.add_child(UI.button(Lang.t("garrison.select"), func() -> void:
			game.select_squad(s)
			game.cam.focus_tile(s.tile())))


func open_army() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("army.title"), Vector2(742, 0), false)
	var body := UI.vbox(9)
	d.body.add_child(body)
	var refresh := func() -> void:
		var w := world()
		# The city pauses while this register is open. Preserve the scroll position.
		if body.get_child_count() > 0:
			return
		UI.clear(body)
		var page := UI.paper(15)
		body.add_child(page)
		var header := UI.hbox(18)
		page.add_child(header)
		var holder := OfficerSys.holder(w, "army")
		var post := UI.vbox(4)
		post.alignment = BoxContainer.ALIGNMENT_CENTER
		header.add_child(post)
		if holder.is_empty():
			post.add_child(UI.icon_rect(BuildEmblems.icon("defense", Assets.skin), Vector2(90, 78)))
		else:
			post.add_child(_portrait(holder, Vector2(80, 96)))
		var badge := UI.ink(Lang.t("post.army") + " · " + (Lang.t("off.vacant") if holder.is_empty() else _officer_name(holder)), 13, true)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		post.add_child(badge)
		_paper_rule(header)
		var g := _stat_grid(header)
		_kv(g, Lang.t("army.troops"), Lang.num(w.troops()))
		_kv(g, Lang.t("army.weapons"), "%d / %d" % [w.weapons, Balance.WEAPONS_CAP], UI.YELLOW if w.weapons == 0 else UI.PAPER)
		_kv(g, Lang.t("army.walls"), Lang.num(w.wall_count()))
		_kv(g, Lang.t("army.threat"), Lang.t("threat.%d" % clampi(w.threat, 0, 3)))
		_kv(g, Lang.t("army.repelled"), Lang.num(w.raids_repelled))
		if MilitarySys.barracks_ratio(w) <= 0.0:
			body.add_child(UI.text(Lang.t("army.no_barracks"), 650, 14, UI.YELLOW))
		elif w.weapons <= 0:
			body.add_child(UI.text(Lang.t("army.no_weapons"), 650, 14, UI.YELLOW))
		body.add_child(HSeparator.new())
		# What is known of the enemy.
		if MilitarySys.raid_active(w):
			var row := UI.hbox(8)
			body.add_child(row)
			var l := UI.text(Lang.t("army.raid_active", ["raid." + str(w.raid["kind"]), MilitarySys.enemies(w)]), 510, 15, UI.RED)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			row.add_child(UI.button(Lang.t("army.show"), func() -> void:
				for s in w.squads:
					if s.side == 1 and not s.dead:
						close_top_window()
						game.cam.focus_tile(s.tile())
						break))
		elif not w.raid.is_empty() and bool(w.raid.get("warned", false)):
			var row := UI.hbox(8)
			body.add_child(row)
			row.add_child(UI.text(Lang.t("army.raid_coming", ["raid." + str(w.raid["kind"]), int(w.raid["eta"])]), 510, 15, UI.YELLOW))
			var from: Vector2i = w.raid.get("from", Vector2i(-1, -1))
			if from.x >= 0:
				row.add_child(UI.button(Lang.t("army.show"), func() -> void:
					close_top_window()
					game.cam.focus_tile(from)))
		elif w.threat <= 0:
			body.add_child(UI.text(Lang.t("army.raid_none"), 480, 14, UI.DIM))
		else:
			body.add_child(UI.text(Lang.t("army.raid_none" if MilitarySys.has_beacon(w) else "army.raid_unknown"), 480, 14, UI.DIM))
		body.add_child(HSeparator.new())
		body.add_child(UI.heading(Lang.t("army.companies"), 15))
		var scroll := _report_scroll(body, 46)
		var units := UI.vbox(7)
		units.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(units)
		units.minimum_size_changed.connect(func() -> void:
			scroll.custom_minimum_size.y = clampf(units.get_combined_minimum_size().y + 2, 46, 222))
		var any := false
		for s in w.squads:
			if s.side != 0 or s.dead:
				continue
			any = true
			var row := UI.hbox(8)
			units.add_child(row)
			row.add_child(UI.icon_rect(Assets.walker_icon(int(s.unit()["role"])), Vector2(40,52)))
			var l := UI.text("%s  %s  ·  %s  ·  %s" % [Lang.t(UnitDB.name_key(s.kind)), Lang.t("squad.count", [s.n, s.n_max]),
				Lang.t("stance.%d" % clampi(s.stance, 0, 2)), Lang.t("squad.state.%d" % clampi(s.state, 0, 4))], 420, 15)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(l)
			row.add_child(UI.button(Lang.t("army.show"), func() -> void:
				close_top_window()
				game.select_squad(s)
				game.cam.focus_tile(s.tile())))
		if not any:
			var has_camp := false
			for b: Building in w.buildings.values():
				if b.def.effect == "camp":
					has_camp = true
					break
			units.add_child(UI.text(Lang.t("army.empty" if has_camp else "army.no_camp"), 620, 14, UI.DIM))
	_open_window(d, refresh)


# =======================================================================================
# Officials
# =======================================================================================

func _portrait(o: Dictionary, size: Vector2) -> TextureRect:
	return UI.icon_rect(Portrait.sitter(o,world().setting_id,world().map_seed,int(size.x),Portrait.officer_mood(o)),size)


func _officer_name(o: Dictionary) -> String:
	return OfficerSys.name_of(o, Lang.locale, SettingDB.nation_of(world().setting_id))


func _stats_row(o: Dictionary) -> HBoxContainer:
	var row := UI.hbox(10)
	var best := ""
	for s in OfficerSys.STATS:
		if best == "" or int(o[s]) > int(o[best]):
			best = s
	for s in OfficerSys.STATS:
		var score := UI.ink("%s %d" % [Lang.t("stat." + s), int(o[s])], 13, s == best)
		if s == best:
			score.add_theme_color_override("font_color", INK_GAIN)
		row.add_child(score)
	return row


func _post_comparison(o: Dictionary, requested: String) -> Label:
	var w := world()
	var best := requested
	if best.is_empty():
		# Break ties in favour of a vacant post so the recommendation is usable.
		best = str(o.get("post", ""))
		for p: String in OfficerSys.POSTS:
			var score := OfficerSys.rating(o, p)
			if best.is_empty() or score > OfficerSys.rating(o, best) or (
				is_equal_approx(score, OfficerSys.rating(o, best)) and best != str(o.get("post", "")) and w.posts.has(best) and not w.posts.has(p)):
				best = p
	var current := OfficerSys.holder(w, best)
	var score := roundi(OfficerSys.rating(o, best) * 100.0)
	var delta := score - roundi(OfficerSys.bonus(w, best) * 100.0)
	var note := Lang.t("off.vacant")
	if not current.is_empty():
		note = Lang.t("report.incumbent") if int(current.id) == int(o.id) else Lang.t("report.delta", [_signed(delta)])
	var label := UI.ink("%s  +%d%%   ·   %s" % [Lang.t("post." + best), score, note], 14, true)
	label.add_theme_color_override("font_color", INK_LOSS if delta < 0 else INK_GAIN)
	return label


func _officer_detail(o: Dictionary, hired: bool) -> void:
	var d := Dialog.new(_officer_name(o) + "   ·   " + Lang.t("atelier.person"), Vector2(854, 0))
	d.name = "OfficerDetail"
	var page := UI.paper(16)
	d.body.add_child(page)
	var sheet := UI.vbox(12)
	page.add_child(sheet)
	var heading := UI.hbox(20)
	sheet.add_child(heading)
	var portrait := _portrait(o, Vector2(160, 192))
	portrait.name = "FullPortrait"
	heading.add_child(_mounted_portrait(portrait))
	var record := UI.vbox(6)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_child(record)
	record.add_child(UI.ink(_officer_name(o), 21, true))
	record.add_child(UI.ink(Lang.t("off.age", [int(o.age)]) + "   ·   " + Lang.t("off.salary", [int(o.salary)]), 15))
	if hired:
		var post := str(o.get("post", ""))
		record.add_child(UI.ink(Lang.t("off.unpost" if post.is_empty() else "post." + post), 15))
		record.add_child(UI.ink(Lang.t("off.loyalty", [int(o.loyalty)]), 15))
	else:
		record.add_child(UI.ink(Lang.t("off.hire", [OfficerSys.sign_cost(o)]), 15))
	_paper_rule(record)
	record.add_child(UI.ink(Lang.t("report.auto"), 13))
	record.add_child(_post_comparison(o, ""))
	_paper_rule(heading)
	var ratings := UI.vbox(10)
	ratings.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_child(ratings)
	for key: String in OfficerSys.STATS:
		var line := UI.hbox(9)
		ratings.add_child(line)
		var title := UI.ink(Lang.t("stat." + key), 14)
		title.custom_minimum_size.x = 88
		line.add_child(title)
		line.add_child(_ink_meter(float(o[key]) / 100.0, INK_GAIN, 100))
		var score := UI.ink(str(o[key]), 15, true)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score.custom_minimum_size.x = 30
		line.add_child(score)
	_paper_rule(sheet)
	var strip := UI.hbox(10)
	sheet.add_child(strip)
	strip.add_child(UI.ink(Lang.t("atelier.ratings"), 16, true))
	strip.add_child(UI.spacer())
	strip.add_child(UI.ink(Lang.t("atelier.profile_note"), 13))
	var rows := GridContainer.new()
	rows.columns = 2
	rows.add_theme_constant_override("h_separation", 26)
	rows.add_theme_constant_override("v_separation", 8)
	sheet.add_child(rows)
	for p: String in OfficerSys.POSTS:
		var value := _post_comparison(o, p)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(value)
	_open_window(d, func() -> void: pass)


func _officer_card(o: Dictionary, hired: bool, changed: Callable, compare: String) -> Control:
	var w := world()
	var card := UI.paper(10)
	var h := UI.hbox(12)
	card.add_child(h)
	h.add_child(_mounted_portrait(_portrait(o, Vector2(80, 96))))
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var top := UI.hbox(8)
	v.add_child(top)
	top.add_child(UI.ink(_officer_name(o), 17, true))
	top.add_child(UI.ink(Lang.t("off.age", [int(o["age"])]), 13))
	top.add_child(UI.ink(Lang.t("off.salary", [int(o["salary"])]), 13))
	if hired:
		var loy := int(float(o["loyalty"]))
		top.add_child(UI.label(Lang.t("off.loyalty", [loy]), 13, INK_LOSS if loy < 35 else (INK_GAIN if loy >= 70 else UI.INK)))
	elif bool(o.get("heir", false)):
		top.add_child(UI.label(Lang.t("off.heir"), 13, INK_OCHRE))
	v.add_child(_stats_row(o))
	v.add_child(_post_comparison(o, compare))
	var row := UI.hbox(6)
	v.add_child(row)
	var oid := int(o["id"])
	var actions := UI.vbox(6)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(actions)
	if hired:
		var pick := OptionButton.new()
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_item(Lang.t("off.unpost"), 0)
		for i in OfficerSys.POSTS.size():
			var p: String = OfficerSys.POSTS[i]
			pick.add_item("%s  +%d%%" % [Lang.t("post." + p), int(roundf(OfficerSys.rating(o, p) * 100.0))], i + 1)
		pick.selected = OfficerSys.POSTS.find(str(o["post"])) + 1
		pick.item_selected.connect(func(i: int) -> void:
			OfficerSys.appoint(w, oid, OfficerSys.POSTS[i - 1] if i > 0 else "")
			Sfx.play("click")
			changed.call())
		row.add_child(pick)
		row.add_child(UI.button(Lang.t("off.raise"), func() -> void:
			OfficerSys.raise_pay(w, oid)
			changed.call()))
		row.add_child(UI.button(Lang.t("off.dismiss"), func() -> void:
			OfficerSys.dismiss(w, oid)
			changed.call()))
	else:
		var hb := UI.button(Lang.t("off.hire", [OfficerSys.sign_cost(o)]), func() -> void:
			if OfficerSys.hire(w, oid):
				Sfx.play("coin")
			else:
				Sfx.play("error")
			changed.call())
		hb.disabled = w.officers.size() >= OfficerSys.MAX_OFFICERS or (not w.sandbox and w.money < OfficerSys.sign_cost(o))
		hb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.custom_minimum_size = Vector2(96, 38)
		actions.add_child(hb)
	var details := UI.button(Lang.t("atelier.person"), _officer_detail.bind(o, hired), 96)
	details.name = "OfficerProfile"
	actions.add_child(details)
	return card


func open_officers() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("off.title"), Vector2(1098, 0), false)
	var cols := UI.hbox(14)
	d.body.add_child(cols)
	var posts := _report_scroll(cols, 488)
	posts.custom_minimum_size.x = 304
	posts.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var left := UI.vbox(5)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	posts.add_child(left)
	cols.add_child(VSeparator.new())
	var scroll := _report_scroll(cols, 488)
	scroll.custom_minimum_size.x = 682
	var right := UI.vbox(6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(right)
	var filter_row := UI.hbox(10)
	d.body.add_child(filter_row)
	filter_row.add_child(UI.heading(Lang.t("report.compare"), 15))
	var compare := OptionButton.new()
	compare.name = "ComparePost"
	compare.add_item(Lang.t("report.auto"))
	for p: String in OfficerSys.POSTS:
		compare.add_item(Lang.t("post." + p))
	filter_row.add_child(compare)
	filter_row.add_child(UI.spacer())
	var payroll := UI.label("", 14, UI.PAPER)
	filter_row.add_child(payroll)
	var state := {"sig": "", "post": ""}
	var changed := func() -> void:
		city_policy_changed.emit()
		state["sig"] = ""
		if _window_refresh.has(d):
			(_window_refresh[d] as Callable).call()
	var rebuild := func() -> void:
		var w := world()
		UI.clear(left)
		UI.clear(right)
		left.add_child(UI.heading(Lang.t("off.posts"), 15))
		for p in OfficerSys.POSTS:
			var o := OfficerSys.holder(w, p)
			var row := UI.hbox(6)
			left.add_child(row)
			var name_l := UI.label(Lang.t("post." + p), 14, UI.PAPER)
			name_l.custom_minimum_size.x = 76
			row.add_child(name_l)
			if o.is_empty():
				row.add_child(UI.label(Lang.t("off.vacant"), 13, UI.DIM))
			else:
				row.add_child(UI.label(_officer_name(o), 14, UI.GOLD))
				row.add_child(UI.label("+%d%%" % int(roundf(OfficerSys.rating(o, p) * 100.0)), 13, UI.GREEN))
			left.add_child(UI.text(Lang.t("post." + p + ".desc"), 240, 13, UI.DIM))
		payroll.text = Lang.t("off.payroll", [OfficerSys.payroll(w)])
		right.add_child(UI.heading(Lang.t("off.roster"), 15))
		if w.officers.is_empty():
			right.add_child(UI.text(Lang.t("off.none"), 560, 13, UI.DIM))
		for o in w.officers:
			right.add_child(_officer_card(o, true, changed, state.post))
		right.add_child(UI.heading(Lang.t("off.candidates"), 15))
		if w.candidates.is_empty():
			right.add_child(UI.text(Lang.t("off.no_candidates"), 560, 13, UI.DIM))
		if w.officers.size() >= OfficerSys.MAX_OFFICERS:
			right.add_child(UI.text(Lang.t("off.full", [OfficerSys.MAX_OFFICERS]), 560, 13, UI.YELLOW))
		for o in w.candidates:
			right.add_child(_officer_card(o, false, changed, state.post))
	compare.item_selected.connect(func(i: int) -> void:
		state.post = "" if i == 0 else OfficerSys.POSTS[i - 1]
		rebuild.call())
	# Rebuilt only when something changed, so an open drop-down is not torn away.
	_open_window(d, func() -> void:
		var w := world()
		var sig := "%d|%d|%d" % [w.officers.size(), w.candidates.size(), w.money]
		for o in w.officers:
			sig += "|%d:%s:%d:%d" % [int(o["id"]), str(o["post"]), int(float(o["loyalty"])), int(o["salary"])]
		for o in w.candidates:
			sig += "|c%d" % int(o["id"])
		if sig != str(state["sig"]):
			state["sig"] = sig
			rebuild.call())


# =======================================================================================
# Trends
# =======================================================================================

func open_graphs() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("stats.graphs"), Vector2(904, 0), false)
	var w := world()
	var hist := w.history
	var toolbar := UI.hbox(12)
	d.body.add_child(toolbar)
	toolbar.add_child(UI.icon_rect(UI.Folio.sign_texture("graphs"), Vector2(24, 24)))
	toolbar.add_child(UI.heading(Lang.t("atelier.series", [hist.size()]), 16))
	toolbar.add_child(UI.spacer())
	var span := OptionButton.new()
	span.name = "HistoryRange"
	for months: int in [12, 60, 240]:
		span.add_item(Lang.t("atelier.months", [months]), months)
	span.select(2 if hist.size() > 60 else (1 if hist.size() > 12 else 0))
	span.disabled = hist.size() <= 12
	span.tooltip_text = Lang.t("atelier.span")
	toolbar.add_child(span)
	var paper := UI.paper(15)
	d.body.add_child(paper)
	var sheet := UI.vbox(12)
	paper.add_child(sheet)
	var delta := UI.hbox(12)
	sheet.add_child(delta)
	var series := [["pop", UI.PAPER], ["money", UI.GOLD], ["food", UI.GREEN], ["sent", UI.RED]]
	if hist.size() < 2:
		var now := [w.pop, w.money, w.food_total(), int(w.sentiment)]
		delta.add_child(UI.ink(Lang.t("atelier.current"), 15, true))
		for i in series.size():
			_paper_rule(delta)
			_report_measure(delta, Lang.t("graph." + str(series[i][0])), Lang.num(now[i]), INK_GAIN if now[i] >= 0 else INK_LOSS)
		_paper_rule(sheet)
		sheet.add_child(UI.ink_text(Lang.t("atelier.pending"), 770, 15))
		_open_window(d, func() -> void: pass)
		return
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	d.body.add_child(grid)
	var graphs: Array[Graph] = []
	for s: Array in series:
		var g := Graph.new(Lang.t("graph." + str(s[0])), s[1])
		g.custom_minimum_size = Vector2(390, 172)
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border := PanelContainer.new()
		border.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		border.add_theme_stylebox_override("panel", UI.surface(UI.lacquer(), Color(s[1], 0.45), 7, 8))
		grid.add_child(border)
		border.add_child(g)
		graphs.append(g)
	var redraw := func() -> void:
		var from := maxi(0, hist.size() - span.get_selected_id())
		var a: Dictionary = hist[from]
		var b: Dictionary = hist[hist.size() - 1]
		UI.clear(delta)
		delta.add_child(UI.ink(Lang.t("report.last"), 14, true))
		for i in series.size():
			var key := str(series[i][0])
			var change := int(b.get(key, 0)) - int(hist[-2].get(key, 0))
			delta.add_child(UI.spacer())
			delta.add_child(UI.ink(Lang.t("graph." + key), 14))
			delta.add_child(UI.label(_signed(change), 14, INK_GAIN if change > 0 else (INK_LOSS if change < 0 else UI.INK)))
			var vals := PackedFloat32Array()
			for k in range(from, hist.size()):
				vals.append(float(hist[k].get(str(series[i][0]), 0)))
			graphs[i].set_values(vals, Lang.date(int(a["y"]), int(a["m"])), Lang.date(int(b["y"]), int(b["m"])))
	span.item_selected.connect(func(_index: int) -> void: redraw.call())
	redraw.call()
	_open_window(d, func() -> void: pass)


# =======================================================================================
# The harbour and the world chart
# =======================================================================================

func open_world(tab: String = "") -> void:
	for d in _windows:
		if d is WorldWindow and is_instance_valid(d):
			if tab != "":
				(d as WorldWindow).show_tab(tab)
			return
	var win := WorldWindow.new(world())
	if tab != "":
		win.tab = tab
	_open_window(win, win.refresh)


func _fill_port(b: Building) -> void:
	var w := world()
	match b.def.effect:
		"shipyard":
			var on_slip := 0
			for s in w.ships:
				if str(s["state"]) == "build":
					on_slip += 1
					_line(Lang.t("world.st.build", [int(s["t"]), int(s["days"])]), UI.GOLD, 13)
			if on_slip == 0:
				_line(Lang.t("port.yard_idle"), UI.DIM, 13)
			_line(Lang.t("world.berths", [w.ships.size(), TradeSys.berths(w)]), UI.DIM, 13)
			_sel_body.add_child(UI.button(Lang.t("port.open_ships"), func() -> void: open_world("ships")))
		"tradepost":
			_line(Lang.t("port.office_info", [int(TradeSys.VISITOR_UNITS * b.staff_ratio())]), UI.DIM, 13)
			_sel_body.add_child(UI.button(Lang.t("port.open_goods"), func() -> void: open_world("goods")))
		_:
			_line(Lang.t("world.berths", [w.ships.size(), TradeSys.berths(w)]), UI.DIM, 13)
			for lane in game.map.harbor.lanes:
				if lane.pier == b.id and lane.id > 0:
					var ship := TradeSys.find(w,lane.id)
					if not ship.is_empty():
						var button := UI.button(Lang.t("ship.name",["ship."+str(ship.kind),int(ship.id)]),game.select_ship.bind(lane.id))
						button.icon = lane.sprite.texture
						button.expand_icon = true
						button.add_theme_constant_override("icon_max_width",32)
						button.custom_minimum_size.y = 40
						_sel_body.add_child(button)
			_sel_body.add_child(UI.button(Lang.t("port.open_chart"), func() -> void: open_world()))
