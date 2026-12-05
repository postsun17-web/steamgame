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

	# ---- Choosing a setting -----------------------------------------------------------
	var show_setting := func() -> void:
		var st := SettingDB.find(state["nation"], int(state["era"]))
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
	buttons.add_child(UI.button(Lang.t("ui.cancel"), d.close, 100))
	buttons.add_child(UI.button(Lang.t("new.start"), func() -> void:
		if str(opts["city"]).strip_edges() == "":
			opts["city"] = Lang.t(SettingDB.city_key(opts["setting"]))
		Settings.last_setting = opts["setting"]
		Settings.save_file()
		d.close()
		on_start.call(opts), 140))
	show_setting.call()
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
	var apply := func() -> void:
		var t := edit.text.strip_edges()
		if t != "":
			SaveStore.rename(slot, t)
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
