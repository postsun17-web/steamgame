class_name Hud
extends CanvasLayer
## In-game interface: top bar (city, resources, date, speed), notices on the left,
## minimap and city buttons on the right, build menu along the bottom, and the info
## panel for whatever is selected.

const MENU_CATS := MenuData.CATS
const CAT_SPRITE := {
	"housing": "house2_0", "food": "farmhut_0", "industry": "lumber_0", "commerce": "market_0",
	"public": "well_0", "culture": "garden_0", "port": "dock_0",
}
const NOTICE_SECONDS := 28.0
const MAX_NOTICES := 6
const KIND_COLOR := {"good": UI.GREEN, "warn": UI.YELLOW, "bad": UI.RED, "info": UI.PAPER}

var game: Game
var root: UiRoot

var _stat: Dictionary = {}
var _date: Label
var _city: Label
var _speed_btns: Array[Button] = []
var _notices: VBoxContainer
var _bar: PanelContainer
var _cat_btns: Dictionary = {}
var _sub: PanelContainer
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
var _windows: Array[Dialog] = []
var _window_refresh: Dictionary = {}
var _tick: float = 0.0
var _slow: float = 0.0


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
	var box := UI.hbox(4)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	box.tooltip_text = Lang.t(tip_key)
	var ic := Assets.icon(icon_name)
	if ic != null:
		box.add_child(UI.icon_rect(ic, Vector2(22, 22)))
	else:
		box.add_child(UI.label(Lang.t(tip_key), 13, UI.DIM))
	var l := UI.label("0", 16)
	l.custom_minimum_size.x = min_w
	box.add_child(l)
	_stat[id] = l
	parent.add_child(box)


func _build_top() -> void:
	var top := UI.panel("bar", 4)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	root.add_child(top)
	var h := UI.hbox(14)
	top.add_child(h)
	var menu := UI.button(Lang.t("hud.menu"), func() -> void: game.menu_requested.emit(), 70)
	menu.tooltip_text = "Esc"
	h.add_child(menu)
	_city = UI.heading(world().city_name, 18)
	h.add_child(_city)
	h.add_child(UI.spacer())
	_stat_item(h, "money", "coin", "hud.money", 70)
	_stat_item(h, "pop", "pop", "hud.pop", 70)
	_stat_item(h, "food", "food", "hud.food", 50)
	_stat_item(h, "mood", "mood", "hud.mood", 34)
	_stat_item(h, "wood", "wood", "hud.wood", 40)
	_stat_item(h, "stone", "stone", "hud.stone", 40)
	h.add_child(UI.spacer())
	_date = UI.label("", 16, UI.GOLD)
	_date.custom_minimum_size.x = 150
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


func _build_right() -> void:
	var p := UI.panel("panel", 6)
	p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = -6
	p.offset_top = 50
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
	var row2 := UI.hbox(4)
	v.add_child(row2)
	var st := UI.button(Lang.t("hud.stats"), open_stats)
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(st)
	var fin := UI.button(Lang.t("hud.finance"), open_finance)
	fin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(fin)
	_overlay_btn = OptionButton.new()
	_overlay_btn.focus_mode = Control.FOCUS_NONE
	_overlay_btn.tooltip_text = Lang.t("hud.overlay")
	for i in MapView.OVERLAYS.size():
		_overlay_btn.add_item(Lang.t("overlay." + MapView.OVERLAYS[i]), i)
	_overlay_btn.selected = maxi(0, MapView.OVERLAYS.find(game.map.overlay))
	_overlay_btn.item_selected.connect(func(i: int) -> void:
		Sfx.play("click")
		game.map.set_overlay(MapView.OVERLAYS[i]))
	v.add_child(_overlay_btn)


func _build_left() -> void:
	_notices = UI.vbox(4)
	_notices.position = Vector2(8, 54)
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
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = size
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_constant_override("icon_max_width", int(size.x - 18))
	b.clip_text = true
	return b


