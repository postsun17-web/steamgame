extends Dialog
## A paused snapshot. Reopening reads the live city, including after a save/load.
const PAGES := ["guide", "history", "buildings", "people", "honours"]
const STEPS := [["build", "house", 7], ["pop", 45], ["tier", 3, 2], ["ships", 1], ["trade", 100]]
var world: World
var tabs: Array[Button] = []
var scroll := ScrollContainer.new()
var list := UI.vbox(12)


func _init(w: World) -> void:
	super(Lang.t("journal.title") + "    ·    " + w.city_name, Vector2(770, 0))
	world = w
	var row := UI.hbox(5)
	body.add_child(row)
	for id: String in PAGES:
		var b := UI.button(Lang.t("journal." + id), func() -> void: display(id))
		b.name = "Tab_" + id
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.append(b)
		row.add_child(b)
	scroll.custom_minimum_size = Vector2(730, 415)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	body.add_child(scroll)
	body.add_child(HSeparator.new())
	var foot := UI.hbox()
	foot.add_child(UI.label(Lang.t("journal.keys"), 13, UI.DIM))
	foot.add_child(UI.spacer())
	foot.add_child(UI.button(Lang.t("camp.keep"), close, 120))
	body.add_child(foot)
	display("guide")


func display(id: String) -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(PAGES[i] == id)
	UI.clear(list)
	scroll.scroll_vertical = 0
	match id:
		"guide": _guide()
		"history": _history()
		"buildings": _buildings()
		"people": _people()
		"honours": _honours()


static func _progress(container: VBoxContainer, w: World, goal: Array, step: int = 0) -> void:
	var row := UI.hbox()
	var n := MissionSys.value(w, goal)
	var target := MissionSys.target(goal)
	var tint := UI.GREEN if n >= target else UI.GOLD
	var label := ("%02d   " % step if step > 0 else "") + Screens.goal_text(goal)
	row.add_child(UI.label(label, 16, tint))
	row.add_child(UI.spacer())
	row.add_child(UI.label(Lang.t("camp.count", [n, target]), 15, tint))
	container.add_child(row)
	container.add_child(UI.meter(float(n) / target, tint))


static func _challenge(container: VBoxContainer, w: World) -> void:
	var m := MissionSys.months_left(w)
	var status := Lang.t("camp.left", [m / 12, m % 12]) if w.mission_state == "" else Lang.t("camp.result." + w.mission_state)
	container.add_child(UI.heading(Lang.t("mode.challenge") + "    ·    " + status))
	for goal: Array in MissionSys.goals(w):
		_progress(container, w, goal)


static func challenge_result(w: World) -> Dialog:
	var d := Dialog.new(Lang.t("mode.challenge"), Vector2(480, 0))
	_challenge(d.body, w)
	d.body.add_child(UI.button(Lang.t("camp.keep"), d.close))
	return d


func _guide() -> void:
	if world.mode == "challenge":
		_challenge(list, world)
		list.add_child(HSeparator.new())
	var nation := SettingDB.nation_of(world.setting_id)
	list.add_child(UI.heading(Lang.t("folio." + nation) + "    ·    " + Lang.t(SettingDB.name_key(world.setting_id)), 17))
	list.add_child(UI.text(Lang.t("folio." + nation + ".hint") + " " + Lang.t("civic." + world.setting_id), 690, 15))
	_progress(list, world, ["civic",maxi(1, CampaignDB.number(world.mission))])
	var badge := "honour." + world.setting_id
	list.add_child(UI.text(Lang.t(badge) + "   ·   " + Lang.t(badge + ".desc"),690,14,UI.accent()))
	list.add_child(UI.text(Lang.t("civic.safety"), 690, 14, UI.GOLD))
	list.add_child(UI.text(Lang.t("journal.intro"), 694, 14, UI.PAPER))
	for i in STEPS.size():
		var group := UI.vbox(5)
		_progress(group, world, STEPS[i], i + 1)
		group.add_child(UI.text(Lang.t("guide.step%d" % i), 690, 14, UI.PAPER))
		list.add_child(group)


func _history() -> void:
	for i in range(world.chronicle.size() - 1, -1, -1):
		var entry := world.chronicle[i]
		var row := UI.hbox(12)
		var when := UI.label(Lang.date(entry["y"], entry["m"]), 14, UI.GOLD)
		when.custom_minimum_size.x = 132
		row.add_child(when)
		row.add_child(UI.text(Lang.t(entry["key"], entry["args"]), 540, 15))
		list.add_child(row)


