class_name Screens
extends RefCounted
## Builders for the menu windows: new game, save / load, settings, pause menu and the
## sound test. Each returns a Dialog; the caller (Main) adds it to the menu layer.

const AUTOSAVE_CHOICES: Array[int] = [0, 1, 3, 6, 12]
const SCALE_CHOICES: Array[float] = [0.0, 1.0, 1.25, 1.5, 2.0]


static func _option(items: Array, selected: int, on_pick: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	for i in items.size():
		o.add_item(str(items[i]), i)
	o.selected = clampi(selected, 0, maxi(0, items.size() - 1))
	o.item_selected.connect(func(i: int) -> void:
		Sfx.play("click")
		on_pick.call(i))
	return o


static func _row(parent: Node, caption: String, control: Control, label_w: float = 130.0) -> void:
	var h := UI.hbox(10)
	var l := UI.label(caption, 15, UI.DIM)
	l.custom_minimum_size.x = label_w
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	parent.add_child(h)


# =======================================================================================
# New game (custom mode): any nation and era, any map
# =======================================================================================

## A row of buttons of which one is lit; returns the buttons so the caller can relight.
static func _choice_row(parent: Node, captions: Array, selected: int, on_pick: Callable, min_w: float = 0.0) -> Array[Button]:
	var row := UI.hbox(4)
	parent.add_child(row)
	var btns: Array[Button] = []
	for i in captions.size():
		var b := UI.button(str(captions[i]), func() -> void: on_pick.call(i), min_w)
		b.toggle_mode = true
		b.button_pressed = i == selected
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		btns.append(b)
	return btns


static func _light(btns: Array[Button], selected: int) -> void:
	for i in btns.size():
		btns[i].set_pressed_no_signal(i == selected)


static func new_game(on_start: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("new.title"), Vector2(1010, 0))
	var first := SettingDB.get_setting(Settings.last_setting)
	var opts := {
		"setting": first["id"], "mode": "free", "difficulty": 1,
		"map_kind": first["map"], "seed": randi() % 900000 + 1000, "size": 128,
		"city": Lang.t(SettingDB.city_key(first["id"])),
	}
	var state := {"nation": first["nation"], "era": int(first["era"]), "city_edited": false}

	var cols := UI.hbox(16)
	d.body.add_child(cols)
	var left := UI.vbox(8)
	left.custom_minimum_size.x = 440
	cols.add_child(left)
	var right := UI.vbox(8)
	right.custom_minimum_size.x = 500
	cols.add_child(right)

	# ---- Left: where and when ---------------------------------------------------------
	var nation_names: Array = []
	for n in SettingDB.NATIONS:
		nation_names.append(Lang.t("nation." + n))
	var era_names: Array = []
	for e in SettingDB.ERAS:
		era_names.append(Lang.t("era.%d" % e))
	var pick_nation: Array[Callable] = [Callable()]
	var pick_era: Array[Callable] = [Callable()]
	left.add_child(UI.label(Lang.t("new.nation"), 13, UI.DIM))
	var nation_btns := _choice_row(left, nation_names, SettingDB.NATIONS.find(state["nation"]), func(i: int) -> void: pick_nation[0].call(i))
	left.add_child(UI.label(Lang.t("new.era"), 13, UI.DIM))
	var era_grid := GridContainer.new()
	era_grid.columns = 2
	era_grid.add_theme_constant_override("h_separation", 4)
	era_grid.add_theme_constant_override("v_separation", 4)
	left.add_child(era_grid)
	var era_btns: Array[Button] = []
	for e in SettingDB.ERAS:
		var b := UI.button(era_names[e], func() -> void: pick_era[0].call(e))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		era_grid.add_child(b)
		era_btns.append(b)

	var scene := TextureRect.new()
	scene.custom_minimum_size = Vector2(430, 250)
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var scene_frame := UI.panel("inset", 4)
	scene_frame.add_child(scene)
	left.add_child(scene_frame)
	var setting_name := UI.text("", 430, 17, UI.GOLD)
	left.add_child(setting_name)
	var setting_desc := UI.text("", 430, 13, UI.PAPER)
	setting_desc.custom_minimum_size.y = 58
	left.add_child(setting_desc)

	# ---- Right: the map and the rules -------------------------------------------------
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(330, 165)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var frame := UI.panel("inset", 4)
	frame.add_child(preview)
	right.add_child(frame)
	var map_note := UI.text("", 490, 13, UI.DIM)
	map_note.custom_minimum_size.y = 38
	right.add_child(map_note)
	var update_preview := func() -> void:
		var w := World.new()
		MapGen.generate(w, opts["map_kind"], int(opts["seed"]), int(opts["size"]))
		var s := MapGen.find_start(w)
		var img := Minimap.render(w)
		var mp := Vector2i(s.x - s.y + w.h - 1, (s.x + s.y) / 2)
		for dy in range(-1, 2):
			for dx in range(-2, 3):
				var p := mp + Vector2i(dx, dy)
				if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
					img.set_pixel(p.x, p.y, Color("#f3d36b"))
		preview.texture = ImageTexture.create_from_image(img)
		map_note.text = Lang.t("map." + str(opts["map_kind"]) + ".desc")

	var city := LineEdit.new()
	city.text = opts["city"]
	city.max_length = 16
	city.text_changed.connect(func(t: String) -> void:
		opts["city"] = t
		state["city_edited"] = true)
	_row(right, Lang.t("new.city"), city)

	var kinds: Array = MapGen.KINDS.duplicate()
	var kind_names: Array = []
	for k in kinds:
		kind_names.append(Lang.t("map." + k))
	var kind_pick := _option(kind_names, kinds.find(opts["map_kind"]), func(i: int) -> void:
		opts["map_kind"] = kinds[i]
		update_preview.call())
	_row(right, Lang.t("new.map"), kind_pick)

	var size_ids: Array = ["small", "medium", "large"]
	var size_names: Array = []
	for s in size_ids:
		size_names.append(Lang.t("new.size." + s, [MapGen.SIZES[s]]))
	_row(right, Lang.t("new.size"), _option(size_names, 1, func(i: int) -> void:
		opts["size"] = MapGen.SIZES[size_ids[i]]
		update_preview.call()))

	var seed_row := UI.hbox(6)
	var seed_edit := LineEdit.new()
	seed_edit.text = str(opts["seed"])
	seed_edit.max_length = 9
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_edit.text_changed.connect(func(t: String) -> void:
		if t.is_valid_int() and int(t) > 0:
			opts["seed"] = int(t)
			update_preview.call())
	seed_row.add_child(seed_edit)
	seed_row.add_child(UI.button(Lang.t("new.random"), func() -> void:
		opts["seed"] = randi() % 900000 + 1000
		seed_edit.text = str(opts["seed"])
		update_preview.call()))
	_row(right, Lang.t("new.seed"), seed_row)

	var modes: Array = MenuData.MODES.duplicate()
	var mode_names: Array = []
	for m in modes:
		mode_names.append(Lang.t("mode." + m))
	var mode_note := UI.text(Lang.t("mode.free.desc"), 490, 13, UI.DIM)
	_row(right, Lang.t("new.mode"), _option(mode_names, 0, func(i: int) -> void:
		opts["mode"] = modes[i]
		mode_note.text = Lang.t("mode." + modes[i] + ".desc")))
	right.add_child(mode_note)

	var diffs: Array = [Lang.t("diff.0"), Lang.t("diff.1"), Lang.t("diff.2")]
	_row(right, Lang.t("new.difficulty"), _option(diffs, 1, func(i: int) -> void: opts["difficulty"] = i))

	var threats: Array = [Lang.t("threat.0"), Lang.t("threat.1"), Lang.t("threat.2"), Lang.t("threat.3")]
	opts["threat"] = 1
	_row(right, Lang.t("new.threat"), _option(threats, 1, func(i: int) -> void: opts["threat"] = i))

	# ---- Choosing a setting -----------------------------------------------------------
	var show_setting := func() -> void:
		var st := SettingDB.find(state["nation"], int(state["era"]))
		(d.frame.find_child("Crest", true, false) as TextureRect).texture = UI.crest(st["nation"])
		var id: String = st["id"]
		opts["setting"] = id
		_light(nation_btns, SettingDB.NATIONS.find(state["nation"]))
		_light(era_btns, int(state["era"]))
		scene.texture = Assets.preview(st["style"])
		setting_name.text = Lang.t(SettingDB.name_key(id))
		setting_desc.text = Lang.t(SettingDB.desc_key(id))
		if not state["city_edited"]:
			opts["city"] = Lang.t(SettingDB.city_key(id))
			city.text = opts["city"]
			state["city_edited"] = false
		# Each stage suggests the terrain it is known for; the player may still change it.
		opts["map_kind"] = st["map"]
		kind_pick.selected = kinds.find(st["map"])
		update_preview.call()
	pick_nation[0] = func(i: int) -> void:
		state["nation"] = SettingDB.NATIONS[i]
		show_setting.call()
	pick_era[0] = func(i: int) -> void:
		state["era"] = i
		show_setting.call()

	var buttons := UI.hbox(10)
	buttons.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(buttons)
	var guide := CheckButton.new()
	guide.text = Lang.t("journal.show")
	guide.button_pressed = Profile.won_count() == 0
	guide.toggled.connect(func(active: bool) -> void: opts["guide"] = active)
	opts["guide"] = guide.button_pressed
	buttons.add_child(guide)
	buttons.add_child(UI.spacer())
	buttons.add_child(UI.button(Lang.t("ui.cancel"), d.close, 100))
	buttons.add_child(UI.button(Lang.t("new.start"), func() -> void:
		if str(opts["city"]).strip_edges() == "":
			opts["city"] = Lang.t(SettingDB.city_key(opts["setting"]))
		Settings.last_setting = opts["setting"]
		Settings.save_file()
		d.close()
		on_start.call(opts), 140))
	buttons.get_child(-1).name = "FoundCity"
	show_setting.call()
	return d


# =======================================================================================
# Campaign
# =======================================================================================

static func goal_text(goal: Array) -> String:
	var g := MissionSys.describe(goal)
	return Lang.t(g[0], g[1])


## The terms of a mission as lines of text: terrain, purse, time limit, raiders.
static func mission_terms(m: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.append(Lang.t("camp.term.map", ["map." + str(m["map"])]))
	out.append(Lang.t("camp.term.money", [int(m["money"])]))
	if int(m.get("years", 0)) > 0:
		out.append(Lang.t("camp.term.years", [int(m["years"])]))
	out.append(Lang.t("camp.term.threat.%d" % clampi(int(m.get("threat", 0)), 0, 3)))
	return out


static func _months_text(months: int) -> Array:
	return [months / Balance.MONTHS_PER_YEAR, months % Balance.MONTHS_PER_YEAR]


## Mission list: nation tabs, the four stages of the nation with their missions,
## and the chosen mission's briefing on the right. `on_start(mission_id)`.
static func campaign(on_start: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("camp.title"), Vector2(1010, 0))
	d.body.add_child(UI.text(Lang.t("legacy.direct"), 980, 13, UI.DIM))
	var first := SettingDB.get_setting(Settings.last_setting)
	var state := {"nation": first["nation"], "mission": ""}

	var cols := UI.hbox(16)
	d.body.add_child(cols)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 400
	cols.add_child(left)
	var right := UI.vbox(6)
	right.custom_minimum_size.x = 560
	cols.add_child(right)

	var nation_names: Array = []
	for n in SettingDB.NATIONS:
		nation_names.append(Lang.t("nation." + n))
	var pick_nation: Array[Callable] = [Callable()]
	var nation_btns := _choice_row(left, nation_names, SettingDB.NATIONS.find(state["nation"]), func(i: int) -> void: pick_nation[0].call(i))
	var missions := ScrollContainer.new()
	missions.custom_minimum_size = Vector2(400, 436)
	missions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	missions.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(missions)
	var list := UI.vbox(3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missions.add_child(list)

	# ---- Right: the briefing --------------------------------------------------------------
	var title := UI.heading("", 21)
	right.add_child(title)
	var where := UI.label("", 14, UI.GOLD_DIM)
	right.add_child(where)
	var pics := UI.hbox(8)
	right.add_child(pics)
	var scene := TextureRect.new()
	scene.custom_minimum_size = Vector2(288, 180)
	scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scene.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var scene_frame := UI.panel("inset", 4)
	scene_frame.add_child(scene)
	pics.add_child(scene_frame)
	var mini := TextureRect.new()
	mini.custom_minimum_size = Vector2(248, 180)
	mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mini.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mini_frame := UI.panel("inset", 4)
	mini_frame.add_child(mini)
	pics.add_child(mini_frame)
	var brief := UI.text("", 550, 14, UI.PAPER)
	brief.custom_minimum_size.y = 62
	right.add_child(brief)
	var lower := UI.hbox(16)
	right.add_child(lower)
	var goals_box := UI.vbox(3)
	goals_box.custom_minimum_size.x = 320
	lower.add_child(goals_box)
	var terms_box := UI.vbox(3)
	terms_box.custom_minimum_size.x = 210
	lower.add_child(terms_box)
	var status := UI.label("", 14, UI.DIM)
	var start := UI.button(Lang.t("camp.start"), func() -> void:
		var id: String = state["mission"]
		if id == "" or not Profile.is_open(id):
			return
		Settings.last_setting = CampaignDB.get_mission(id)["setting"]
		Settings.save_file()
		d.close()
		on_start.call(id), 150)

	var show_mission: Array[Callable] = [Callable()]
	start.name = "CampaignStart"
	var mission_btns: Dictionary = {}
	show_mission[0] = func(id: String) -> void:
		state["mission"] = id
		for k: String in mission_btns:
			(mission_btns[k] as Button).set_pressed_no_signal(k == id)
		var m := CampaignDB.get_mission(id)
		var st := SettingDB.get_setting(m["setting"])
		(d.frame.find_child("Crest", true, false) as TextureRect).texture = UI.crest(st["nation"])
		# Buildings and homes are named as they are in that stage.
		Lang.set_scope(st["id"], st["nation"])
		title.text = "%d. %s" % [CampaignDB.number(id), Lang.t(CampaignDB.title_key(id))]
		where.text = "%s · %s" % [Lang.t(SettingDB.name_key(st["id"])), Lang.date(int(st["year"]), 4)]
		scene.texture = Assets.preview(st["style"])
		var w := World.new()
		MapGen.generate(w, m["map"], int(m["seed"]), int(m["size"]))
		mini.texture = ImageTexture.create_from_image(Minimap.render(w))
		brief.text = Lang.t(CampaignDB.brief_key(id))
		UI.clear(goals_box)
		goals_box.add_child(UI.label(Lang.t("camp.goals"), 14, UI.GOLD))
		for g: Array in m["goals"]:
			goals_box.add_child(UI.text("· " + goal_text(g), 310, 14))
		UI.clear(terms_box)
		terms_box.add_child(UI.label(Lang.t("camp.terms"), 14, UI.GOLD))
		for line in mission_terms(m):
			terms_box.add_child(UI.label(line, 13, UI.DIM))
		Lang.set_scope("", "")
		var open := Profile.is_open(id)
		start.disabled = not open
		if Profile.is_won(id):
			status.text = Lang.t("camp.won_in", _months_text(int(Profile.missions[id])))
			status.add_theme_color_override("font_color", UI.GREEN)
		elif open:
			status.text = Lang.t("camp.open")
			status.add_theme_color_override("font_color", UI.PAPER)
		else:
			status.text = Lang.t("camp.locked")
			status.add_theme_color_override("font_color", UI.YELLOW)

	var fill_list := func() -> void:
		UI.clear(list)
		mission_btns.clear()
		_light(nation_btns, SettingDB.NATIONS.find(state["nation"]))
		var pick := ""
		for era in SettingDB.ERAS:
			var st := SettingDB.find(state["nation"], era)
			var head := UI.hbox(8)
			list.add_child(head)
			head.add_child(UI.label(Lang.t(SettingDB.name_key(st["id"])), 15, UI.GOLD))
			head.add_child(UI.label(Lang.t("era.short.%d" % era), 12, UI.DIM))
			for m in CampaignDB.of_setting(st["id"]):
				var id: String = m["id"]
				var caption := "%d. %s" % [CampaignDB.number(id), Lang.t(CampaignDB.title_key(id))]
				var b := UI.button(caption, func() -> void: show_mission[0].call(id))
				b.name = id
				b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				b.tooltip_text = caption
				b.toggle_mode = true
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.custom_minimum_size.y = 30
				if Profile.is_won(id):
					b.text = caption + "  ·  " + Lang.t("camp.won")
					b.add_theme_color_override("font_color", UI.GREEN)
				elif not Profile.is_open(id):
					b.add_theme_color_override("font_color", UI.DIM)
				list.add_child(b)
				mission_btns[id] = b
				# Offer the first mission of the nation still to be won.
				if pick == "" and Profile.is_open(id) and not Profile.is_won(id):
					pick = id
		if pick == "":
			pick = SettingDB.find(state["nation"], 0)["id"] + "_1"
		show_mission[0].call(pick)
		missions.call_deferred("ensure_control_visible", mission_btns[pick])
	pick_nation[0] = func(i: int) -> void:
		state["nation"] = SettingDB.NATIONS[i]
		fill_list.call()

	var buttons := UI.hbox(10)
	d.body.add_child(buttons)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	buttons.add_child(status)
	buttons.add_child(UI.button(Lang.t("ui.close"), d.close, 100))
	buttons.add_child(start)
	fill_list.call()
	return d


## Shown when a mission begins: what is asked and on what terms.
static func briefing(w: World) -> Dialog:
	var id := w.mission
	var m := CampaignDB.get_mission(id)
	var d := Dialog.new(Lang.t(CampaignDB.title_key(id)), Vector2(520, 0))
	d.body.add_child(UI.label("%s · %s" % [Lang.t(SettingDB.name_key(w.setting_id)), Lang.date(w.year, w.month)], 14, UI.GOLD_DIM))
	d.body.add_child(UI.text(Lang.t(CampaignDB.brief_key(id)), 500, 15))
	d.body.add_child(HSeparator.new())
	d.body.add_child(UI.label(Lang.t("camp.goals"), 14, UI.GOLD))
	for g: Array in m.get("goals", []):
		d.body.add_child(UI.text("· " + goal_text(g), 500, 14))
	var terms := mission_terms(m)
	d.body.add_child(UI.text("  ·  ".join(PackedStringArray(terms)), 500, 13, UI.DIM))
	LegacyWindow.active(w, d.body, 500)
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(Lang.t("camp.brief.ok"), d.close, 150))
	return d


## Shown when a mission is won or lost. actions: Array of [caption, Callable].
static func mission_result(w: World, won: bool, actions: Array) -> Dialog:
	var last := won and CampaignDB.following(w.mission) == ""
	var d := Dialog.new(Lang.t("legacy.final" if last else ("camp.result.won" if won else "camp.result.lost")), Vector2(600, 0))
	d.set_closable(false)
	var name_key := CampaignDB.title_key(w.mission)
	var result: Dictionary = w.legacy.get("result", {})
	var months := int(result.get("months", w.months))
	if won:
		d.body.add_child(UI.text(Lang.t("camp.result.won_text", [name_key, months / Balance.MONTHS_PER_YEAR, months % Balance.MONTHS_PER_YEAR]), 560, 15))
		if last:
			LegacyWindow.timeline(w, d.body)
		elif CampaignDB.next_of(w.mission) == "":
			d.body.add_child(UI.text(Lang.t("legacy.ready", [w.legacy.get("options", []).size()]), 560, 14, UI.GOLD))
	else:
		d.body.add_child(UI.text(Lang.t("camp.result.lost_text", [name_key]), 460, 15))
	var values: Array = result.get("values", [])
	var goals := MissionSys.goals(w)
	for i in goals.size():
		var g: Array = goals[i]
		var current := int(values[i]) if i < values.size() else MissionSys.value(w, g)
		var ok := current >= MissionSys.target(g)
		d.body.add_child(UI.text("%s %s  (%s)" % ["●" if ok else "○", goal_text(g), Lang.t("camp.count", [current, MissionSys.target(g)])], 560, 14, UI.GREEN if ok else UI.RED))
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	for a in actions:
		var run: Callable = a[1]
		row.add_child(UI.button(a[0], func() -> void:
			d.queue_free()
			run.call(), 110))
	return d


# =======================================================================================
# Save / load
# =======================================================================================

static func _time_text(unix: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix + Time.get_time_zone_from_system()["bias"] * 60)
	return "%04d-%02d-%02d %02d:%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"]]


