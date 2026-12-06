extends Dialog
## One market is the centre of each district. Reports pause the city, so rebuild
## the ledger on a decision or a new month, never while the player is typing.
const District = preload("res://src/sim/district_sys.gd")
const Emblems = preload("res://src/ui/build_emblems.gd")
const JADE := Color("215c50")
const OCHRE := Color("794911")
const SEAL := Color("883627")
const SYMBOL := {"life":"housing", "port":"port", "inn":"commerce", "ship":"port",
	"office":"public","bazaar":"commerce","school":"culture","craft":"industry",
	"merchant":"commerce","pottery":"industry"}

signal locate(site: Building)
signal changed

var world: World
var market_id: int
var pick := OptionButton.new()
var entry := LineEdit.new()
var pane := UI.vbox(8)
var page := UI.vbox(5)
var scroller := ScrollContainer.new()
var status := UI.label("",14,UI.accent())
var tabs: Array[Button] = []
var selected := 0
var stamp := -1
var report: Dictionary
var cash := UI.label("",15,UI.GOLD)


func _init(w: World, id: int = -1) -> void:
	super(Lang.t("district.ui.title") + "    ·    " + w.city_name, Vector2(1060,0),false)
	world = w
	market_id = id
	name = "DistrictWindow"
	var top := UI.hbox(10)
	body.add_child(top)
	top.add_child(UI.icon_rect(Emblems.icon("commerce",Assets.skin),Vector2(43,36)))
	pick.name = "DistrictPicker"
	pick.custom_minimum_size.x = 236
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.item_selected.connect(func(index: int) -> void: _select(pick.get_item_id(index)))
	top.add_child(pick)
	var go := UI.button(Lang.t("district.ui.locate"),_locate)
	go.name = "DistrictLocate"
	top.add_child(go)
	top.add_child(UI.spacer())
	entry.name = "DistrictName"
	entry.placeholder_text = Lang.t("district.ui.name")
	entry.tooltip_text = entry.placeholder_text
	entry.max_length = 16
	entry.custom_minimum_size.x = 275
	entry.select_all_on_focus = true
	entry.text_submitted.connect(func(_text: String) -> void: _rename())
	top.add_child(entry)
	var save := UI.button(Lang.t("save.rename"),_rename,92)
	save.name = "DistrictRename"
	top.add_child(save)
	var columns := UI.hbox(16)
	body.add_child(columns)
	var leaf := UI.paper(13)
	leaf.custom_minimum_size.x = 394
	columns.add_child(leaf)
	leaf.add_child(pane)
	var side := UI.vbox(10)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(side)
	var nav := UI.hbox(6)
	side.add_child(nav)
	for tag in ["plan","all","history"]:
		var button := UI.button(Lang.t("district.ui."+tag),_tab.bind(tabs.size()))
		button.name = "DistrictTab"+str(tabs.size())
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nav.add_child(button)
		tabs.append(button)
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.custom_minimum_size = Vector2(548,438)
	scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(scroller)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroller.add_child(page)
	var foot := UI.hbox(10)
	body.add_child(foot)
	status.name = "DistrictResult"
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.clip_text = true
	foot.add_child(status)
	foot.add_child(cash)
	_refresh_picker()
	if pick.item_count == 0:
		top.hide()
		columns.hide()
		status.text = Lang.t("district.ui.no_market")


func _refresh_picker() -> void:
	pick.clear()
	for b: Building in world.buildings.values():
		if b.def_id != "market":
			continue
		var d: Dictionary = District.inspect(world,b.id,pick.item_count > 0)
		pick.add_item(str(d.name)+"   ·   "+Lang.t("district.stage."+str(d.stage)),b.id)
	if pick.item_count > 0:
		var index := maxi(0,pick.get_item_index(market_id))
		pick.select(index)
		market_id = pick.get_item_id(index)


func _select(id: int) -> void:
	market_id = id
	pick.select(pick.get_item_index(id))
	status.text = ""
	selected = 0
	stamp = -1
	refresh()


func _locate() -> void:
	var site: Building = world.buildings.get(market_id)
	if site != null:
		close()
		locate.emit(site)


func _rename() -> void:
	var text := entry.text.strip_edges()
	if text == "" or not District.rename(world,market_id,text):
		status.text = Lang.t("district.ui.invalid")
		status.add_theme_color_override("font_color",UI.YELLOW)
		return
	entry.release_focus()
	_refresh_picker()
	_select(market_id)
	status.text = Lang.t("district.ui.renamed")
	status.add_theme_color_override("font_color",UI.accent())
	changed.emit()


func refresh() -> void:
	if pick.item_count == 0 or stamp == world.tick:
		return
	stamp = world.tick
	report = District.inspect(world,market_id,not world.district_dirty)
	if report.is_empty():
		close()
		return
	# A translated default name may be longer than an editable custom name.
	entry.placeholder_text = report.name
	entry.text = report.name if str(report.name).length() <= entry.max_length else ""
	cash.text = Lang.t("hud.money")+"   "+Lang.t("unit.coins",[world.money])
	_summary()
	_tab(selected)


