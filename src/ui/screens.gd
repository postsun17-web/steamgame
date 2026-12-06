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


## Optional distinctions stay out of the progress fraction and the win check.
static func mission_extras(w: World, parent: Control, on_change: Callable = Callable()) -> void:
	var entries := MissionSys.bonuses(w)
	if entries.is_empty():
		return
	var band := UI.vbox(3)
	band.name = "MissionExtras"
	parent.add_child(band)
	var opt := MissionSys.civic_option(w)
	if not opt.is_empty():
		var choice := UI.hbox(8)
		band.add_child(choice)
		var caption := Lang.t("path.standard", [opt.count, opt.target]) if opt.active else Lang.t(opt.help)
		var detail := UI.text(caption, 370, 13, UI.GREEN if opt.ready and not opt.active else UI.PAPER)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(detail)
		var toggle := UI.button(Lang.t("path.return" if opt.active else "path.choose"), func() -> void:
			if MissionSys.choose_civic(w, not opt.active) and on_change.is_valid():
				on_change.call())
		toggle.name = "CivicPath"
		choice.add_child(toggle)
	band.add_child(UI.heading(Lang.t("depth.bonus"), 14))
	var strip := UI.hbox(10)
	band.add_child(strip)
	for entry: Array in entries:
		var earned: bool = entry[1] >= entry[2]
		var text := Lang.t(entry[0]) + "  " + Lang.t("camp.count", [entry[1],entry[2]])
		var label := UI.label(("● " if earned else "○ ") + text, 14, UI.GREEN if earned else UI.DIM)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		strip.add_child(label)
	if not MissionSys.event_pending(w):
		return
	var prefix := "depth." if w.mission == "korea_silla_2" else "path."
	if MissionSys.can_advance_event(w):
		var action := UI.hbox(10)
		band.add_child(action)
		var hint := UI.text(Lang.t(prefix + "early_help"), 370, 13, UI.DIM)
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action.add_child(hint)
		var b := UI.button(Lang.t(prefix + "advance"), func() -> void:
			if MissionSys.advance_event(w):
				UI.clear(action)
				action.add_child(UI.label(Lang.t(prefix + "advanced"), 14, UI.GREEN))
				if on_change.is_valid():
					on_change.call())
		b.name = "AdvanceEvent"
		action.add_child(b)
	elif MissionSys.event_requested(w) and w.raid_cd == 1:
		band.add_child(UI.label(Lang.t(prefix + "advanced"), 14, UI.GREEN))
	elif w.raid_cd > 1 and not MissionSys.event_requested(w):
		band.add_child(UI.text(Lang.t(prefix + "unlock"), 590, 13, UI.DIM))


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


const CampaignCity = preload("res://src/ui/campaign_city.gd")