## mode: "save" (needs `world_title` and `on_save(slot, title)`) or "load" (`on_load(slot)`).
static func saves(mode: String, host: Node, default_title: String, on_save: Callable, on_load: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("save.title_save") if mode == "save" else Lang.t("save.title_load"), Vector2(720, 0))
	var list := UI.vbox(4)
	var status := UI.label("", 13, UI.DIM)
	var refresh: Array[Callable] = [Callable()]
	# The callback rebuilds rows that capture refresh again. Break that cycle on exit.
	d.tree_exiting.connect(func() -> void: refresh.clear())

	if mode == "save":
		var top := UI.hbox(8)
		d.body.add_child(top)
		var name_edit := LineEdit.new()
		name_edit.text = default_title
		name_edit.max_length = 32
		name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_edit)
		top.add_child(UI.button(Lang.t("save.new"), func() -> void:
			var title := name_edit.text.strip_edges()
			on_save.call(SaveStore.new_slot(), title if title != "" else default_title)
			refresh[0].call(), 140))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(700, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.body.add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	refresh[0] = func() -> void:
		UI.clear(list)
		var entries := SaveStore.list()
		if entries.is_empty():
			list.add_child(UI.label(Lang.t("save.none"), 15, UI.DIM))
		for e in entries:
			var slot: String = e["slot"]
			var row := UI.panel("inset", 4)
			list.add_child(row)
			var h := UI.hbox(10)
			row.add_child(h)
			var th := SaveStore.thumb_texture(e)
			var pic := UI.icon_rect(th, Vector2(120, 60), true)
			h.add_child(pic)
			var info := UI.vbox(2)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(info)
			var title: String = str(e.get("name", slot))
			if e["auto"]:
				title = Lang.t("save.autosave")
			info.add_child(UI.label(title, 16, UI.GOLD))
			info.add_child(UI.label(Lang.t("save.line", [str(e.get("city", "")), Lang.date(int(e.get("year", 0)), int(e.get("month", 1))), int(e.get("pop", 0)), int(e.get("money", 0))]), 13))
			info.add_child(UI.label(_time_text(int(e.get("time", 0))), 12, UI.DIM))
			var btns := UI.hbox(4)
			h.add_child(btns)
			if mode == "load":
				btns.add_child(UI.button(Lang.t("save.load"), func() -> void:
					d.close()
					on_load.call(slot), 84))
			elif not e["auto"]:
				btns.add_child(UI.button(Lang.t("save.overwrite"), func() -> void:
					Dialog.confirm(host, Lang.t("save.overwrite"), Lang.t("save.overwrite_q", [title]), Lang.t("ui.yes"), Lang.t("ui.no"), func() -> void:
						on_save.call(slot, title)
						refresh[0].call()), 84))
			if not e["auto"]:
				btns.add_child(UI.button(Lang.t("save.rename"), func() -> void:
					_rename(host, slot, title, refresh[0])))
			btns.add_child(UI.button(Lang.t("save.export"), func() -> void:
				_file_dialog(host, true, title + SaveStore.EXT, func(path: String) -> void:
					status.text = Lang.t("save.exported") if SaveStore.export_to(slot, path) else Lang.t("save.failed"))))
			btns.add_child(UI.button(Lang.t("save.delete"), func() -> void:
				Dialog.confirm(host, Lang.t("save.delete"), Lang.t("save.delete_q", [title]), Lang.t("ui.yes"), Lang.t("ui.no"), func() -> void:
					SaveStore.delete(slot)
					refresh[0].call())))

	var bottom := UI.hbox(10)
	d.body.add_child(bottom)
	bottom.add_child(UI.button(Lang.t("save.import"), func() -> void:
		_file_dialog(host, false, "", func(path: String) -> void:
			var slot := SaveStore.import_from(path)
			status.text = Lang.t("save.imported") if slot != "" else Lang.t("save.bad_file")
			refresh[0].call())))
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(status)
	bottom.add_child(UI.button(Lang.t("ui.close"), d.close, 100))
	refresh[0].call()
	return d


static func _rename(host: Node, slot: String, current: String, then: Callable) -> void:
	var d := Dialog.new(Lang.t("save.rename"), Vector2(380, 0))
	var edit := LineEdit.new()
	edit.text = current
	edit.max_length = 32
	d.body.add_child(edit)
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(Lang.t("ui.cancel"), d.close, 90))
	var failure := UI.label(Lang.t("save.failed"), 14, UI.RED)
	failure.visible = false
	d.body.add_child(failure)
	var apply := func() -> void:
		var t := edit.text.strip_edges()
		if t != "" and not SaveStore.rename(slot, t):
			failure.visible = true
			return
		d.close()
		then.call()
	row.add_child(UI.button(Lang.t("ui.ok"), apply, 90))
	edit.text_submitted.connect(func(_t: String) -> void: apply.call())
	host.add_child(d)
	edit.grab_focus()