func _build_bottom() -> void:
	_bar = UI.panel("bar", 4)
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(_bar)
	var h := UI.hbox(4)
	_bar.add_child(h)
	for cat in MENU_CATS:
		if cat != "road" and BuildingDB.in_category(cat).is_empty():
			continue
		var tex: Texture2D = _road_icon() if cat == "road" else Assets.sprite(CAT_SPRITE[cat])
		var b := _menu_button(Lang.t("cat." + cat), tex, _toggle_cat.bind(cat), Vector2(84, 66))
		b.toggle_mode = true
		h.add_child(b)
		_cat_btns[cat] = b
	h.add_child(UI.spacer())
	var undo := _menu_button(Lang.t("hud.undo"), Assets.icon("undo"), game.tools.undo, Vector2(84, 66))
	undo.tooltip_text = "Ctrl+Z"
	h.add_child(undo)
	var dem := _menu_button(Lang.t("cat.demolish"), Assets.icon("demolish"), func() -> void:
		_close_sub()
		game.tools.set_demolish(), Vector2(84, 66))
	dem.toggle_mode = true
	dem.tooltip_text = "X"
	h.add_child(dem)
	_cat_btns["demolish"] = dem

	_sub = UI.panel("panel", 6)
	_sub.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sub.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sub.offset_left = 6
	_sub.offset_bottom = -86
	_sub.visible = false
	root.add_child(_sub)
	var v := UI.vbox(6)
	_sub.add_child(v)
	_sub_row = UI.hbox(4)
	v.add_child(_sub_row)
	_sub_desc = UI.text("", 420, 13, UI.DIM)
	v.add_child(_sub_desc)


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
	_sel_body = UI.vbox(4)
	_sel.add_child(_sel_body)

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


# =======================================================================================
# Build menu
# =======================================================================================

func _toggle_cat(cat: String) -> void:
	if _open_cat == cat:
		_close_sub()
		return
	_open_cat = cat
	for c in _cat_btns:
		(_cat_btns[c] as Button).set_pressed_no_signal(c == cat)
	UI.clear(_sub_row)
	_sub_desc.text = ""
	if cat == "road":
		_add_item(Lang.t("tool.road"), Balance.ROAD_COST, _road_icon(), func() -> void: game.tools.set_road(Terrain.ROAD_DIRT), Lang.t("tool.road.desc"))
		_add_item(Lang.t("tool.paved"), Balance.PAVED_ROAD_COST, _paved_icon(), func() -> void: game.tools.set_road(Terrain.ROAD_PAVED),
			Lang.t("tool.paved.desc", [Balance.PAVED_ROAD_STONE]))
		_add_item(Lang.t("tool.bridge"), Balance.BRIDGE_COST, Assets.sprite("bridge_0"), func() -> void: game.tools.set_road(Terrain.ROAD_BRIDGE),
			Lang.t("tool.bridge.desc", [Balance.BRIDGE_WOOD]))
	else:
		for d in BuildingDB.in_category(cat):
			var sp := d.sprite + "_0"
			if d.is_house():
				sp = "house1_0"
			elif d.farm != "":
				sp = d.sprite + "_2"
			_add_item(Lang.t(d.name_key()), d.cost, Assets.sprite(sp), game.tools.set_build.bind(d.id), describe_def(d))
	_sub.visible = true
	_sub.reset_size()


func _paved_icon() -> Texture2D:
	var at := AtlasTexture.new()
	at.atlas = Assets.roads_tex
	var c := AtlasLayout.road_cell(1, 5)
	at.region = Rect2(c.x * 64, c.y * 32, 64, 32)
	return at


func _add_item(caption: String, cost: int, tex: Texture2D, on_press: Callable, desc: String) -> void:
	var b := _menu_button("%s\n%s" % [caption, Lang.t("unit.coins", [cost])], tex, on_press, Vector2(104, 88))
	b.mouse_entered.connect(func() -> void: _sub_desc.text = desc)
	_sub_row.add_child(b)
	if _sub_desc.text == "":
		_sub_desc.text = desc


func _close_sub() -> void:
	_open_cat = ""
	_sub.visible = false
	for c in _cat_btns:
		if c != "demolish":
			(_cat_btns[c] as Button).set_pressed_no_signal(false)


func _on_tool_changed() -> void:
	var t := game.tools
	(_cat_btns["demolish"] as Button).set_pressed_no_signal(t.mode == BuildTools.Mode.DEMOLISH)
	if t.mode == BuildTools.Mode.SELECT:
		_close_sub()
	elif t.mode == BuildTools.Mode.BUILD and _open_cat != t.def.cat:
		_open_cat = ""
		_toggle_cat(t.def.cat)
	elif t.mode == BuildTools.Mode.ROAD and _open_cat != "road":
		_open_cat = ""
		_toggle_cat("road")


