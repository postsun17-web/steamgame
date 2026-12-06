extends Dialog
## A paused snapshot. Reopening reads the live city, including after a save/load.
const PAGES := ["guide", "history", "buildings", "people", "honours"]
const Life = preload("res://src/sim/house_life.gd")
const STEPS := [["build", "house", 7], ["pop", 45], ["tier", 3, 2], ["ships", 1], ["trade", 100]]
var world: World
var tabs: Array[Button] = []
var scroll := ScrollContainer.new()
var list := UI.vbox(10)
var page_number := UI.label("", 14, UI.GOLD_DIM)
var search := LineEdit.new()
var search_rows: Array[Array] = []
var year_rules: Array[ColorRect] = []
var no_matches := UI.label("", 15, UI.DIM)


func _init(w: World) -> void:
	super(Lang.t("journal.title") + "    ·    " + w.city_name, Vector2(798, 0))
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
	search.name = "JournalSearch"
	search.clear_button_enabled = true
	search.text_changed.connect(_filter)
	body.add_child(search)
	no_matches.text = Lang.t("atelier.no_matches")
	no_matches.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_matches.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	no_matches.custom_minimum_size.y = 378
	body.add_child(no_matches)
	scroll.custom_minimum_size = Vector2(750, 422)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	body.add_child(scroll)
	body.add_child(HSeparator.new())
	var foot := UI.hbox()
	foot.add_child(UI.label(Lang.t("journal.keys"), 13, UI.DIM))
	foot.add_child(UI.spacer())
	foot.add_child(page_number)
	foot.add_child(UI.spacer(Vector2(6, 0)))
	foot.add_child(UI.button(Lang.t("camp.keep"), close, 120))
	body.add_child(foot)
	display("guide")


func display(id: String) -> void:
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(PAGES[i] == id)
	page_number.text = "%02d  /  %02d" % [PAGES.find(id) + 1, PAGES.size()]
	search_rows.clear()
	year_rules.clear()
	search.clear()
	search.visible = id == "buildings" or (id == "history" and (not world.chronicle.is_empty() or not world.life_milestones.is_empty()))
	search.placeholder_text = Lang.t("atelier.find." + id) if search.visible else ""
	no_matches.hide()
	scroll.show()
	scroll.custom_minimum_size.y = 378 if search.visible else 422
	UI.clear(list)
	scroll.scroll_vertical = 0
	match id:
		"guide": _guide()
		"history": _history()
		"buildings": _buildings()
		"people": _people()
		"honours": _honours()


## Search the translated copy already on the page, without recreating rows per keystroke.
func _filter(input: String) -> void:
	var query := input.strip_edges()
	var found := false
	var sections := {}
	for record: Array in search_rows:
		var match_row := query.is_empty() or str(record[1]).findn(query) >= 0
		record[0].visible = match_row
		if record.size() == 3:
			sections[record[2]] = bool(sections.get(record[2], false)) or match_row
		found = found or match_row
	for heading: Control in sections:
		heading.visible = sections[heading]
	for rule: ColorRect in year_rules:
		rule.visible = query.is_empty()
	no_matches.visible = not found and not query.is_empty()
	scroll.visible = not no_matches.visible
	scroll.scroll_vertical = 0


static func _progress(container: VBoxContainer, w: World, goal: Array, step: int = 0) -> void:
	var row := UI.hbox()
	var n := MissionSys.value(w, goal)
	var target := MissionSys.target(goal)
	var tint := UI.GREEN if n >= target else UI.GOLD
	var label := ("%02d   " % step if step > 0 else "") + Screens.goal_text(goal)
	var caption := UI.text(label, 0, 16, tint)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_theme_font_override("font", UI.font_bold)
	row.add_child(caption)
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
	var d := Dialog.new(Lang.t("mode.challenge"), Vector2(550, 0))
	_challenge(d.body, w)
	d.body.add_child(UI.button(Lang.t("camp.keep"), d.close))
	return d