static func _file_dialog(host: Node, save: bool, file_name: String, on_pick: Callable) -> void:
	var fd := FileDialog.new()
	fd.use_native_dialog = true
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.file_mode = FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
	fd.filters = PackedStringArray(["*" + SaveStore.EXT])
	if save:
		fd.current_file = file_name.validate_filename()
	fd.file_selected.connect(func(path: String) -> void:
		var p := path
		if save and not p.ends_with(SaveStore.EXT):
			p += SaveStore.EXT
		on_pick.call(p)
		fd.queue_free())
	fd.canceled.connect(fd.queue_free)
	host.add_child(fd)
	fd.popup_centered(Vector2i(800, 500))


# =======================================================================================
# Settings
# =======================================================================================

static func settings(host: Node, on_change: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("set.title"), Vector2(460, 0))
	var langs: Array = Lang.available.duplicate()
	if langs.size() > 1:
		var names: Array = []
		for l in langs:
			names.append(Lang.NATIVE.get(l, l))
		_row(d.body, Lang.t("set.language"), _option(names, langs.find(Lang.locale), func(i: int) -> void:
			d.close()
			Lang.set_locale(langs[i])
			on_change.call("language")))

	var scale_names: Array = []
	for s in SCALE_CHOICES:
		scale_names.append(Lang.t("set.auto") if s == 0.0 else "%d%%" % int(s * 100.0))
	_row(d.body, Lang.t("set.ui_scale"), _option(scale_names, maxi(0, SCALE_CHOICES.find(Settings.ui_scale)), func(i: int) -> void:
		Settings.ui_scale = SCALE_CHOICES[i]
		Settings.save_file()
		on_change.call("scale")))

	var full := CheckBox.new()
	full.text = Lang.t("set.fullscreen")
	full.focus_mode = Control.FOCUS_NONE
	full.button_pressed = Settings.fullscreen
	full.toggled.connect(func(on: bool) -> void:
		Settings.fullscreen = on
		Settings.save_file()
		on_change.call("video"))
	d.body.add_child(full)

	var edge := CheckBox.new()
	edge.text = Lang.t("set.edge_scroll")
	edge.focus_mode = Control.FOCUS_NONE
	edge.button_pressed = Settings.edge_scroll
	edge.toggled.connect(func(on: bool) -> void:
		Settings.edge_scroll = on
		Settings.save_file()
		on_change.call("input"))
	d.body.add_child(edge)

	var auto_names: Array = []
	for m in AUTOSAVE_CHOICES:
		auto_names.append(Lang.t("set.off") if m == 0 else Lang.t("set.months", [m]))
	_row(d.body, Lang.t("set.autosave"), _option(auto_names, maxi(0, AUTOSAVE_CHOICES.find(Settings.autosave_months)), func(i: int) -> void:
		Settings.autosave_months = AUTOSAVE_CHOICES[i]
		Settings.save_file()))

	d.body.add_child(HSeparator.new())
	for bus in Settings.BUSES:
		var h := UI.hbox(8)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.volume[bus]
		slider.custom_minimum_size = Vector2(190, 20)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.focus_mode = Control.FOCUS_NONE
		slider.value_changed.connect(func(v: float) -> void:
			Settings.volume[bus] = v
			Sfx.apply_volumes())
		slider.drag_ended.connect(func(_c: bool) -> void:
			Settings.save_file()
			Sfx.play("click"))
		h.add_child(slider)
		var mute := CheckBox.new()
		mute.text = Lang.t("set.mute")
		mute.focus_mode = Control.FOCUS_NONE
		mute.button_pressed = Settings.muted[bus]
		mute.toggled.connect(func(on: bool) -> void:
			Settings.muted[bus] = on
			Settings.save_file()
			Sfx.apply_volumes())
		h.add_child(mute)
		_row(d.body, Lang.t("set.vol." + bus), h)

	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	if not Sfx.events.is_empty():
		row.add_child(UI.button(Lang.t("set.sound_test"), func() -> void: host.add_child(sound_test())))
	row.add_child(UI.button(Lang.t("ui.close"), d.close, 100))
	return d


