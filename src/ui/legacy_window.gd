class_name LegacyWindow
extends RefCounted
## The archive reads only completed chapter records and the active city's counters.

static func _terms(w: World, kind: String) -> String:
	return Lang.t("legacy.terms", ["legacy.gift." + kind, LegacySys.task(w, kind)])


static func active(w: World, parent: Control, width: float) -> void:
	var kind: String = w.legacy.get("active", "")
	if kind == "":
		return
	parent.add_child(UI.heading(Lang.t("legacy.inherited", [LegacySys.title(w, kind)]), 16))
	parent.add_child(UI.text(_terms(w, kind), width, 14))
	var left := Balance.MONTHS_PER_YEAR - w.months % Balance.MONTHS_PER_YEAR
	var done := LegacySys.progress(w)
	parent.add_child(UI.text(Lang.t("legacy.progress", [done, left]), width, 13, UI.GREEN if done > 0 else UI.YELLOW))


static func chooser(w: World, on_choose: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("legacy.choose"), Vector2(734, 0))
	var era: Dictionary = w.legacy.history.back()
	var next: String = CampaignDB.get_mission(CampaignDB.following(w.mission)).setting
	d.body.add_child(UI.heading("%s   →   %s" % [Lang.t(SettingDB.name_key(w.setting_id)), Lang.t(SettingDB.name_key(next))], 18))
	d.body.add_child(UI.text(Lang.t("legacy.explain"), 700, 14))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(700, mini(w.legacy.options.size() * 118, 404))
	d.body.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var error := UI.text("", 700, 14, UI.RED)
	error.visible = false
	for kind: String in w.legacy.options:
		var card := UI.panel("inset", 8)
		list.add_child(card)
		var row := UI.hbox(12)
		card.add_child(row)
		var note := UI.vbox(3)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(note)
		note.add_child(UI.heading(Lang.t(LegacySys.title(w, kind)), 17))
		var why := Lang.t("legacy.earned", [era.chapters]) if kind == "renown" else Lang.t("legacy.deeds", [LegacySys.task(w, kind), era[kind]])
		note.add_child(UI.text(why, 515, 13, UI.DIM))
		note.add_child(UI.text(_terms(w, kind), 515, 14))
		var button := UI.button(Lang.t("legacy.take"), func() -> void:
			if not on_choose.call(kind):
				error.text = Lang.t("save.failed") + "  " + Lang.t("legacy.try_save")
				error.visible = true, 103)
		button.name = "Legacy_" + kind
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	d.body.add_child(error)
	return d


static func timeline(w: World, parent: Control) -> void:
	for era: Dictionary in w.legacy.get("history", []):
		var label := Lang.t(SettingDB.name_key(era.setting))
		if era.choice != "":
			label += "   →   " + Lang.t(LegacySys.title(w, era.choice))
		parent.add_child(UI.heading(label, 16))
		parent.add_child(UI.text(Lang.t("legacy.totals", [era.chapters, era.months, era.done, era.trade]), 560, 14))


static func history(w: World) -> Dialog:
	var d := Dialog.new(Lang.t("legacy.history"), Vector2(600, 0))
	timeline(w, d.body)
	d.body.add_child(HSeparator.new())
	var completed: Dictionary = w.legacy.get("records", {})
	d.body.add_child(UI.heading(Lang.t(SettingDB.name_key(w.setting_id)), 18))
	d.body.add_child(UI.text(Lang.t("legacy.current", [completed.size(), int(w.civic.get("done", 0))]), 560, 14))
	active(w, d.body, 560)
	d.body.add_child(UI.text(Lang.t("legacy.hint"), 560, 13, UI.DIM))
	return d
