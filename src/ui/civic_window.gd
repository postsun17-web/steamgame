extends Dialog
## The city book pauses play. Refresh order availability in place after each decision.

signal ordered
signal locate(site: Building, kind: String)

const Scene = preload("res://src/ui/civic_scene.gd")
const INK := Color("#342516")
const SEAL := Color("#893e28")
const PAPER := {"korea": Color("#e4ddba"), "china": Color("#eed3a1"), "japan": Color("#e5e0d5")}

var world: World
var nation: String
var target := 0
var terms := 0
var pick := OptionButton.new()
var prev: Button
var next: Button
var when: Label
var entries: Array[Label] = []
var benefits: Array[Label] = []
var growth: Label
var pledge: Label
var special: Button
var actions: Array[Button] = []
var details: Array[Label] = []
var reasons: Array[Label] = []
var status: Label
var cash: Label
var show_site: Button
var cancel_order: Button
var priority: Button
var schedule: HBoxContainer
var slots: Array[Button] = []
var _highlight: StyleBoxFlat
var _choices: Array[Dictionary] = []


func _init(w: World) -> void:
	var country := SettingDB.nation_of(w.setting_id)
	super(Lang.t("folio." + country) + "    ·    " + w.city_name, Vector2(948, 0), false)
	world = w
	nation = country
	_highlight = UI.surface(UI.lacquer().lerp(UI.accent(), 0.14), UI.accent())
	_highlight.border_width_left = 3
	name = "CivicWindow"
	var cols := UI.hbox(14)
	body.add_child(cols)
	var page := UI.paper(1)
	cols.add_child(page)
	var left := UI.vbox(0)
	page.add_child(left)
	left.add_child(Scene.new(nation))
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(margin)
	var records := UI.vbox(5)
	margin.add_child(records)
	when = UI.heading("", 16)
	when.add_theme_color_override("font_color", SEAL)
	records.add_child(when)
	for i in 3:
		var line := ColorRect.new()
		line.custom_minimum_size.y = 1
		line.color = Color(INK, 0.26)
		records.add_child(line)
		var entry := UI.text("", 346, 15, INK)
		entry.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		entry.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if i == 0:
			entry.add_theme_font_override("font", UI.font_bold)
		records.add_child(entry)
		entries.append(entry)
	growth = UI.ink("", 14, true)
	growth.name = "LocalTerms"
	growth.add_theme_color_override("font_color", SEAL)
	records.add_child(growth)
	for mark in [1, 3]:
		var benefit := UI.ink_text("", 346, 14)
		benefit.name = "Benefit%d" % mark
		records.add_child(benefit)
		benefits.append(benefit)

	var right := UI.vbox(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var row := UI.hbox(6)
	row.add_child(UI.heading(Lang.t("folio." + nation + ".target"), 16))
	row.add_child(UI.spacer())
	prev = UI.button("‹", _cycle.bind(-1), 34)
	prev.name = "PreviousTarget"
	next = UI.button("›", _cycle.bind(1), 34)
	next.name = "NextTarget"
	pick.name = "CivicTarget"
	pick.focus_mode = Control.FOCUS_NONE
	pick.custom_minimum_size.x = 215
	pick.fit_to_longest_item = false
	pick.item_selected.connect(_select)
	row.add_child(prev)
	row.add_child(pick)
	row.add_child(next)
	right.add_child(row)
	var offers := UI.hbox(6)
	var normal := UI.button(Lang.t("civic.standard"), _terms.bind(0))
	special = UI.button(Lang.t("civic.terms." + nation), _terms.bind(1))
	special.name = "CivicTerms"
	var group := ButtonGroup.new()
	for opt in [normal, special]:
		opt.toggle_mode = true
		opt.button_group = group
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		offers.add_child(opt)
	normal.set_pressed_no_signal(true)
	right.add_child(offers)
	right.add_child(UI.text(Lang.t("folio." + nation + ".hint"), 475, 14, UI.DIM))
	for i in 3:
		right.add_child(HSeparator.new())
		var choice := UI.hbox(12)
		choice.size_flags_vertical = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size.y = 65
		right.add_child(choice)
		var b := UI.button("", _order.bind(i))
		b.name = "CivicAction%d" % i
		b.custom_minimum_size = Vector2(156, 46)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_override("font", UI.font_bold)
		choice.add_child(b)
		actions.append(b)
		var notes := UI.vbox(3)
		notes.alignment = BoxContainer.ALIGNMENT_CENTER
		notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.add_child(notes)
		var detail := UI.text("", 315, 14, UI.PAPER)
		notes.add_child(detail)
		details.append(detail)
		var reason := UI.text("", 315, 14, UI.RED)
		notes.add_child(reason)
		reasons.append(reason)
	pledge = UI.text("", 872, 14, UI.GOLD)
	pledge.name = "AnnualPledge"
	pledge.mouse_filter = Control.MOUSE_FILTER_PASS
	pledge.tooltip_text = Lang.t("growth.pledge_tip")
	body.add_child(pledge)
	schedule = UI.hbox(6)
	body.add_child(schedule)
	for i in 3:
		var slot := UI.button("",_jump.bind(i))
		slot.name = "Queue%d" % i
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.clip_text = true
		slot.custom_minimum_size = Vector2(210,34)
		slots.append(slot)
		schedule.add_child(slot)
	body.add_child(HSeparator.new())
	var foot := UI.hbox(12)
	body.add_child(foot)
	status = UI.text("", 310, 15, UI.accent())
	status.name = "CivicResult"
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	foot.add_child(status)
	priority = UI.button("", _change.bind(true))
	foot.add_child(priority)
	cancel_order = UI.button(Lang.t("civic.cancel"), _change.bind(false))
	cancel_order.name = "CivicCancel"
	foot.add_child(cancel_order)
	show_site = UI.button("", _show_site, 130)
	show_site.name = "CivicLocate"
	foot.add_child(show_site)
	var treasury := UI.hbox(6)
	treasury.add_child(UI.icon_rect(Assets.icon("coin"), Vector2(20, 20)))
	cash = UI.label("", 16, UI.GOLD)
	cash.name = "Treasury"
	treasury.add_child(cash)
	foot.add_child(treasury)
	refresh()


func _terms(choice: int) -> void:
	terms = choice
	status.text = Lang.t("civic.next")
	refresh()


func _change(promote: bool) -> void:
	var ok := CivicSys.prioritize(world,target) if promote else CivicSys.cancel(world,target)
	if ok:
		ordered.emit()
		status.text = Lang.t("civic.moved" if promote else "civic.cancelled")
		Sfx.play("page" if promote else "undo")
	refresh()


func _jump(i: int) -> void:
	var jobs: Array = world.civic.get("jobs",[])
	if i >= jobs.size():
		return
	var index := pick.get_item_index(int(jobs[i].target))
	if index >= 0:
		_select(index)


func _refresh_schedule() -> void:
	var jobs: Array = world.civic.get("jobs",[])
	schedule.visible = not jobs.is_empty()
	for i in slots.size():
		var slot := slots[i]
		slot.visible = i < jobs.size()
		if not slot.visible:
			continue
		var job: Dictionary = jobs[i]
		var index := pick.get_item_index(int(job.target))
		var caption := pick.get_item_text(index) if index >= 0 else Lang.t("civic.none")
		var eta := CivicSys.arrival(world,job.target) if nation == "korea" else int(job.days)
		var due := Lang.t("civic.days",[eta]) if eta > 0 else Lang.t("civic.full")
		slot.text = "%d   %s   ·   %s" % [i+1,caption,due]
		slot.tooltip_text = caption + "   ·   " + Lang.t(job.key) + "   ·   " + due
		slot.add_theme_color_override("font_color",UI.GOLD if job.target == target else UI.PAPER)
		slot.disabled = index < 0


func _cycle(direction: int) -> void:
	if pick.item_count > 0:
		_select(posmod(pick.selected + direction, pick.item_count))


func _select(index: int) -> void:
	pick.select(index)
	target = pick.get_item_id(index)
	status.text = ""
	refresh()


func _order(index: int) -> void:
	var action := actions[index].text
	var place := pick.text
	var accepted := CivicSys.order(world, index, target, terms)
	if accepted:
		ordered.emit()
		Sfx.play("page")
	else:
		Sfx.play("error")
	refresh()
	status.text = Lang.t("folio.recorded", [place, action]) if accepted else reasons[index].text
	if status.text == "":
		status.text = Lang.t("folio.changed")
	status.add_theme_color_override("font_color", UI.GREEN if accepted else UI.RED)
	UI.reveal(status)


func _site_type() -> String:
	match nation:
		"korea": return "dock"
		"japan": return ["lumber", "papermill", "pottery"][clampi(target, 0, 2)]
	return "granary"


func _site() -> Building:
	if nation == "china":
		return world.buildings.get(target)
	var kind := _site_type()
	for b: Building in world.buildings.values():
		if b.def_id == kind:
			return b
	return null


func _show_site() -> void:
	var site := _site()
	close()
	locate.emit(site, _site_type())


func _refresh_benefits() -> void:
	var done := int(world.civic.get("done", 0))
	growth.text = Lang.t("growth.heading", [done])
	for i in benefits.size():
		var mark := 1 if i == 0 else 3
		var key := "growth.%s.%d" % [nation, mark]
		benefits[i].text = Lang.t("growth.on", [key]) if done >= mark else Lang.t("growth.next", [mark - done, key])
		benefits[i].add_theme_color_override("font_color", Color("185744") if done >= mark else INK)
	if nation == "korea":
		special.text = Lang.t("growth.double" if done >= 1 else "civic.terms.korea")
	pledge.text = LegacyWindow.pledge(world)
	pledge.visible = not pledge.text.is_empty()
	pledge.add_theme_color_override("font_color", UI.GREEN if LegacySys.progress(world) > 0 else UI.YELLOW)


func refresh() -> void:
	_refresh_benefits()
	var options := CivicSys.options(world)
	if options != _choices:
		_choices = options.duplicate(true)
		pick.clear()
		for opt in options:
			var caption := Lang.t(str(opt.label))
			if opt.has("tile"):
				var tile: Vector2i = opt.tile
				caption += "   (%d, %d)" % [tile.x, tile.y]
			pick.add_item(caption, int(opt.id))
		if not options.is_empty():
			pick.select(maxi(0, pick.get_item_index(target)))
			target = pick.get_selected_id()
		else:
			target = 0
			pick.text = Lang.t("civic.none")
		prev.disabled = options.size() < 2
		next.disabled = options.size() < 2
		pick.disabled = options.is_empty()
	_refresh_schedule()
	var lines := CivicSys.lines(world, target)
	when.text = Lang.date(world.year, world.month) + "    ·    " + Lang.season_name(world.season())
	for i in entries.size():
		entries[i].text = lines[i] if i < lines.size() else ""
	cancel_order.visible = CivicSys.can_cancel(world,target)
	priority.text = CivicSys.priority_preview(world,target)
	priority.visible = not priority.text.is_empty()
	var commands := CivicSys.actions(world, target, terms)
	var has_order := commands.any(func(cmd: Dictionary) -> bool: return cmd.get("active", false))
	for i in actions.size():
		if i >= commands.size():
			actions[i].disabled = true
			actions[i].text = "—"
			details[i].text = ""
			reasons[i].text = ""
			continue
		var cmd := commands[i]
		var active := bool(cmd.get("active", false))
		actions[i].text = str(cmd.title)
		details[i].text = str(cmd.detail)
		reasons[i].text = str(cmd.reason)
		reasons[i].visible = not reasons[i].text.is_empty() and (not has_order or active)
		reasons[i].add_theme_color_override("font_color", UI.accent() if active else UI.RED)
		actions[i].disabled = not reasons[i].text.is_empty() or options.is_empty()
		actions[i].tooltip_text = reasons[i].text if actions[i].disabled else details[i].text
		if active:
			actions[i].add_theme_stylebox_override("disabled", _highlight)
			actions[i].add_theme_color_override("font_disabled_color", UI.PAPER)
		else:
			actions[i].remove_theme_stylebox_override("disabled")
			actions[i].remove_theme_color_override("font_disabled_color")
	var site := _site()
	var kind := site.def_id if site else _site_type()
	show_site.text = Lang.t("folio.locate" if site else "folio.place", ["b." + kind])
	show_site.tooltip_text = Lang.t("hud.notice_go" if site else "folio.place_hint")
	if status.text == "":
		status.text = Lang.t(SettingDB.name_key(world.setting_id))
		status.add_theme_color_override("font_color", UI.DIM)
	cash.text = Lang.t("unit.coins", [world.money])