## Lets the player (and the developer) hear every sound mapped to each game event.
static func sound_test() -> Dialog:
	var d := Dialog.new(Lang.t("set.sound_test"), Vector2(520, 0))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.body.add_child(scroll)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	# Music and ambience made by the game itself.
	if Music.is_ready():
		var groups := [
			["set.snd.styles", "style", Music.style_names()],
			["set.snd.instruments", "instrument", Music.instrument_names()],
			["set.snd.drums", "drum", Music.drum_names()],
			["set.snd.ambience", "ambience", Music.ambience_names()],
		]
		for grp: Array in groups:
			v.add_child(UI.heading(Lang.t(grp[0]), 15))
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 4)
			flow.add_theme_constant_override("v_separation", 4)
			v.add_child(flow)
			var kind: String = grp[1]
			for item: String in grp[2]:
				var mb := Button.new()
				mb.text = item
				mb.focus_mode = Control.FOCUS_NONE
				mb.add_theme_font_size_override("font_size", 12)
				mb.pressed.connect(func() -> void: Music.preview(kind, item))
				flow.add_child(mb)
		v.add_child(UI.heading(Lang.t("set.snd.effects"), 15))
	var names: Array = Sfx.events.keys()
	names.sort()
	for ev: String in names:
		var h := UI.hbox(6)
		var l := UI.label(ev, 14)
		l.custom_minimum_size.x = 150
		h.add_child(l)
		var streams: Array = Sfx.events[ev]
		var paths: Array = Sfx.files[ev]
		for i in streams.size():
			var b := Button.new()
			b.text = str(paths[i]).get_file().get_basename()
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 12)
			b.pressed.connect(func() -> void: Sfx.play_stream(streams[i], float(Sfx.gains.get(ev, 0.0))))
			h.add_child(b)
		v.add_child(h)
	return d