func _guide() -> void:
	if world.mode == "challenge":
		_challenge(list, world)
		list.add_child(HSeparator.new())
	var nation := SettingDB.nation_of(world.setting_id)
	var cover := UI.paper(12)
	var scene := UI.hbox(16)
	cover.add_child(scene)
	var art: String = {"korea":"dock_0", "china":"granary_0", "japan":"market_0"}[nation]
	scene.add_child(UI.icon_rect(Assets.sprite(art), Vector2(115, 90)))
	var caption := UI.vbox(5)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	scene.add_child(caption)
	caption.add_child(UI.ink(Lang.t("folio." + nation) + "    ·    " + Lang.t(SettingDB.name_key(world.setting_id)), 17, true))
	caption.add_child(UI.ink_text(Lang.t("folio." + nation + ".hint") + " " + Lang.t("civic." + world.setting_id), 535, 15))
	list.add_child(cover)
	var landing: Dictionary = world.flags.get("first_landing",{})
	if landing.has("args"):
		list.add_child(UI.heading(Lang.t("landing.title"),16))
		list.add_child(UI.text(Lang.t("landing.first",landing.args),690,14))
		list.add_child(UI.text(Lang.t("landing.shop",landing.receipt) if landing.has("receipt") else Lang.t("landing.wait"),690,14,UI.DIM))
	if world.relief.get("status","")=="active":
		var r := world.relief
		if r.get("transit",false):
			list.add_child(UI.text(Lang.t("relief.transit",[r.order_key,r.cargo,r.homes.size(),r.left]),690,14,UI.YELLOW))
		else:
			list.add_child(UI.text(Lang.t("rescue.progress",[r.sent,r.homes.size(),r.rice,r.left]),690,14,UI.YELLOW))
	_progress(list, world, ["civic",maxi(1, CampaignDB.number(world.mission))])
	var badge := "honour." + world.setting_id
	list.add_child(UI.text(Lang.t(badge) + "   ·   " + Lang.t(badge + ".desc"),690,14,UI.accent()))
	list.add_child(UI.text(Lang.t("civic.safety"), 690, 14, UI.GOLD))
	list.add_child(HSeparator.new())
	list.add_child(UI.text(Lang.t("journal.intro"), 694, 14, UI.PAPER))
	for i in STEPS.size():
		var group := UI.vbox(5)
		_progress(group, world, STEPS[i], i + 1)
		group.add_child(UI.text(Lang.t("guide.step%d" % i), 690, 14, UI.PAPER))
		list.add_child(group)


func _household_news(news: Array[Dictionary]) -> void:
	var panel := UI.panel("lining",12)
	panel.name = "HouseholdNews"
	list.add_child(panel)
	var stack := UI.vbox(5)
	panel.add_child(stack)
	var title := UI.heading(Lang.t("life.news"),17)
	stack.add_child(title)
	for item in news:
		var row := UI.hbox(10)
		var role := Roles.CITIZEN
		match item.key:
			"life.city.shop": role = Roles.VENDOR
			"life.city.wage": role = Roles.WORKER
			"life.city.recovered": role = Roles.FARMER
		row.add_child(UI.icon_rect(Assets.walker_icon(role),Vector2(24,30)))
		var date := Lang.date(item.y,item.m)
		var when := UI.label(date,14,UI.GOLD)
		when.custom_minimum_size.x = 132
		when.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(when)
		var line := Lang.t(item.key,item.args)
		var text := UI.text(line,480,15,UI.PAPER)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(text)
		stack.add_child(row)
		search_rows.append([row," ".join([title.text,date,line]),panel])


func _history() -> void:
	var news := Life.highlights(world,3)
	if not news.is_empty():
		_household_news(news)
	elif world.chronicle.is_empty():
		list.add_child(UI.text(Lang.t("folio.chronicle.empty"), 690, 15, UI.DIM))
		return
	var paper := UI.paper(14)
	var ledger := UI.vbox(9)
	paper.add_child(ledger)
	list.add_child(paper)
	var last_year := -1
	for i in range(world.chronicle.size() - 1, -1, -1):
		var entry := world.chronicle[i]
		# Featured rows are already searchable above. Keep older firsts in
		# chronological order without showing the same entry twice.
		if entry.has("home") and news.has(entry):
			continue
		var row := UI.hbox(12)
		if last_year != entry["y"] and last_year >= 0:
			var rule := ColorRect.new()
			rule.custom_minimum_size.y = 1
			rule.color = Color(0.35, 0.24, 0.14, 0.32)
			year_rules.append(rule)
			ledger.add_child(rule)
		last_year = entry["y"]
		var when := UI.ink(Lang.date(entry["y"], entry["m"]), 14, true)
		when.custom_minimum_size.x = 132
		row.add_child(when)
		var detail := UI.ink_text(Lang.t(entry["key"], entry["args"]), 510, 15)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(detail)
		ledger.add_child(row)
		search_rows.append([row, when.text + " " + detail.text, paper])
	paper.visible = ledger.get_child_count()>0