func _buildings() -> void:
	list.add_child(UI.heading(Lang.t(SettingDB.name_key(world.setting_id)) + "    ·    " + Lang.t("cat.housing")))
	var street := UI.hbox(6)
	list.add_child(street)
	for t in range(1, HousingDB.MAX_TIER + 1):
		var tier := HousingDB.tier(t)
		var block := UI.vbox(3)
		block.custom_minimum_size.x = 111
		var sprite := Assets.sprite(str(tier.sprite) + "_0")
		block.add_child(UI.icon_rect(sprite, Vector2(111, 86)))
		var caption := UI.text("%d\n%s" % [t, Lang.t(tier.key)], 109, 13, UI.PAPER)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		block.add_child(caption)
		street.add_child(block)
	list.add_child(HSeparator.new())
	for cat in BuildingDB.CATEGORIES:
		list.add_child(UI.heading(Lang.t("cat." + cat)))
		for def in BuildingDB.in_category(cat):
			var row := UI.hbox(14)
			var sprite := def.sprite + "_0" if not def.is_house() else "house2_0"
			if Assets.has_sprite(sprite):
				row.add_child(UI.icon_rect(Assets.sprite(sprite), Vector2(76, 58)))
			var detail := UI.vbox(4)
			detail.add_child(UI.label(Lang.t(def.name_key()), 16, UI.GOLD))
			detail.add_child(UI.text(Lang.t(def.desc_key()), 598, 14))
			var cost := [Lang.t("info.cost", [world.cost_of(def)]), Lang.t("info.workers_need", [def.workers]), Lang.t("info.upkeep", [def.upkeep])]
			detail.add_child(UI.label("   ·   ".join(cost), 13, UI.DIM))
			row.add_child(detail)
			list.add_child(row)


func _people() -> void:
	if world.officers.is_empty():
		list.add_child(UI.text(Lang.t("off.none"), 690))
	var st := SettingDB.get_setting(world.setting_id)
	for o: Dictionary in world.officers:
		var row := UI.hbox(16)
		var post := str(o["post"])
		var tex := Portrait.texture(o["seed"], st["nation"], st["era"], {"age": o["age"], "female": o["female"], "martial": post in ["army","navy"]})
		row.add_child(UI.icon_rect(tex, Vector2(80, 90)))
		var lines := UI.vbox(6)
		var rank := Lang.t("off.unpost" if post == "" else "post." + post)
		lines.add_child(UI.heading(OfficerSys.name_of(o, Lang.locale, st["nation"]) + "   ·   " + rank, 16))
		lines.add_child(UI.label("   ·   ".join([Lang.t("off.age", [o["age"]]), Lang.t("off.loyalty", [int(o["loyalty"])]), Lang.t("off.salary", [o["salary"]])]), 14))
		var stats: Array[String] = []
		for key in OfficerSys.STATS:
			stats.append("%s %d" % [Lang.t("stat." + key), o[key]])
		lines.add_child(UI.text("   ".join(stats), 590, 14, UI.DIM))
		if post != "":
			lines.add_child(UI.text(Lang.t("post." + post + ".desc"), 590))
		row.add_child(lines)
		list.add_child(row)
	list.add_child(UI.heading(Lang.t("journal.careers"), 16))
	for e in world.chronicle:
		if str(e.key).begins_with("chron.officer_"):
			list.add_child(UI.text(Lang.date(e.y, e.m) + "   " + Lang.t(e.key, e.args), 690))


func _honours() -> void:
	list.add_child(UI.text(Lang.t("journal.rule"), 690, 14, UI.DIM))
	for id: String in Profile.HONOURS:
		if SettingDB.has(id):
			list.add_child(UI.heading(Lang.t(SettingDB.name_key(id)),15))
		var earned := Profile.has_achievement(id)
		var row := UI.hbox(12)
		var title := UI.label(Lang.t("honour." + id), 16, UI.GOLD if earned else UI.DIM)
		title.custom_minimum_size.x = 190
		row.add_child(title)
		row.add_child(UI.text(Lang.t("honour." + id + ".desc"), 390))
		row.add_child(UI.spacer())
		row.add_child(UI.label(Lang.t("camp.won") if earned else "—", 14, UI.GREEN if earned else UI.DIM))
		list.add_child(row)
		list.add_child(HSeparator.new())