func _summary() -> void:
	UI.clear(pane)
	var h := UI.hbox(12)
	pane.add_child(h)
	var officer := OfficerSys.holder(world,"admin")
	var mood := "worried" if report.bad > 0 or not report.active else ("pleased" if report.stage >= 4 else "neutral")
	var mount := PanelContainer.new()
	mount.add_theme_stylebox_override("panel", UI.surface(UI.lacquer(), OCHRE, 3, 3))
	mount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(mount)
	var face := UI.icon_rect(Portrait.sitter(officer,world.setting_id,world.map_seed,90,mood),Vector2(90,108))
	face.name = "DistrictAdministrator"
	mount.add_child(face)
	var titles := UI.vbox(4)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(titles)
	var author := Lang.t("atelier.clerk_report") if officer.is_empty() else Lang.t("atelier.adviser")+"  ·  "+OfficerSys.name_of(officer,Lang.locale,Assets.skin)
	titles.add_child(UI.text(author,230,14,OCHRE))
	var stage := UI.ink("%d   %s" % [report.stage,Lang.t("district.stage."+str(report.stage))],18,true)
	stage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stage.add_theme_color_override("font_color",SEAL)
	titles.add_child(stage)
	titles.add_child(UI.text(Lang.t("district.ui.people",[report.plots,report.pop]),230,14,JADE))
	var progress := UI.hbox(4)
	titles.add_child(progress)
	for i in 5:
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(20,4)
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.color = SEAL if i < report.stage else Color(OCHRE,0.23)
		segment.tooltip_text = Lang.t("district.stage."+str(i+1))
		progress.add_child(segment)
	_rule(pane)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",16)
	grid.add_theme_constant_override("v_separation",6)
	pane.add_child(grid)
	for key in ["food","water","health","safety","edu","goods","culture"]:
		var col := UI.vbox(2)
		col.custom_minimum_size.x = 170
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(col)
		var label_row := UI.hbox(3)
		col.add_child(label_row)
		var amount := int(report[key])
		var tint := JADE if amount >= 80 else (OCHRE if amount >= 50 else SEAL)
		label_row.add_child(UI.ink(Lang.t("hud.food" if key == "food" else "svc."+key),14))
		label_row.add_child(UI.spacer())
		label_row.add_child(UI.label(str(amount)+"%",14,tint))
		var bar := UI.meter(amount/100.0,tint)
		bar.add_theme_stylebox_override("background",UI.surface(Color("cab890"),Color("cab890"),0,0))
		col.add_child(bar)
	_rule(pane)
	var spec := str(report.spec)
	var label := Lang.t("district.ui.benefit")
	if spec != "":
		label += "     ·     "+Lang.t("district.spec."+spec)
	pane.add_child(UI.ink(label,16,true))
	var effect := Lang.t("district.ui.unset" if spec == "" else "district.effect."+spec)
	if report.build > 0:
		effect = Lang.t("district.ui.rebuilding",["district.spec."+str(report.pending),report.build])
	elif report.bad >= 2 and spec != "":
		effect = Lang.t("district.ui.halt")
	pane.add_child(UI.text(effect,354,14,SEAL if report.bad >= 2 else JADE))
	pane.add_child(UI.text(Lang.t("district.ui.range"),354,13,OCHRE))
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.add_child(space)
	_rule(pane)
	pane.add_child(UI.ink(Lang.t("district.ui.balance",[report.income,report.upkeep]),14,true))


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(OCHRE,0.34)
	line.custom_minimum_size.y = 1
	parent.add_child(line)


func _tab(index: int) -> void:
	selected = index
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == index)
	UI.clear(page)
	scroller.scroll_vertical = 0
	match index:
		0: _plan()
		1: _all()
		2: _history()


func _plan() -> void:
	var stage := int(report.stage)
	var spec := str(report.spec)
	if not report.active:
		page.add_child(UI.text(Lang.t("district.ui.idle"),520,14,UI.RED))
	if report.bad > 0 and spec != "":
		page.add_child(UI.text(Lang.t("district.ui.warn" if report.bad == 1 else "district.ui.halt"),520,14,UI.YELLOW))
	var advice: String
	if report.build > 0:
		advice = Lang.t("district.ui.rebuilding",["district.spec."+str(report.pending),report.build])
	elif stage <= 2:
		advice = Lang.t("district.ui.next2" if stage==1 else "district.ui.next3")
	elif stage == 3:
		advice = Lang.t("district.ui.streak",[mini(2,report.streak)])
	elif stage == 4:
		advice = Lang.t("district.ui.fame",[mini(6,report.fame)])
	else:
		advice = Lang.t("district.ui.famous")
	page.add_child(UI.text(advice,520,15,UI.GOLD))
	if Assets.skin == "korea":
		var dock := Lang.t("district.ui.dock" if report.dock >= 0 else "district.ui.no_dock")
		var sailing := Lang.t("district.ui.ship" if report.recent else "district.ui.no_ship")
		page.add_child(UI.text(dock+"   ·   "+sailing,520,14,UI.DIM))
	if spec != "" and report.build == 0:
		page.add_child(UI.text(Lang.t("district.ui.cost",[100]),520,14,UI.DIM))
	for option: String in District.options(world):
		_offer(option)