## One paragraph describing a building type: cost, workers, upkeep and where it can go.
func describe_def(d: BuildingDef) -> String:
	var parts: Array[String] = []
	var cost := Lang.t("unit.coins", [d.cost])
	if d.wood > 0:
		cost += " · " + Lang.t("info.wood_n", [d.wood])
	if d.stone > 0:
		cost += " · " + Lang.t("info.stone_n", [d.stone])
	parts.append(Lang.t("info.cost", [cost]))
	if d.workers > 0:
		parts.append(Lang.t("info.workers_need", [d.workers]))
	if d.upkeep > 0:
		parts.append(Lang.t("info.upkeep", [d.upkeep]))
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
	var bar_off := -(_bar.size.y + 4.0)
	if absf(_sub.offset_bottom - bar_off) > 0.5:
		_sub.offset_bottom = bar_off
		_sel.offset_bottom = bar_off
	if _slow >= 0.5 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_slow = 0.0
		_refresh_selection()
		for d in _window_refresh.keys():
			if is_instance_valid(d):
				(_window_refresh[d] as Callable).call()
			else:
				_window_refresh.erase(d)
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
	_set_stat("money", Lang.num(w.money), UI.RED if w.money < 0 else UI.PAPER)
	_set_stat("pop", "%s / %s" % [Lang.num(w.pop), Lang.num(maxi(w.housing_cap, w.pop))], UI.PAPER)
	var food := w.food_total()
	var months := float(food) / maxf(1.0, w.pop * Balance.FOOD_PER_PERSON_MONTH)
	_set_stat("food", Lang.num(food), UI.RED if months < 1.0 else UI.PAPER)
	var mood := int(w.sentiment)
	_set_stat("mood", str(mood), UI.RED if mood < 35 else (UI.GREEN if mood >= 70 else UI.PAPER))
	_set_stat("wood", Lang.num(w.stock("wood")), UI.PAPER)
	_set_stat("stone", Lang.num(w.stock("stone")), UI.PAPER)
	_date.text = "%s · %s" % [Lang.date(w.year, w.month), Lang.season_name(w.season())]


func _set_stat(id: String, value: String, color: Color) -> void:
	var l: Label = _stat.get(id)
	if l == null:
		return
	l.text = value
	l.add_theme_color_override("font_color", color)


func refresh_speed() -> void:
	for i in _speed_btns.size():
		_speed_btns[i].set_pressed_no_signal(i == game.speed_index)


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
		if n.get_meta("text", "") == text:
			n.set_meta("ttl", NOTICE_SECONDS)
			(n as Control).modulate.a = 1.0
			return
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_stylebox_override("normal", Assets.box("tip", 4))
	b.add_theme_stylebox_override("hover", Assets.box("tip", 4))
	b.add_theme_stylebox_override("pressed", Assets.box("tip", 4))
	b.add_theme_font_size_override("font_size", 14)
	var col: Color = KIND_COLOR.get(kind, UI.PAPER)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", col.lightened(0.3))
	b.set_meta("ttl", NOTICE_SECONDS)
	b.set_meta("text", text)
	if tile.x >= 0:
		b.tooltip_text = Lang.t("hud.notice_go")
		b.pressed.connect(func() -> void: game.cam.focus_tile(tile))
	_notices.add_child(b)
	while _notices.get_child_count() > MAX_NOTICES:
		var first := _notices.get_child(0)
		_notices.remove_child(first)
		first.queue_free()
	Sfx.play("harvest" if key == "notice.harvest" else "notice_" + kind, 0.0, 0.5)


# =======================================================================================
# Selection panel
# =======================================================================================

func show_selection() -> void:
	_refresh_selection()


func _line(text: String, color: Color = UI.PAPER, size: int = 14) -> void:
	_sel_body.add_child(UI.text(text, 300, size, color))


func _refresh_selection() -> void:
	var b := game.selected_building
	var wk := game.selected_walker
	if b != null and not world().buildings.has(b.id):
		game.selected_building = null
		b = null
	if wk != null and (wk.dead or not world().walkers.has(wk)):
		game.selected_walker = null
		wk = null
	if b == null and wk == null:
		_sel.visible = false
		return
	UI.clear(_sel_body)
	if b != null:
		_fill_building(b)
	else:
		_fill_walker(wk)
	_sel.visible = true
	_sel.reset_size()