# =======================================================================================
# Pause menu
# =======================================================================================

## actions: Array of [caption, Callable]. Each button closes the menu, then runs.
static func menu(title: String, actions: Array) -> Dialog:
	var d := Dialog.new(title, Vector2(300, 0))
	for a in actions:
		var run: Callable = a[1]
		var b := UI.button(a[0], func() -> void:
			d.close()
			run.call())
		b.custom_minimum_size.y = 38
		d.body.add_child(b)
	return d


# =======================================================================================
# Decisions (events, omens, matters of the officials)
# =======================================================================================

static func _letter(w: World, message: String) -> Control:
	var nation := SettingDB.nation_of(w.setting_id)
	var paper := Color("#e4ddba")
	var ink := Color("#31564c")
	if nation == "china":
		paper = Color("#eed3a1")
		ink = Color("#87391f")
	elif nation == "japan":
		paper = Color("#e5e0d5")
		ink = Color("#32496b")
	var sheet := PanelContainer.new()
	var style := UI.surface(paper, ink, 10, 16)
	style.border_width_left = 5
	sheet.add_theme_stylebox_override("panel", style)
	var page := UI.vbox(5)
	sheet.add_child(page)
	var header := UI.hbox(10)
	page.add_child(header)
	var seal := UI.label(Lang.t("letter." + nation), 14, ink)
	seal.add_theme_font_override("font", UI.font_bold)
	header.add_child(seal)
	var place := UI.label(w.city_name, 13, ink)
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(place)
	header.add_child(UI.label(Lang.date(w.year, w.month), 13, ink))
	page.add_child(UI.text(message, 640, 16, Color("#2c251b")))
	return sheet