func _offer(spec: String) -> void:
	page.add_child(HSeparator.new())
	var line := UI.hbox(12)
	page.add_child(line)
	var col := UI.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(col)
	var head := UI.hbox(7)
	col.add_child(head)
	head.add_child(UI.icon_rect(Emblems.icon(SYMBOL[spec],Assets.skin),Vector2(31,26)))
	head.add_child(UI.heading(Lang.t("district.spec."+spec),16))
	head.add_child(UI.spacer())
	var charge := District.monthly_fee(world,spec)
	var discounted := not world.sandbox and charge<District.fee(spec)
	var cost := Lang.t("district.ui.monthly",[charge])
	if discounted:
		cost += "  ·  "+Lang.t("district.guild")
	head.add_child(UI.label(cost,13,UI.GOLD if discounted else UI.DIM))
	col.add_child(UI.text(Lang.t("district.effect."+spec),365,14))
	col.add_child(UI.text(Lang.t("district.need."+spec),365,13,UI.accent()))
	var active: bool = report.spec == spec
	var label := "current" if active else ("change" if report.spec != "" else "choose")
	var action := UI.button(Lang.t("district.ui."+label),_choose.bind(spec),126)
	action.name = "DistrictChoice_"+spec
	action.custom_minimum_size.y = 38
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.disabled = active or not District.can_choose(world,market_id,spec)
	if active:
		action.add_theme_color_override("font_disabled_color",UI.GOLD)
	elif action.disabled:
		action.tooltip_text = Lang.t("district.ui.blocked")+"\n"+Lang.t("district.need."+spec)
	line.add_child(action)


func _choose(spec: String) -> void:
	if not District.can_choose(world,market_id,spec):
		return
	if report.spec != "":
		Dialog.confirm(self,Lang.t("district.ui.change"),Lang.t("district.ui.confirm",["district.spec."+spec,100]),
			Lang.t("district.ui.change"),Lang.t("ui.cancel"),_commit.bind(spec))
		return
	_commit(spec)


func _commit(spec: String) -> void:
	if not District.choose(world,market_id,spec):
		status.text = Lang.t("district.ui.blocked")
		return
	_refresh_picker()
	_select(market_id)
	Sfx.play("notice_good")
	changed.emit()


func _all() -> void:
	for index in pick.item_count:
		var id := pick.get_item_id(index)
		var d: Dictionary = District.inspect(world,id,true)
		var line := UI.hbox(10)
		page.add_child(line)
		var button := UI.button(str(d.name),_select.bind(id),189)
		button.clip_text = true
		button.tooltip_text = str(d.name)
		line.add_child(button)
		var note := UI.vbox(2)
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(note)
		var heading := Lang.t("district.stage."+str(d.stage))
		if d.spec != "":
			heading += "  ·  "+Lang.t("district.spec."+str(d.spec))
		note.add_child(UI.text(heading,297,15,UI.GOLD if d.active and d.bad == 0 else UI.YELLOW))
		note.add_child(UI.text(Lang.t("district.ui.people",[d.plots,d.pop]),297,14))
		note.add_child(UI.text(Lang.t("district.ui.balance",[d.income,d.upkeep]),297,13,UI.DIM))
		page.add_child(HSeparator.new())


func _history() -> void:
	if not report.patron.is_empty():
		var card := UI.paper(10)
		var row := UI.hbox(12)
		card.add_child(row)
		var state := str(report.get("promise","pending" if report.due>=0 else "record"))
		var mood := "pleased" if state=="paid" else ("worried" if state in ["idle","small","warning"] else "resolved")
		var face := Portrait.sitter(report.patron,world.setting_id,world.map_seed,80,mood)
		var portrait := UI.icon_rect(face,Vector2(80,96))
		portrait.name = "StreetPatron"
		row.add_child(portrait)
		var detail := UI.vbox(4)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		detail.add_child(UI.ink(OfficerSys.name_of(report.patron,Lang.locale,SettingDB.nation_of(world.setting_id)),17,true))
		if report.has("promised"):
			var date := Lang.date(int(report.promised)/12,int(report.promised)%12+1)
			detail.add_child(UI.ink_text(Lang.t("promise.due",[date]),385,14))
		detail.add_child(UI.ink_text(Lang.t("promise."+state,[90]),385,14))
		row.add_child(detail)
		page.add_child(card)
	if report.history.is_empty():
		page.add_child(UI.text(Lang.t("district.ui.empty"),520,15,UI.DIM))
	for line: String in report.history:
		page.add_child(UI.text(line,520,15))
		page.add_child(HSeparator.new())