func _head(title: String, tex: Texture2D) -> void:
	var h := UI.hbox(8)
	_sel_body.add_child(h)
	if tex != null:
		h.add_child(UI.icon_rect(tex, Vector2(44, 44)))
	var name_l := UI.heading(title, 17)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(name_l)
	var x := UI.button("×", game.clear_selection)
	x.custom_minimum_size = Vector2(28, 24)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(x)


func _fill_building(b: Building) -> void:
	var w := world()
	var d := b.def
	var title := Lang.t(HousingDB.tier(b.tier)["key"]) if d.is_house() else Lang.t(d.name_key())
	_head(title, Assets.sprite(game.map.sprite_name(b)))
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
		if b.pop > 0:
			var months := float(b.stored_food()) / maxf(1.0, b.pop * Balance.FOOD_PER_PERSON_MONTH)
			_line(Lang.t("info.larder", [b.stored_food(), "%.1f" % months]), UI.RED if months < 0.3 else UI.PAPER)
			if w.water_cov[b.y * w.w + b.x] <= 0:
				_line(Lang.t("info.no_water"), UI.YELLOW)
			_line(Lang.t("info.house_tax", ["%.1f" % (b.pop * HousingDB.tax(b.tier) * w.tax_rate / float(Balance.BASE_TAX_RATE))]), UI.DIM, 13)
		else:
			_line(Lang.t("info.empty_lot"), UI.DIM)
		if b.tier >= HousingDB.MAX_TIER:
			_line(Lang.t("info.top_tier"), UI.GREEN)
		elif not b.missing.is_empty():
			var names: Array[String] = []
			for m in b.missing:
				names.append(Lang.t("need." + m))
			_line(Lang.t("info.missing", [", ".join(names)]), UI.YELLOW)
	else:
		if d.workers > 0:
			_line(Lang.t("info.workers", [b.staff, d.workers]), UI.YELLOW if b.staff < d.workers else UI.PAPER)
		if d.farm != "":
			_line(Lang.t("info.crop", [int(b.grow * 100.0), int(w.soil_quality(b) * 100.0)]))
			var months: Array[String] = []
			if d.farm == "paddy":
				months.append(Lang.t("date.m%d" % Balance.PADDY_HARVEST_MONTH))
			else:
				for m in Balance.FIELD_HARVEST_MONTHS:
					months.append(Lang.t("date.m%d" % m))
			_line(Lang.t("info.harvest_in", [", ".join(months)]), UI.DIM, 13)
		elif d.produce != "" and d.cycle_days > 0:
			_line(Lang.t("info.producing", [Goods.name_key(d.produce), int(b.prog * 100.0)]))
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
			w.labor_dirty = true
			w.building_changed.emit(b)
			_refresh_selection()))
	if not d.unique:
		row.add_child(UI.button(Lang.t("info.demolish"), func() -> void:
			w.demolish(b.x, b.y)
			Sfx.play("demolish")
			game.clear_selection()))


func _fill_walker(wk: Walker) -> void:
	var w := world()
	var who := Names.person(wk.seed, wk.role, Lang.locale)
	var title: String = who["name"]
	if wk.count > 1:
		title = Lang.t("info.group", [title, wk.count - 1])
	_head(title, Assets.walker_icon(wk.role))
	_line(Lang.t("info.age_job", [str(who["age"]), "role." + Roles.id_of(wk.role)]))
	var home: Building = w.buildings.get(wk.home)
	var dest: Building = w.buildings.get(wk.dest)
	match wk.kind:
		Walker.Kind.STROLLER, Walker.Kind.EMIGRANT:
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
			act = "act.buy" if wk.state == Walker.State.OUT else "act.buy_back"
	var act_args: Array = []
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
		if w.water_cov[house.y * w.w + house.x] <= 0:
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
	_line("“%s”" % say_line(wk), UI.DIM, 13)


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