## Read the same relative weights and effects as the resolver without drawing from its RNG.
static func _forecast(stack: VBoxContainer, button: Button, outcomes: Array, w: World) -> void:
	var total := 0
	for outcome: Dictionary in outcomes:
		total += int(outcome.get("p", 1))
	for outcome: Dictionary in outcomes:
		var fx: Dictionary = outcome.get("fx", {})
		var line := UI.hbox(12)
		line.name = "Forecast"
		stack.add_child(line, true)
		var chance := "%d%%" % roundi(100.0 * int(outcome.get("p", 1)) / maxi(1, total))
		var odds := UI.label(chance, 13, UI.DIM)
		odds.custom_minimum_size.x = 42
		odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(odds)
		button.accessibility_name += "\n" + chance
		for part: Array in EventSys.fx_lines(fx, w):
			var effect := Lang.t(part[0], part[1])
			line.add_child(UI.label(effect, 14, UI.GREEN if bool(part[2]) else UI.RED))
			button.accessibility_name += "  " + effect
		if fx.has("flag") or line.get_child_count() == 1:
			var note := Lang.t("letter.later" if fx.has("flag") else "letter.none")
			line.add_child(UI.label(note, 14, UI.DIM))
			button.accessibility_name += "  " + note


## The question waiting in `w.decision`, as a window that stays until it is answered.
static func decision(w: World) -> Dialog:
	var info := EventSys.describe(w)
	if info.is_empty():
		return null
	var title: Array = info["title"]
	var text: Array = info["text"]
	var d := Dialog.new(Lang.t(title[0], title[1]), Vector2(740, 0))
	d.set_closable(false)
	d.body.add_child(_letter(w, Lang.t(text[0], text[1])))
	for line: Array in info.get("lines", []):
		d.body.add_child(UI.label(Lang.t(line[0], line[1]), 14, UI.GREEN if bool(line[2]) else UI.RED))
	var has_forecast := false
	var choices: Array = info["choices"]
	for i in choices.size():
		var c: Dictionary = choices[i]
		var label: Array = c["label"]
		var caption := Lang.t(label[0], label[1])
		var extras: Array[String] = []
		if int(c["cost"]) > 0 and not w.sandbox:
			extras.append(Lang.t("decision.cost", [int(c["cost"])]))
		var need: Dictionary = c["need"]
		for g: String in need:
			extras.append(Lang.t("decision.need", [Goods.name_key(g), int(need[g])]))
		var b := UI.button("", func() -> void: _decide(d, w, i))
		b.custom_minimum_size = Vector2(550, 46)
		b.disabled = not bool(c["ok"])
		b.accessibility_name = "  ".join([caption, ", ".join(extras)])
		var stack := UI.vbox(2)
		b.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.offset_left = 14
		stack.offset_right = -14
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var row := UI.hbox(14)
		stack.add_child(row)
		var action := UI.text(caption, 0, 15, UI.DIM if b.disabled else UI.PAPER)
		action.add_theme_font_override("font", UI.font_bold)
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(action)
		if not extras.is_empty():
			var cost := UI.text("  ·  ".join(extras), 170, 14, UI.RED if b.disabled else UI.GOLD)
			cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			cost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(cost)
		var outcomes: Array = c.get("outcomes", [])
		if not outcomes.is_empty():
			has_forecast = true
			_forecast(stack, b, outcomes, w)
		stack.minimum_size_changed.connect(func() -> void:
			b.custom_minimum_size.y = maxf(46, stack.get_combined_minimum_size().y + 16))
		if b.disabled:
			b.tooltip_text = Lang.t("decision.cant")
		d.body.add_child(b)
	if has_forecast:
		d.body.add_child(UI.text(Lang.t("letter.note"), 640, 13, UI.DIM))
	return d


static func _decide(d: Dialog, w: World, choice: int) -> void:
	var res := EventSys.choose(w, choice)
	if res.is_empty():
		d.close()
		return
	UI.clear(d.body)
	UI.reveal(d.body)
	Sfx.play("page")
	if res.has("text"):
		var text: Array = res["text"]
		d.body.add_child(_letter(w, Lang.t(text[0], text[1])))
	for line: Array in EventSys.fx_lines(res.get("fx", {}), w):
		d.body.add_child(UI.label(Lang.t(line[0], line[1]), 14, UI.GREEN if bool(line[2]) else UI.RED))
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(Lang.t("decision.ok"), d.close, 110))