func _buildings() -> void:
	var heading := UI.heading(Lang.t(SettingDB.name_key(world.setting_id)) + "    ·    " + Lang.t("cat.housing"))
	list.add_child(heading)
	var housing_terms := heading.text
	var spread := UI.paper(9)
	var street := UI.hbox(5)
	spread.add_child(street)
	list.add_child(spread)
	for t in range(1, HousingDB.MAX_TIER + 1):
		var tier := HousingDB.tier(t)
		housing_terms += " " + Lang.t(tier.key)
		var block := UI.vbox(3)
		block.custom_minimum_size.x = 108
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sprite := Assets.sprite(str(tier.sprite) + "_0")
		block.add_child(UI.icon_rect(sprite, Vector2(108, 86)))
		var caption := UI.ink_text("%02d\n%s" % [t, Lang.t(tier.key)], 106, 13)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		block.add_child(caption)
		street.add_child(block)
	search_rows.append([spread, housing_terms, heading])
	for cat in BuildingDB.CATEGORIES:
		var section := UI.heading(Lang.t("cat." + cat))
		list.add_child(section)
		for def in BuildingDB.in_category(cat):
			var row := UI.hbox(14)
			var sprite := def.sprite + "_0" if not def.is_house() else "house2_0"
			if Assets.has_sprite(sprite):
				row.add_child(UI.icon_rect(Assets.sprite(sprite), Vector2(76, 58)))
			var detail := UI.vbox(4)
			detail.add_child(UI.label(Lang.t(def.name_key()), 16, UI.GOLD))
			detail.add_child(UI.text(Lang.t(def.desc_key()), 598, 14))
			var cost := [Lang.t("info.cost", [world.cost_of(def)]), Lang.t("info.workers_need", [def.workers]), Lang.t("info.upkeep", [def.upkeep])]
			detail.add_child(UI.text("   ·   ".join(cost), 575, 13, UI.DIM))
			row.add_child(detail)
			list.add_child(row)
			search_rows.append([row, " ".join([section.text, Lang.t(def.name_key()), Lang.t(def.desc_key())]), section])


func _people() -> void:
	if world.officers.is_empty():
		list.add_child(UI.text(Lang.t("off.none"), 690))
	var st := SettingDB.get_setting(world.setting_id)
	for o: Dictionary in world.officers:
		var page := UI.paper(11)
		var row := UI.hbox(16)
		page.add_child(row)
		var post := str(o["post"])
		var tex := Portrait.sitter(o,world.setting_id,world.map_seed,100,Portrait.officer_mood(o))
		row.add_child(UI.icon_rect(tex, Vector2(100, 120)))
		var lines := UI.vbox(6)
		var rank := Lang.t("off.unpost" if post == "" else "post." + post)
		lines.add_child(UI.ink(OfficerSys.name_of(o, Lang.locale, st["nation"]) + "   ·   " + rank, 17, true))
		lines.add_child(UI.ink_text("   ·   ".join([Lang.t("off.age", [o["age"]]), Lang.t("off.loyalty", [int(o["loyalty"])]), Lang.t("off.salary", [o["salary"]])]), 568, 14))
		var stats: Array[String] = []
		for key in OfficerSys.STATS:
			stats.append("%s %d" % [Lang.t("stat." + key), o[key]])
		lines.add_child(UI.ink_text("   ".join(stats), 568, 14))
		if post != "":
			lines.add_child(UI.ink_text(Lang.t("post." + post + ".desc"), 568, 14))
		row.add_child(lines)
		list.add_child(page)
	list.add_child(UI.heading(Lang.t("journal.careers"), 16))
	for e in world.chronicle:
		if str(e.key).begins_with("chron.officer_") or str(e.key).begins_with("district.person."):
			list.add_child(UI.text(Lang.date(e.y, e.m) + "   " + Lang.t(e.key, e.args), 690))


func _honours() -> void:
	var count := 0
	for id: String in Profile.HONOURS:
		if Profile.has_achievement(id):
			count += 1
	var tally := UI.hbox(12)
	var note := UI.text(Lang.t("journal.rule"), 527, 14, UI.PAPER)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally.add_child(note)
	tally.add_child(UI.heading("%d  /  %d" % [count, Profile.HONOURS.size()], 18))
	list.add_child(tally)
	list.add_child(UI.meter(float(count) / Profile.HONOURS.size(), UI.GOLD))
	for id: String in Profile.HONOURS:
		if SettingDB.has(id):
			list.add_child(UI.heading(Lang.t(SettingDB.name_key(id)),15))
		var earned := Profile.has_achievement(id)
		var row := UI.hbox(12)
		var title := UI.text(Lang.t("honour." + id), 190, 16, UI.GOLD if earned else UI.DIM)
		title.custom_minimum_size.x = 190
		row.add_child(title)
		row.add_child(UI.text(Lang.t("honour." + id + ".desc"), 390))
		row.add_child(UI.spacer())
		row.add_child(UI.label(Lang.t("camp.won") if earned else "—", 14, UI.GREEN if earned else UI.DIM))
		list.add_child(row)
		list.add_child(HSeparator.new())