func _kv(grid: GridContainer, key: String, value: String, color: Color = UI.PAPER) -> void:
	grid.add_child(UI.label(key, 14, UI.DIM))
	var v := UI.label(value, 14, color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(v)


func open_stats() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("stats.title"), Vector2(380, 0), false)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	d.body.add_child(grid)
	_open_window(d, func() -> void:
		var w := world()
		UI.clear(grid)
		_kv(grid, Lang.t("stats.pop"), "%s / %s" % [Lang.num(w.pop), Lang.num(w.housing_cap)])
		var tiers := {}
		for b: Building in w.buildings.values():
			if b.def.is_house():
				tiers[b.tier] = int(tiers.get(b.tier, 0)) + 1
		for t in range(HousingDB.MAX_TIER, -1, -1):
			if tiers.has(t):
				_kv(grid, "  " + Lang.t(HousingDB.tier(t)["key"]), Lang.num(tiers[t]))
		_kv(grid, Lang.t("stats.workforce"), Lang.num(w.workforce))
		_kv(grid, Lang.t("stats.employed"), "%s / %s" % [Lang.num(w.employed), Lang.num(w.jobs)],
			UI.YELLOW if w.jobs > w.workforce else UI.PAPER)
		var idle := maxi(0, w.workforce - w.employed)
		_kv(grid, Lang.t("stats.unemployed"), Lang.num(idle), UI.YELLOW if w.workforce > 0 and idle * 100 / maxi(1, w.workforce) > 15 else UI.PAPER)
		_kv(grid, Lang.t("stats.mood"), str(int(w.sentiment)))
		for g in Goods.ALL:
			var n := w.stock(g)
			if Goods.is_food(g):
				n = 0
				for b: Building in w.buildings.values():
					if b.def.store_food > 0:
						n += b.stored(g)
			if n > 0:
				_kv(grid, Lang.t(Goods.name_key(g)), Lang.num(n)))


func open_finance() -> void:
	close_top_window()
	var d := Dialog.new(Lang.t("fin.title"), Vector2(420, 0), false)
	var tax_l := UI.label("", 15)
	var wage_l := UI.label("", 15)
	var rows: Array = [
		[Lang.t("fin.tax_rate"), tax_l, func(dv: int) -> void: world().tax_rate = clampi(world().tax_rate + dv, Balance.TAX_MIN, Balance.TAX_MAX)],
		[Lang.t("fin.wage"), wage_l, func(dv: int) -> void: world().wage = clampi(world().wage + dv, 4, 30)],
	]
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 4)
	var refresh := func() -> void:
		var w := world()
		tax_l.text = "%d%%" % w.tax_rate
		wage_l.text = Lang.t("unit.coins", [w.wage])
		UI.clear(grid)
		_kv(grid, Lang.t("fin.treasury"), Lang.t("unit.coins", [w.money]), UI.RED if w.money < 0 else UI.GOLD)
		grid.add_child(UI.heading(Lang.t("fin.last_month"), 14))
		grid.add_child(UI.gap(1))
		var total := 0
		for cat in ["tax", "wage", "upkeep", "build", "interest"]:
			var v := int(w.last_ledger.get(cat, 0))
			total += v
			if v != 0 or cat == "tax" or cat == "wage" or cat == "upkeep":
				_kv(grid, Lang.t("fin.cat." + cat), ("+" if v > 0 else "") + Lang.num(v), UI.GREEN if v > 0 else (UI.RED if v < 0 else UI.PAPER))
		_kv(grid, Lang.t("fin.balance"), ("+" if total > 0 else "") + Lang.num(total), UI.GREEN if total >= 0 else UI.RED)
	for r in rows:
		var row := UI.hbox(8)
		d.body.add_child(row)
		var name_l := UI.label(r[0], 15)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)
		var change: Callable = r[2]
		var minus := UI.button("−", func() -> void:
			change.call(-1)
			refresh.call())
		minus.custom_minimum_size = Vector2(32, 26)
		row.add_child(minus)
		var val: Label = r[1]
		val.custom_minimum_size.x = 64
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(val)
		var plus := UI.button("+", func() -> void:
			change.call(1)
			refresh.call())
		plus.custom_minimum_size = Vector2(32, 26)
		row.add_child(plus)
	d.body.add_child(UI.text(Lang.t("fin.hint"), 400, 13, UI.DIM))
	d.body.add_child(HSeparator.new())
	d.body.add_child(grid)
	_open_window(d, refresh)
