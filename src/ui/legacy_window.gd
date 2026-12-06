class_name LegacyWindow
extends RefCounted
## The archive reads only completed chapter records and the active city's counters.

static func _terms(w: World, kind: String) -> String:
	return Lang.t("legacy.terms", ["legacy.gift." + kind, LegacySys.task(w, kind)])


static func pledge(w: World) -> String:
	var kind: String = w.legacy.get("active", "")
	if kind == "" or w.mission_state != "":
		return ""
	var left := Balance.MONTHS_PER_YEAR - w.months % Balance.MONTHS_PER_YEAR
	return Lang.t("growth.kept" if LegacySys.progress(w) > 0 else "growth.pending",
		[LegacySys.title(w, kind), LegacySys.task(w, kind), left])


static func active(w: World, parent: Control, width: float) -> void:
	var kind: String = w.legacy.get("active", "")
	if kind == "":
		return
	parent.add_child(UI.heading(Lang.t("legacy.inherited", [LegacySys.title(w, kind)]), 16))
	parent.add_child(UI.text(_terms(w, kind), width, 14))
	if w.mission_state == "":
		parent.add_child(UI.text(pledge(w), width, 13, UI.GREEN if LegacySys.progress(w) > 0 else UI.YELLOW))


## Illustrate the legacy with an object from the city the player is leaving.
static func _legacy_art(w: World, kind: String) -> String:
	if kind == "renown":
		return "office_0"
	var motifs := {
		"korea":["ship_0", "pottery_0", "dock_0"],
		"china":["granary_0", "market_0", "boat_0"],
		"japan":["tradepost_0", "carpentry_0", "shop_0"],
	}
	var options: Array = motifs[SettingDB.nation_of(w.setting_id)]
	var index := LegacySys.ACTIONS.find(kind)
	return options[index] if index >= 0 else "office_0"


static func chooser(w: World, on_choose: Callable) -> Dialog:
	var d := Dialog.new(Lang.t("legacy.choose"), Vector2(794, 0))
	var era: Dictionary = w.legacy.history.back()
	var next: String = CampaignDB.get_mission(CampaignDB.following(w.mission)).setting
	var passage := UI.hbox(14)
	passage.alignment = BoxContainer.ALIGNMENT_CENTER
	for setting: String in [w.setting_id, next]:
		if setting == next:
			passage.add_child(UI.heading("→", 20))
		var seal := UI.Folio.seal(SettingDB.nation_of(setting), SettingDB.era_of(setting))
		passage.add_child(UI.icon_rect(seal, Vector2(38,38)))
		var heading := UI.heading(Lang.t(SettingDB.name_key(setting)), 18)
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		passage.add_child(heading)
	d.body.add_child(passage)
	d.body.add_child(UI.text(Lang.t("legacy.explain"), 732, 14))
	d.body.add_child(UI.text(Lang.t("growth.pledge_tip"), 732, 14, UI.GOLD))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(732, mini(w.legacy.options.size() * 112, 388))
	d.body.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var error := UI.text("", 700, 14, UI.RED)
	error.visible = false
	for kind: String in w.legacy.options:
		var card := UI.paper(9)
		list.add_child(card)
		var row := UI.hbox(12)
		card.add_child(row)
		row.add_child(UI.icon_rect(Assets.sprite(_legacy_art(w, kind)), Vector2(82, 69)))
		var note := UI.vbox(3)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(note)
		var heading := UI.hbox(10)
		note.add_child(heading)
		heading.add_child(UI.ink(Lang.t(LegacySys.title(w, kind)), 17, true))
		heading.add_child(UI.spacer())
		var gift := UI.ink(Lang.t("atelier.gift", ["legacy.gift." + kind]), 14, true)
		gift.add_theme_color_override("font_color",Color("226052"))
		heading.add_child(gift)
		var why := Lang.t("legacy.earned", [era.chapters]) if kind == "renown" else Lang.t("legacy.deeds", [LegacySys.task(w, kind), era[kind]])
		note.add_child(UI.ink_text(Lang.t("atelier.pledge", [LegacySys.task(w, kind)]), 455, 14))
		note.add_child(UI.ink_text(why, 455, 13))
		var button := UI.button(Lang.t("legacy.take"), func() -> void:
			if not on_choose.call(kind):
				error.text = Lang.t("save.failed") + "  " + Lang.t("legacy.try_save")
				error.visible = true, 103)
		button.name = "Legacy_" + kind
		button.accessibility_name = Lang.t(LegacySys.title(w, kind)) + " · " + _terms(w, kind) + " · " + Lang.t("legacy.take")
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(button)
	d.body.add_child(error)
	return d


static func timeline(w: World, parent: Control) -> void:
	for era: Dictionary in w.legacy.get("history", []):
		var label := Lang.t(SettingDB.name_key(era.setting))
		if era.choice != "":
			label += "   →   " + Lang.t(LegacySys.title(w, era.choice))
		var line := UI.hbox(12)
		line.add_child(UI.icon_rect(UI.Folio.seal(SettingDB.nation_of(era.setting), SettingDB.era_of(era.setting)), Vector2(36,36)))
		var item := UI.vbox(2)
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var caption := UI.text(label, 475, 15, UI.GOLD)
		caption.add_theme_font_override("font", UI.font_bold)
		item.add_child(caption)
		item.add_child(UI.text(Lang.t("legacy.totals", [era.chapters, era.months, era.done, era.trade]), 475, 14))
		line.add_child(item)
		parent.add_child(line)


static func history(w: World) -> Dialog:
	var d := Dialog.new(Lang.t("legacy.history"), Vector2(646, 0))
	timeline(w, d.body)
	d.body.add_child(HSeparator.new())
	var completed: Dictionary = w.legacy.get("records", {})
	var page := UI.paper(10)
	var row := UI.hbox(12)
	page.add_child(row)
	row.add_child(UI.icon_rect(Assets.sprite("office_0"), Vector2(76, 62)))
	var current := UI.vbox(3)
	current.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	current.add_child(UI.ink(Lang.t(SettingDB.name_key(w.setting_id)), 17, true))
	current.add_child(UI.ink_text(Lang.t("legacy.current", [completed.size(), int(w.civic.get("done", 0))]), 454, 14))
	row.add_child(current)
	d.body.add_child(page)
	active(w, d.body, 560)
	d.body.add_child(UI.text(Lang.t("legacy.hint"), 560, 13, UI.DIM))
	return d