## Mission list: nation tabs, the four stages of the nation with their missions,
## and the chosen mission's briefing on the right. `on_start(mission_id)`.
static func campaign(on_start: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("camp.title"), Vector2(1050, 0))
	d.body.add_child(UI.text(Lang.t("legacy.direct"), 1000, 13, UI.DIM))
	var first := SettingDB.get_setting(Settings.last_setting)
	var state := {"nation": first["nation"], "mission": ""}

	var cols := UI.hbox(16)
	d.body.add_child(cols)
	var left := UI.vbox(6)
	left.custom_minimum_size.x = 356
	cols.add_child(left)
	var right := UI.vbox(6)
	right.custom_minimum_size.x = 626
	cols.add_child(right)

	var nation_names: Array = []
	for n in SettingDB.NATIONS:
		nation_names.append(Lang.t("nation." + n))
	var pick_nation: Array[Callable] = [Callable()]
	var nation_btns := _choice_row(left, nation_names, SettingDB.NATIONS.find(state["nation"]), func(i: int) -> void: pick_nation[0].call(i))
	for i in nation_btns.size():
		var nation: String = SettingDB.NATIONS[i]
		var tab: Button = nation_btns[i]
		tab.name = "CampaignNation"+str(i)
		tab.icon = UI.crest(nation)
		tab.add_theme_stylebox_override("pressed",UI.surface(Color(UI.Folio.PRINT[nation]).darkened(0.24),UI.GOLD,6,9))
	var missions := ScrollContainer.new()
	missions.custom_minimum_size = Vector2(356, 436)
	missions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	missions.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(missions)
	var list := UI.vbox(3)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missions.add_child(list)

	# ---- Right: the briefing --------------------------------------------------------------
	var heading := UI.hbox(9)
	right.add_child(heading)
	var seal := UI.icon_rect(null,Vector2(26,26))
	heading.add_child(seal)
	var title := UI.heading("",20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(title)
	var where := UI.label("",13,UI.GOLD_DIM)
	heading.add_child(where)
	var scene_frame := PanelContainer.new()
	scene_frame.add_theme_stylebox_override("panel",UI.surface(Color("172321"),Color("bc9555"),2,2))
	var scene := CampaignCity.new()
	scene_frame.add_child(scene)
	right.add_child(scene_frame)
	var brief := UI.text("",620,14,UI.PAPER)
	brief.custom_minimum_size.y = 63
	right.add_child(brief)
	var sheet := UI.paper(10)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(sheet)
	var lower := UI.hbox(12)
	sheet.add_child(lower)
	var tasks := UI.vbox(3)
	tasks.custom_minimum_size.x = 256
	tasks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.add_child(tasks)
	var goal_head := UI.ink(Lang.t("camp.goals"),15,true)
	tasks.add_child(goal_head)
	var task_scroll := ScrollContainer.new()
	task_scroll.custom_minimum_size.y = 128
	task_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	task_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tasks.add_child(task_scroll)
	var goals_box := UI.vbox(1)
	goals_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task_scroll.add_child(goals_box)
	var divider := ColorRect.new()
	divider.color = Color("99764477")
	divider.custom_minimum_size.x = 1
	lower.add_child(divider)
	var terms_box := UI.vbox(5)
	terms_box.custom_minimum_size.x = 172
	lower.add_child(terms_box)
	var chart := UI.vbox(3)
	chart.alignment = BoxContainer.ALIGNMENT_CENTER
	lower.add_child(chart)
	var mini := UI.icon_rect(null,Vector2(142,86),true)
	mini.name = "CampaignMap"
	chart.add_child(mini)
	# Keep the terrain legible at the new thumbnail size without displacing
	# the briefing or intercepting input on the mission list.
	var zoom := UI.icon_rect(null,Vector2.ZERO)
	zoom.name = "CampaignTerrainDetail"
	zoom.hide()
	scene_frame.add_child(zoom)
	mini.mouse_filter = Control.MOUSE_FILTER_STOP
	mini.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mini.mouse_entered.connect(func() -> void:
		scene.modulate.a = 0.12
		zoom.show())
	mini.mouse_exited.connect(func() -> void:
		scene.modulate.a = 1.0
		zoom.hide())
	var chart_name := UI.ink("",12,true)
	chart_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chart_name.clip_text = true
	chart.add_child(chart_name)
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
		title.tooltip_text = title.text
		where.text = Lang.t(SettingDB.name_key(st.id))
		seal.texture = UI.Folio.seal(st.nation,st.era)
		scene.show_place(st,CampaignDB.number(id))
		sheet.add_theme_stylebox_override("panel",UI.Folio.paper(st.nation,10))
		var dye := Color(UI.Folio.PRINT[st.nation])
		goal_head.add_theme_color_override("font_color",dye)
		var w := World.new()
		MapGen.generate(w, m["map"], int(m["seed"]), int(m["size"]))
		var terrain := Minimap.render(w)
		var origin := MapGen.find_start(w)
		var site := Vector2i(origin.x-origin.y+w.h-1, (origin.x+origin.y)/2)
		for y in range(-7,8):
			for x in range(-7,8):
				var dist := absi(x)+absi(y)
				if dist <= 7 and Rect2i(Vector2i.ZERO,terrain.get_size()).has_point(site+Vector2i(x,y)):
					var dye_at := Color("522715") if dist==7 else (Color("ffe9a1") if dist>=4 else Color("bc3a1b"))
					terrain.set_pixelv(site+Vector2i(x,y),dye_at)
		mini.texture = ImageTexture.create_from_image(terrain)
		zoom.texture = mini.texture
		chart_name.text = "◆ " + Lang.t("landing.start", [SettingDB.city_key(st.id)])
		mini.tooltip_text = chart_name.text + "  ·  " + Lang.t("map."+str(m.map))
		chart_name.tooltip_text = mini.tooltip_text
		brief.text = Lang.t(CampaignDB.brief_key(id))
		UI.clear(goals_box)
		task_scroll.scroll_vertical = 0
		for g: Array in m.goals:
			var goal_line := UI.hbox(8)
			goal_line.add_child(UI.label("◆",11,dye))
			var line := UI.ink_text(goal_text(g),220,14)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			goal_line.add_child(line)
			goals_box.add_child(goal_line)
		UI.clear(terms_box)
		var terms_title := UI.ink(Lang.t("camp.terms"),15,true)
		terms_title.add_theme_color_override("font_color",dye)
		terms_box.add_child(terms_title)
		terms_box.add_child(UI.ink_text(Lang.date(int(st.year),4),165,13))
		for line in mission_terms(m).slice(1):
			terms_box.add_child(UI.ink_text(line,165,13))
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
			head.add_child(UI.label("%02d" % (era+1),13,UI.GOLD_DIM))
			head.add_child(UI.label(Lang.t(SettingDB.name_key(st["id"])), 14, UI.GOLD))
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
				var normal := UI.surface(Color("102b2c"),Color("49625b55"),4,10)
				b.add_theme_stylebox_override("normal",normal)
				var selected := UI.surface(Color(UI.Folio.PRINT[st.nation]).darkened(0.28),Color("b69761"),4,10)
				selected.border_width_left = 4
				b.add_theme_stylebox_override("pressed",selected)
				b.add_theme_stylebox_override("hover_pressed",selected)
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
		# Keep the first era heading visible when changing tabs after browsing a later era.
		missions.scroll_vertical = 0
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


## A short illustrated entry on the city's record. The original pixel art stays sharp.
static func _record(w: World, text: String, image: String, width: float, caption: String = "") -> PanelContainer:
	var sheet := UI.paper(12)
	var line := UI.hbox(14)
	sheet.add_child(line)
	if Assets.has_sprite(image):
		line.add_child(UI.icon_rect(Assets.sprite(image), Vector2(108, 80)))
	var page := UI.vbox(5)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(page)
	var tag := caption if caption != "" else "%s   ·   %s" % [Lang.t(SettingDB.name_key(w.setting_id)), Lang.date(w.year, w.month)]
	page.add_child(UI.ink(tag, 15, true))
	page.add_child(UI.ink_text(text, width - 158, 15))
	return sheet


## Use a current building, not a landmark that might be absent on this map.
static func _starting_place(w: World, parent: Control) -> void:
	var nation := SettingDB.nation_of(w.setting_id)
	var target := str({"korea":"dock","china":"office","japan":"market"}[nation])
	for b: Building in w.buildings.values():
		if b.def_id!=target:
			continue
		var row := UI.hbox(12)
		row.name = "StartingPlace"
		row.add_child(UI.icon_rect(Assets.sprite(b.def.sprite+"_0"),Vector2(70,48)))
		var tip := UI.text(Lang.t("voice.inspect",["b."+target]),545,14,UI.GOLD)
		tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(tip)
		parent.add_child(row)
		return


## Shown when a mission begins: what is asked and on what terms.
static func briefing(w: World) -> Dialog:
	var id := w.mission
	var m := CampaignDB.get_mission(id)
	var d := Dialog.new(Lang.t(CampaignDB.title_key(id)), Vector2(700, 0))
	var art := "office_0"
	for g: Array in m.get("goals", []):
		if g[0] == "ships" or g[0] == "ports":
			art = "ship_0"
			break
		if g[0] == "build" and Assets.has_sprite(str(g[1]) + "_0"):
			art = str(g[1]) + "_0"
	d.body.add_child(_record(w, Lang.t(CampaignDB.brief_key(id)), art, 654))
	var columns := UI.hbox(20)
	d.body.add_child(columns)
	var tasks := UI.vbox(5)
	tasks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(tasks)
	tasks.add_child(UI.heading(Lang.t("camp.goals"), 16))
	var index := 0
	for g: Array in m.get("goals", []):
		index += 1
		var entry := UI.hbox(9)
		entry.add_child(UI.label("%02d" % index, 13, UI.GOLD_DIM))
		entry.add_child(UI.text(goal_text(g), 335, 15))
		tasks.add_child(entry)
	columns.add_child(VSeparator.new())
	var terms := UI.vbox(5)
	columns.add_child(terms)
	terms.add_child(UI.heading(Lang.t("camp.terms"), 16))
	for line in mission_terms(m):
		terms.add_child(UI.text(line, 232, 14, UI.PAPER))
	if CampaignDB.number(id)==1:
		_starting_place(w,d.body)
	LegacyWindow.active(w, d.body, 642)
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(Lang.t("camp.brief.ok"), d.close, 150))
	return d


## Shown when a mission is won or lost. actions: Array of [caption, Callable].
static func mission_result(w: World, won: bool, actions: Array) -> Dialog:
	var last := won and CampaignDB.following(w.mission) == ""
	var d := Dialog.new(Lang.t("legacy.final" if last else ("camp.result.won" if won else "camp.result.lost")), Vector2(700, 0))
	d.set_closable(false)
	var name_key := CampaignDB.title_key(w.mission)
	var result: Dictionary = w.legacy.get("result", {})
	var months := int(result.get("months", w.months))
	if won:
		var summary := Lang.t("camp.result.won_text", [name_key, months / Balance.MONTHS_PER_YEAR, months % Balance.MONTHS_PER_YEAR])
		d.body.add_child(_record(w, summary, "temple_0" if last else "office_0", 654))
		if result.has("city_check"):
			var snapshot: Array = result.city_check
			d.body.add_child(UI.text(Lang.t("voice.outlook",snapshot),610,13,UI.DIM))
		if last:
			var archive := ScrollContainer.new()
			archive.custom_minimum_size.y = 174
			archive.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			var history := UI.vbox(6)
			history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			archive.add_child(history)
			d.body.add_child(archive)
			LegacyWindow.timeline(w, history)
		elif CampaignDB.next_of(w.mission) == "":
			d.body.add_child(UI.text(Lang.t("legacy.ready", [w.legacy.get("options", []).size()]), 560, 14, UI.GOLD))
	else:
		d.body.add_child(_record(w, Lang.t("camp.result.lost_text", [name_key]), "dock_0", 654))
	var values: Array = result.get("values", [])
	var goals := MissionSys.goals(w)
	for i in goals.size():
		var g: Array = goals[i]
		var current := int(values[i]) if i < values.size() else MissionSys.value(w, g)
		var ok := current >= MissionSys.target(g)
		var entry := UI.hbox(10)
		var tint := UI.GREEN if ok else UI.RED
		entry.add_child(UI.label("●" if ok else "○", 14, tint))
		var target := UI.text(goal_text(g), 390, 15)
		target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(target)
		entry.add_child(UI.label(Lang.t("camp.count", [current, MissionSys.target(g)]), 15, tint))
		d.body.add_child(entry)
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
	var d := Dialog.new(Lang.t("save.title_save") if mode == "save" else Lang.t("save.title_load"), Vector2(922, 0))
	var list := UI.vbox(4)
	var status := UI.text("", 280, 13, UI.DIM)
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
	scroll.custom_minimum_size = Vector2(850, 421)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	d.body.add_child(scroll)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	refresh[0] = func() -> void:
		UI.clear(list)
		var entries := SaveStore.list()
		if entries.is_empty():
			var empty := UI.vbox(10)
			empty.custom_minimum_size.y = 340
			empty.alignment = BoxContainer.ALIGNMENT_CENTER
			empty.add_child(UI.icon_rect(Assets.preview(Assets.style_id), Vector2(310, 128)))
			var hint := UI.label(Lang.t("save.none"), 16, UI.DIM)
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.add_child(hint)
			list.add_child(empty)
		for e in entries:
			var slot: String = e["slot"]
			var row := UI.paper(9)
			list.add_child(row)
			var h := UI.hbox(14)
			row.add_child(h)
			var setting := str(e.get("setting", ""))
			var th := SaveStore.thumb_texture(e)
			var landscape := Assets.preview(setting if SettingDB.has(setting) else Assets.DEFAULT_STYLE) if th == null else th
			var pic := UI.icon_rect(landscape, Vector2(173, 98), th != null)
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(pic)
			var info := UI.vbox(3)
			info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(info)
			var title: String = str(e.get("name", slot))
			if e["auto"]:
				title = Lang.t("save.autosave")
			var name_label := UI.ink(title, 17, true)
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_label.clip_text = true
			name_label.tooltip_text = title
			name_label.mouse_filter = Control.MOUSE_FILTER_PASS
			info.add_child(name_label)
			var date := Lang.date(int(e.get("year", 0)), int(e.get("month", 1)))
			var city := str(e.get("city", ""))
			# The full scenario title includes the original town and start year.
			# Here we want the player's current town and date instead.
			var era := Lang.t(SettingDB.name_key(setting)).get_slice("·", 0).strip_edges() if SettingDB.has(setting) else ""
			var location := UI.hbox(10)
			var place := UI.ink(era + "   ·   " + city if era != "" else city, 14)
			place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			place.clip_text = true
			place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			place.tooltip_text = place.text
			place.mouse_filter = Control.MOUSE_FILTER_PASS
			location.add_child(place)
			location.add_child(UI.ink(date, 14, true))
			info.add_child(location)
			var figures := UI.hbox(6)
			info.add_child(figures)
			for stat: Array in [["pop", "atelier.population", "pop"], ["coin", "hud.money", "money"]]:
				figures.add_child(UI.icon_rect(UI.Folio.sign_texture(stat[0]), Vector2(24,24)))
				figures.add_child(UI.ink(Lang.t(stat[1]), 13))
				figures.add_child(UI.ink(Lang.num(int(e.get(stat[2], 0))), 15, true))
				figures.add_child(UI.spacer(Vector2(6,0)))
			var stamp := _time_text(int(e.get("time", 0)))
			var play_mode := str(e.get("mode", ""))
			if play_mode in ["campaign", "challenge", "free", "sandbox"]:
				stamp = Lang.t("mode." + play_mode) + "   ·   " + stamp
			info.add_child(UI.ink_text(stamp, 312, 13))
			var btns := GridContainer.new()
			btns.columns = 2
			btns.custom_minimum_size.x = 232
			btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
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
			for action: Button in btns.get_children():
				action.size_flags_horizontal = Control.SIZE_EXPAND_FILL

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
	var d := Dialog.new(Lang.t("set.title"), Vector2(782, 0))
	var panes := UI.hbox(18)
	d.body.add_child(panes)
	var general := UI.vbox(10)
	var audio := UI.vbox(10)
	for section in [general, audio]:
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section.custom_minimum_size.x = 342
	panes.add_child(general)
	panes.add_child(VSeparator.new())
	panes.add_child(audio)
	for pane: Array in [[general, "folio.settings.play", "office_0"], [audio, "folio.settings.audio", "tavern_0"]]:
		var plate := UI.paper(6)
		var section_title := UI.hbox(12)
		plate.add_child(section_title)
		section_title.add_child(UI.icon_rect(Assets.sprite(pane[2]), Vector2(66,45)))
		var title := UI.ink(Lang.t(pane[1]), 17, true)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		section_title.add_child(title)
		pane[0].add_child(plate)
	var langs: Array = Lang.available.duplicate()
	if langs.size() > 1:
		var names: Array = []
		for l in langs:
			names.append(Lang.NATIVE.get(l, l))
		_row(general, Lang.t("set.language"), _option(names, langs.find(Lang.locale), func(i: int) -> void:
			d.close()
			Lang.set_locale(langs[i])
			on_change.call("language")))

	var scale_names: Array = []
	for s in SCALE_CHOICES:
		scale_names.append(Lang.t("set.auto") if s == 0.0 else "%d%%" % int(s * 100.0))
	_row(general, Lang.t("set.ui_scale"), _option(scale_names, maxi(0, SCALE_CHOICES.find(Settings.ui_scale)), func(i: int) -> void:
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
	general.add_child(full)

	var edge := CheckBox.new()
	edge.text = Lang.t("set.edge_scroll")
	edge.focus_mode = Control.FOCUS_NONE
	edge.button_pressed = Settings.edge_scroll
	edge.toggled.connect(func(on: bool) -> void:
		Settings.edge_scroll = on
		Settings.save_file()
		on_change.call("input"))
	general.add_child(edge)

	var auto_names: Array = []
	for m in AUTOSAVE_CHOICES:
		auto_names.append(Lang.t("set.off") if m == 0 else Lang.t("set.months", [m]))
	_row(general, Lang.t("set.autosave"), _option(auto_names, maxi(0, AUTOSAVE_CHOICES.find(Settings.autosave_months)), func(i: int) -> void:
		Settings.autosave_months = AUTOSAVE_CHOICES[i]
		Settings.save_file()))

	for bus in Settings.BUSES:
		var h := UI.hbox(8)
		var volume := UI.label("%d%%" % roundi(float(Settings.volume[bus]) * 100), 14, UI.GOLD)
		volume.custom_minimum_size.x = 50
		volume.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = Settings.volume[bus]
		slider.custom_minimum_size = Vector2(164, 20)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.tick_count = 5
		slider.ticks_on_borders = false
		slider.scrollable = false
		slider.accessibility_name = Lang.t("set.vol." + bus)
		slider.value_changed.connect(func(v: float) -> void:
			Settings.volume[bus] = v
			volume.text = "%d%%" % roundi(v * 100.0)
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				Settings.save_file()
			Sfx.apply_volumes())
		slider.drag_ended.connect(func(_c: bool) -> void:
			Settings.save_file()
			Sfx.play("click"))
		h.add_child(UI.label(Lang.t("set.vol." + bus), 15))
		h.add_child(UI.spacer())
		h.add_child(volume)
		var mute := CheckBox.new()
		mute.text = Lang.t("set.mute")
		mute.accessibility_name = Lang.t("set.vol." + bus) + "  " + Lang.t("set.mute")
		mute.button_pressed = Settings.muted[bus]
		volume.modulate.a = 0.55 if mute.button_pressed else 1.0
		slider.modulate.a = 0.55 if mute.button_pressed else 1.0
		mute.toggled.connect(func(on: bool) -> void:
			Settings.muted[bus] = on
			volume.modulate.a = 0.55 if on else 1.0
			slider.modulate.a = 0.55 if on else 1.0
			Settings.save_file()
			Sfx.apply_volumes())
		h.add_child(mute)
		var channel := UI.vbox(1)
		channel.add_child(h)
		channel.add_child(slider)
		audio.add_child(channel)

	d.body.add_child(HSeparator.new())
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
	var d := Dialog.new(title, Vector2(320, 0))
	var first := true
	for a in actions:
		var run: Callable = a[1]
		var b := UI.button(a[0], func() -> void:
			d.close()
			run.call())
		b.custom_minimum_size.y = 42 if first else 36
		d.body.add_child(b)
		if first:
			d.body.add_child(HSeparator.new())
			first = false
	return d


# =======================================================================================
# Decisions (events, omens, matters of the officials)
# =======================================================================================

## Only information already in the letter influences the opening expression.
## In particular, a favourable or adverse random outcome must not be telegraphed.
static func _letter_expression(w: World) -> String:
	match str(w.decision.get("kind", "")):
		"district": return "worried" if w.decision.get("request","")=="food" else "resolved"
		"disaster": return "alert"
		"relief": return "worried"
		"officer": return "worried"
		"court": return "resolved"
		"legacy": return "pleased" if w.legacy.get("story", {}).get("kept", false) else "worried"
		"report":
			match str(w.decision.get("title", "")):
				"report.won": return "pleased"
				"report.lost": return "worried"
		"event":
			match str(w.decision.get("id", "")):
				"storm_at_sea", "typhoon", "dike_breaks", "workshop_fire", "road_bandits", "fever_outbreak", "strange_sails", "raider_warning":
					return "alert"
				"locust_swarm", "drought", "harsh_winter", "dike_cracks", "lost_merchant", "grain_hoarders", "foul_well", "refugees", "ship_overdue", "garrison_grumbles":
					return "worried"
				"bumper_harvest", "great_shoal", "mild_winter", "merchant_returns", "bell_ceremony", "scholar_returns", "refugees_gratitude", "storehouse_surplus", "court_reward", "wedding_feast":
					return "pleased"
				"court_inspector", "court_levy", "court_commission", "court_collects", "boundary_quarrel", "dishonest_clerk", "false_measures":
					return "resolved"
	return "neutral"


## Read the actual ruling and the same effects shown on the reply. A dismissal
## is distressing for the sitter even if the city recovers money.
static func _reply_expression(key: String, fx: Dictionary, lines: Array) -> String:
	match key:
		"off.embezzle.c0.o", "off.embezzle.c1.o", "dis.wait.o", "court.decline.o": return "worried"
		"off.embezzle.c2.o": return "pleased"
		"court.accept.o", "rescue.started": return "resolved"
		"promise.accepted": return "pleased"
		"promise.declined", "rescue.declined": return "worried"
	if key.begins_with("dis."):
		return "resolved"
	if fx.get("flag", "") == "dike_weak" or int(fx.get("pop", 0)) < 0:
		return "worried"
	var gain := false
	var loss := false
	for line: Array in lines:
		if line[0] in ["fx.raid", "fx.burn"]:
			return "alert"
		if bool(line[2]):
			gain = true
		else:
			loss = true
	if gain and loss:
		return "resolved"
	if loss:
		return "worried"
	if gain:
		return "pleased"
	return "resolved" if fx.has("flag") else "neutral"


## Keep the same face on the reply even if a ruling dismisses the official.
## A town without an appointed reader uses a stable clerk, never the simulation RNG.
static func _reader(w: World) -> Dictionary:
	var kind := str(w.decision.get("kind", ""))
	var person := OfficerSys.find(w, int(w.decision.get("oid", 0))) if kind == "officer" else OfficerSys.holder(w, "admin")
	if kind=="district":
		person = w.decision.person
	var nation := SettingDB.nation_of(w.setting_id)
	var seed_value := int(person.get("seed", w.map_seed))
	var who := Lang.t("atelier.clerk") if person.is_empty() else OfficerSys.name_of(person, Lang.locale, nation)
	var expression := _letter_expression(w)
	var texture := Portrait.sitter(person, w.setting_id, seed_value, 100, expression)
	return {"portrait":texture, "name":who, "person":person.duplicate(), "seed":seed_value, "expression":expression}


static func _letter(w: World, message: String, reader: Dictionary) -> Control:
	var nation := SettingDB.nation_of(w.setting_id)
	var sheet := UI.paper(12)
	var row := UI.hbox(16)
	sheet.add_child(row)
	var portrait := UI.icon_rect(reader.portrait, Vector2(100,120))
	portrait.name = "ReaderPortrait"
	portrait.set_meta("expression", reader.expression)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	var page := UI.vbox(7)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(page)
	var header := UI.hbox(10)
	page.add_child(header)
	header.add_child(UI.ink(reader.name, 16, true))
	var place := UI.ink(w.city_name, 14)
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	place.clip_text = true
	header.add_child(place)
	header.add_child(UI.ink(Lang.date(w.year, w.month), 13, true))
	var rule := ColorRect.new()
	rule.color = Color(0.36, 0.24, 0.13, 0.28)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(rule)
	var message_text := UI.ink_text(message, 536, 16)
	message_text.add_theme_constant_override("line_spacing", 3)
	page.add_child(message_text)
	var imprint := UI.ink(Lang.t("letter." + nation), 13, true)
	imprint.add_theme_color_override("font_color", Color("88462c"))
	imprint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	page.add_child(imprint)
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
		var odds := UI.label(chance, 13, UI.GOLD_DIM)
		odds.custom_minimum_size.x = 47
		odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(odds)
		var effects := HFlowContainer.new()
		effects.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		effects.mouse_filter = Control.MOUSE_FILTER_IGNORE
		effects.add_theme_constant_override("h_separation", 14)
		effects.add_theme_constant_override("v_separation", 1)
		line.add_child(effects)
		button.accessibility_name += "\n" + chance
		for part: Array in EventSys.fx_lines(fx, w):
			var effect := Lang.t(part[0], part[1])
			effects.add_child(UI.label(effect, 14, UI.GREEN if bool(part[2]) else UI.RED))
			button.accessibility_name += "  " + effect
		if fx.has("flag") or effects.get_child_count() == 0:
			var note := Lang.t("letter.later" if fx.has("flag") else "letter.none")
			effects.add_child(UI.label(note, 14, UI.DIM))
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
	var reader := _reader(w)
	d.body.add_child(_letter(w, Lang.t(text[0], text[1]), reader))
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
		var b := UI.button("", func() -> void: _decide(d, w, i, reader))
		b.custom_minimum_size = Vector2(550, 46)
		b.disabled = not bool(c["ok"])
		b.accessibility_name = "  ".join([caption, ", ".join(extras)])
		var stack := UI.vbox(2)
		b.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stack.offset_left = 14
		stack.offset_right = -14
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		var row := UI.hbox(12)
		stack.add_child(row)
		var order := UI.heading("%02d" % (i + 1), 15)
		order.custom_minimum_size.x = 30
		order.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if b.disabled:
			order.add_theme_color_override("font_color", UI.DIM)
		row.add_child(order)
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


static func _decide(d: Dialog, w: World, choice: int, reader: Dictionary) -> void:
	var res := EventSys.choose(w, choice)
	if res.is_empty():
		d.close()
		return
	UI.clear(d.body)
	UI.reveal(d.body)
	Sfx.play("page")
	var fx: Dictionary = res.get("fx", {})
	var lines := EventSys.fx_lines(fx, w)
	if res.has("text"):
		var text: Array = res["text"]
		var reply := reader.duplicate()
		reply.expression = _reply_expression(text[0], fx, lines)
		reply.portrait = Portrait.sitter(reader.person, w.setting_id, reader.seed, 100, reply.expression)
		var sheet := _letter(w, Lang.t(text[0], text[1]), reply)
		d.body.add_child(sheet)
		if reader.expression != reply.expression:
			var rect := sheet.find_child("ReaderPortrait", true, false) as TextureRect
			Portrait.transition(rect, reader.portrait, reply.portrait)
	for line: Array in lines:
		d.body.add_child(UI.label(Lang.t(line[0], line[1]), 14, UI.GREEN if bool(line[2]) else UI.RED))
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(Lang.t("decision.ok"), d.close, 110))
