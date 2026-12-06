class_name WorldWindow
extends Dialog
## The world chart: ports and prices, the city's ships, what is traded, expeditions
## against pirate lairs, the court's requests and the log of voyages.

const MAP := Vector2i(638, 544)
const REPORT_WIDTH := 520
const WRAP := 456
const VERMILION := Color("#8b3426")
const JADE := Color("#215c50")
const FADED := Color("#665641")
const TABS: Array[String] = ["port", "ships", "goods", "fleet", "court"]

var world: World
var map: WorldMapView
var tab: String = "port"
var _tab_btns: Dictionary = {}
var _pane: VBoxContainer
var _scroll: ScrollContainer
var _sig: String = "?"
var _live: Array[Callable] = []        # small updates that run without rebuilding the pane
var _men: int = -1                     # soldiers picked for the expedition (-1 = everyone)


func _init(w: World) -> void:
	super(Lang.t("world.title"), Vector2(1190, 0), false)
	world = w
	var cols := UI.hbox(12)
	body.add_child(cols)
	map = WorldMapView.new(w, MAP)
	cols.add_child(map)
	map.port_clicked.connect(func(_id: String) -> void:
		_scroll.scroll_vertical = 0
		show_tab("port"))
	map.den_clicked.connect(func(_id: String) -> void:
		_scroll.scroll_vertical = 0
		show_tab("fleet"))
	var right := UI.vbox(8)
	right.custom_minimum_size = Vector2(REPORT_WIDTH, MAP.y)
	cols.add_child(right)
	var bar := UI.hbox(4)
	right.add_child(bar)
	for t in TABS:
		var b := UI.button(Lang.t("world.tab." + t), func() -> void: show_tab(t))
		b.toggle_mode = true
		var tab_idle := UI.surface(UI.lacquer(),Color(UI.GOLD_DIM,0.35),7,5)
		tab_idle.set_border_width_all(0)
		tab_idle.border_width_bottom = 1
		b.add_theme_stylebox_override("normal",tab_idle)
		var paper_tab := UI.surface(Color(UI.Folio.STOCK.get(Assets.skin,"efe2bf")),UI.GOLD_DIM,7,5)
		paper_tab.border_width_bottom = 0
		for mode in ["pressed","hover_pressed"]:
			b.add_theme_stylebox_override(mode,paper_tab)
			b.add_theme_color_override("font_"+mode+"_color",UI.INK)
		b.add_theme_font_size_override("font_size", 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(b)
		_tab_btns[t] = b
	var paper := UI.paper(10)
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(paper)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(scroll)
	_pane = UI.vbox(6)
	_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_pane)
	if not w.known_ports.is_empty():
		map.selected = str(w.known_ports[0])
	for id: String in w.dens:
		if TradeSys.den_active(w, id):
			map.selected_den = id
			break


func show_tab(t: String) -> void:
	if tab != t:
		_scroll.scroll_vertical = 0
	tab = t
	map.focus_dens = t == "fleet"
	map.queue_redraw()
	_sig = "?"
	refresh()


## Called twice a second by the HUD while the window is open.
func refresh() -> void:
	map.focus_dens = tab == "fleet"
	var sig := _signature()
	if sig != _sig:
		_sig = sig
		_rebuild()
	for f in _live:
		f.call()


func _rebuild() -> void:
	UI.clear(_pane)
	_live.clear()
	for t: String in _tab_btns:
		(_tab_btns[t] as Button).set_pressed_no_signal(t == tab)
	match tab:
		"port":
			_build_port()
		"ships":
			_build_ships()
		"goods":
			_build_goods()
		"fleet":
			_build_fleet()
		"court":
			_build_court()


## Everything that changes the shape of the current pane; numbers that merely tick are
## handled by the _live updaters.
func _signature() -> String:
	var w := world
	var s := tab + "|" + map.selected + "|" + map.selected_den
	match tab:
		"port":
			s += "|%s|%d|%s" % [TradeSys.known(w, map.selected), roundi(TradeSys.risk(w, map.selected) * 100.0), w.bonus("trade")]
			s += "|" + str(w.route_imports.get(map.selected, ""))
			for sh in w.ships:
				s += "|%d%s%s%s" % [int(sh["id"]), str(sh["state"]), str(sh["dest"]), sh.get("next_dest", "-")]
		"ships":
			s += str(w.known_ports)
			s += "|%d|%d|%s|%s" % [TradeSys.berths(w), TradeSys.yards(w), TradeSys.can_build(w, "merchant"), TradeSys.can_build(w, "war")]
			for sh in w.ships:
				s += "|%d%s%s%s" % [int(sh["id"]), str(sh["state"]), str(sh["dest"]), sh.get("next_dest", "-")]
		"goods":
			s += str(w.comforts) + "|" + str(TradeSys._count(w, "tradepost", true))
			for g in Goods.ALL:
				var pol := TradeSys.policy(w, g)
				s += "|%d:%d" % [int(pol["mode"]), int(pol["keep"])]
		"fleet":
			s += str(MilitarySys.raid_active(w))
			s += "|%d|%d|%d|%s|%d" % [TradeSys.war_ready(w), w.troops(), _men, w.fleet.get("state", ""), int(w.bonus("navy") * 100.0)]
			for id: String in w.dens:
				s += "|%d:%d" % [int(float(w.dens[id]["str"])), int(w.dens[id]["quiet"])]
		"court":
			s += "|%d|%s|%d|%s|%d" % [int(w.favor), w.request.get("kind", ""), int(w.request.get("left", 0)), CourtSys.can_deliver(w), w.voyage_log.size()]
			if not w.voyage_log.is_empty():
				s += str(w.voyage_log[w.voyage_log.size() - 1]["key"]) + str(w.voyage_log[w.voyage_log.size() - 1]["m"])
	return s


func _ship_name(s: Dictionary) -> String:
	return Lang.t("ship.name", ["ship." + str(s["kind"]), int(s["id"])])


static func _ship_status(s: Dictionary) -> String:
	var dest := str(s["dest"])
	match str(s["state"]):
		"build":
			return Lang.t("world.st.build", [int(s["t"]), int(s["days"])])
		"home":
			if str(s["kind"]) == "war":
				return Lang.t("world.st.guard")
			return Lang.t("world.st.idle") if dest == "" else Lang.t("world.st.loading", [PortDB.name_key(dest)])
		"out":
			return Lang.t("world.st.out", [PortDB.name_key(dest), maxi(0, int(s["days"]) - int(s["t"]))])
		"port":
			return Lang.t("world.st.port", [PortDB.name_key(dest)])
		"back":
			return Lang.t("world.st.back", [maxi(0, int(s["days"]) - int(s["t"]))])
		"fleet":
			return Lang.t("world.st.fleet")
	return ""


func _label(text: String, font_size: int = 14, color: Color = UI.PAPER) -> Label:
	var l := UI.ink(text, font_size, color == UI.GOLD)
	_tint(l, color)
	return l


func _tint(l: Label, color: Color) -> void:
	if color == UI.GREEN:
		l.add_theme_color_override("font_color", JADE)
	elif color == UI.DIM:
		l.add_theme_color_override("font_color", FADED)
	elif color in [UI.RED, UI.YELLOW, UI.GOLD]:
		l.add_theme_color_override("font_color", VERMILION)


func _text(text: String, width: float, font_size: int, color: Color = UI.PAPER) -> Label:
	var l := UI.ink_text(text, width, font_size)
	_tint(l, color)
	return l


func _note(text: String, color: Color = UI.DIM) -> void:
	_pane.add_child(_text(text, WRAP, 14, color))


func _rule(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = Color(FADED, 0.35)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _progress(parent: Control, state: Dictionary, days: int = 0) -> void:
	var row := UI.hbox(10)
	parent.add_child(row)
	var bar := UI.meter(0, JADE)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 6
	bar.add_theme_stylebox_override("background", UI.surface(Color("#d1c39c"), Color("#c2b48f"), 0, 0))
	row.add_child(bar)
	var label := _label("", 13, UI.DIM)
	row.add_child(label)
	_live.append(func() -> void:
		var total := maxi(1, days if days > 0 else int(state.get("days", 1)))
		var elapsed := clampi(int(state.get("t", 0)), 0, total)
		bar.value = float(elapsed) / total
		label.text = Lang.t("folio.trade.progress", [elapsed, total]))


# =======================================================================================
# A port
# =======================================================================================

func _price_table(title: String, goods: Dictionary, selling: bool) -> void:
	_rule(_pane)
	_pane.add_child(UI.ink(title, 15, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 1)
	_pane.add_child(grid)
	for head: String in ["world.col.good", "world.col.price", "world.col.vs", "world.col.stock", "world.col.ours" if selling else "world.col.want"]:
		var title_l := _label(Lang.t(head), 13, UI.DIM)
		if head != "world.col.good":
			title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		title_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(title_l)
	var list: Array = goods.keys()
	list.sort_custom(func(a: String, b: String) -> bool:
		return float(goods[a]) > float(goods[b]) if selling else float(goods[a]) < float(goods[b]))
	for g: String in list:
		var price := TradeSys.sell_price(world, map.selected, g) if selling else TradeSys.buy_price(world, map.selected, g)
		var pct := roundi((float(price) / int(Goods.PRICE[g]) - 1.0) * 100.0)
		grid.add_child(_label(Lang.t(Goods.name_key(g)), 14))
		var price_l := UI.ink(str(price), 14, true)
		var difference := _label("%+d%%" % pct, 13, UI.GREEN if (pct > 0) == selling else UI.RED)
		var stock := _label("", 14)
		var amount := _label("", 14, UI.GOLD)
		for cell: Label in [price_l, difference, stock, amount]:
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(cell)
		_live.append(func() -> void:
			stock.text = Lang.num(world.stock(g))
			var n := TradeSys.surplus(world, g) if selling else TradeSys.shortfall(world, g)
			amount.text = Lang.num(n) if n > 0 else "—")


func _route_import(id: String, goods: Dictionary) -> void:
	if goods.is_empty():
		return
	var row := UI.hbox(10)
	var label := UI.ink(Lang.t("depth.priority"), 14, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var pick := OptionButton.new()
	pick.name = "RouteImport"
	pick.accessibility_name = label.text
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_item(Lang.t("depth.normal"))
	var current := str(world.route_imports.get(id, ""))
	var options: Array[String] = [""]
	for good: String in Goods.ALL:
		if goods.has(good):
			options.append(good)
			pick.add_item(Lang.t(Goods.name_key(good)))
	pick.selected = maxi(0, options.find(current))
	pick.item_selected.connect(func(index: int) -> void:
		if TradeSys.set_route_import(world, id, options[index]):
			Sfx.play("click")
			refresh())
	row.add_child(pick)
	row.add_child(UI.button(Lang.t("world.tab.goods"), func() -> void: show_tab("goods")))
	_pane.add_child(row)
	var policy := TradeSys.policy(world, current)
	var inactive: bool = not current.is_empty() and (int(policy.mode) != TradeSys.MODE_IMPORT or int(policy.keep) <= 0)
	_note(Lang.t("depth.enable") if inactive else Lang.t("depth.rule"), UI.YELLOW if inactive else UI.DIM)


func _build_port() -> void:
	var w := world
	var id := map.selected
	if not TradeSys.port_open(w, id):
		_note(Lang.t("world.pick_port"))
		return
	var seen := TradeSys.known(w, id)
	var p := PortDB.get_port(id)
	var title := UI.hbox(8)
	_pane.add_child(title)
	title.add_child(UI.icon_rect(preload("res://src/ui/build_emblems.gd").icon("port",Assets.skin),Vector2(36,30)))
	title.add_child(UI.ink(Lang.t(PortDB.name_key(id)), 20, true))
	title.add_child(UI.spacer())
	var count := 0
	for ship in w.ships:
		if ship.kind == "merchant" and ship.get("next_dest", ship.dest) == id:
			count += 1
	title.add_child(_label(Lang.t("folio.trade.assigned", [count]), 14, UI.GOLD))
	var info := UI.hbox(14)
	_pane.add_child(info)
	info.add_child(_label(Lang.t("world.distance", [int(PortDB.distance(TradeSys.home(w), id))]), 13, UI.DIM))
	info.add_child(_label(Lang.t("world.days", [TradeSys.leg_days(w, id)]), 13, UI.DIM))
	var risk := int(roundf(TradeSys.risk(w, id) * 100.0))
	info.add_child(_label(Lang.t("world.risk", [risk]), 13, UI.RED if risk >= 15 else (UI.YELLOW if risk > 0 else UI.GREEN)))
	if seen:
		_note(Lang.t(PortDB.desc_key(id)), UI.PAPER)
		_route_import(id, p["sells"])
		_price_table(Lang.t("world.they_buy"), p["buys"], true)
		_note(Lang.t("world.other_goods", [int(TradeSys.OTHER_PRICE * 100.0)]))
		_price_table(Lang.t("world.they_sell"), p["sells"], false)
	else:
		_note(Lang.t("world.unknown.desc"), UI.YELLOW)
	_rule(_pane)
	_pane.add_child(UI.ink(Lang.t("world.routes"), 15, true))
	var any := false
	for s in w.ships:
		if str(s["kind"]) != "merchant":
			continue
		any = true
		var row := UI.hbox(8)
		_pane.add_child(row)
		var nm := UI.ink(_ship_name(s), 14, true)
		nm.custom_minimum_size.x = 110
		row.add_child(nm)
		var st := _text("", 0, 13, UI.DIM)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(st)
		_live.append(func() -> void: st.text = _ship_status(s))
		var sid := int(s["id"])
		var here := str(s.get("next_dest", s["dest"])) == id
		var b := UI.button(Lang.t("world.route_off") if here else Lang.t("world.send_here"), func() -> void:
			TradeSys.assign(world, sid, "" if here else id)
			show_tab("port"))
		row.add_child(b)
		if s["state"] in ["out","back","port"] and str(s.dest) == id:
			_progress(_pane, s, TradeSys.PORT_DAYS if s.state == "port" else 0)
		if s.has("next_dest"):
			_note(_order_text(s), UI.GOLD)
	if not any:
		_note(Lang.t("world.no_merchant"))
		_pane.add_child(UI.button(Lang.t("port.open_ships"), func() -> void: show_tab("ships")))


func _order_text(s: Dictionary) -> String:
	var dest := str(s["next_dest"])
	return Lang.t("world.next_route", [PortDB.name_key(dest) if dest != "" else "world.no_route"])


# =======================================================================================
# Ships
# =======================================================================================

func _build_ships() -> void:
	var w := world
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 14)
	_pane.add_child(top)
	top.add_child(_label(Lang.t("world.berths", [w.ships.size(), TradeSys.berths(w)]), 14))
	var yards := TradeSys.yards(w)
	top.add_child(_label(Lang.t("world.yards", [yards]), 14, UI.PAPER if yards > 0 else UI.YELLOW))
	top.add_child(_label(Lang.t("world.ship_upkeep", [TradeSys.upkeep(w)]), 13, UI.DIM))
	var row := HFlowContainer.new()
	_pane.add_child(row)
	for kind: String in ["merchant", "war"]:
		var k: Dictionary = TradeSys.KINDS[kind]
		var why := TradeSys.can_build(w, kind)
		var b := UI.button(Lang.t("world.build", ["ship." + kind, int(k["cost"]), int(k["wood"])]), func() -> void:
			if TradeSys.build_ship(world, kind):
				Sfx.play("build")
			show_tab("ships"))
		b.disabled = why != ""
		if why != "":
			b.tooltip_text = Lang.t(why)
		row.add_child(b)
	var why_m := TradeSys.can_build(w, "merchant")
	if why_m != "":
		_note(Lang.t(why_m), UI.YELLOW)
	_note(Lang.t("world.ships.help"))
	_rule(_pane)
	if w.ships.is_empty():
		_note(Lang.t("world.no_ships"))
	var open_ports := TradeSys.ports(w)
	for s in w.ships:
		var v := UI.vbox(5)
		_pane.add_child(v)
		var head := UI.hbox(10)
		v.add_child(head)
		var art := "warship_0" if str(s["kind"]) == "war" else "ship_0"
		head.add_child(UI.icon_rect(Assets.sprite(art),Vector2(42,38)))
		head.add_child(_label(_ship_name(s), 15, UI.GOLD))
		var st := _text("", 0, 14)
		st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		st.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(st)
		_live.append(func() -> void: st.text = _ship_status(s))
		if s.state in ["out","back","build","port"]:
			_progress(v, s, TradeSys.PORT_DAYS if s.state == "port" else 0)
		elif s.state == "fleet" and not w.fleet.is_empty():
			_progress(v, w.fleet)
		var line := UI.hbox(8)
		v.add_child(line)
		var sid := int(s["id"])
		if str(s["kind"]) == "merchant":
			var cargo := _text("", WRAP, 13, UI.DIM)
			v.add_child(cargo)
			_live.append(func() -> void:
				var items: Array[String] = []
				var n := 0
				for g: String in s.cargo:
					n += int(s.cargo[g])
					items.append("%s %s" % [Lang.t(Goods.name_key(g)), Lang.num(int(s.cargo[g]))])
				cargo.text = Lang.t("folio.trade.hold", [n, TradeSys.KINDS.merchant.cap])
				if not items.is_empty():
					cargo.text += "   ·   " + ", ".join(items))
			line.add_child(_label(Lang.t("world.route"), 13, UI.DIM))
			var pick := OptionButton.new()
			pick.focus_mode = Control.FOCUS_NONE
			pick.add_item(Lang.t("world.no_route"), 0)
			var sel := 0
			for i in open_ports.size():
				var pid := str(open_ports[i]["id"])
				var label := Lang.t(PortDB.name_key(pid))
				if not TradeSys.known(w, pid):
					label += "  (?)"
				pick.add_item(label, i + 1)
				if pid == str(s.get("next_dest", s["dest"])):
					sel = i + 1
			pick.selected = sel
			pick.item_selected.connect(func(i: int) -> void:
				TradeSys.assign(world, sid, str(open_ports[i - 1]["id"]) if i > 0 else "")
				map.queue_redraw()
				Sfx.play("click"))
			line.add_child(pick)
			v.add_child(_label(Lang.t("world.ship_tally", [int(s["trips"]), int(s["earned"])]), 13, UI.DIM))
			if s.has("next_dest"):
				v.add_child(_text(_order_text(s), WRAP - 16, 13, UI.GOLD))
			elif s["state"] == "home" and s["dest"] != "":
				v.add_child(_text(Lang.t("world.wait.help", [TradeSys.MIN_CARGO]), WRAP - 16, 13, UI.DIM))
		if str(s["state"]) == "home" or str(s["state"]) == "build":
			line.add_child(UI.spacer())
			line.add_child(UI.button(Lang.t("world.sell_ship", [int(TradeSys.KINDS[str(s["kind"])]["cost"]) / 3]), func() -> void:
				TradeSys.sell_ship(world, sid)
				Sfx.play("coin")
				show_tab("ships")))
		_rule(_pane)


# =======================================================================================
# What is traded
# =======================================================================================

func _build_goods() -> void:
	var w := world
	_note(Lang.t("world.goods.help"))
	var offices := TradeSys._count(w, "tradepost", true)
	_note(Lang.t("world.offices", [offices]) if offices > 0 else Lang.t("world.no_office"), UI.PAPER if offices > 0 else UI.YELLOW)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3)
	_pane.add_child(grid)
	for head: String in ["world.col.good", "world.col.stock", "world.col.mode", "", "world.col.keep", ""]:
		grid.add_child(_label(Lang.t(head) if head != "" else "", 12, UI.DIM))
	for g in Goods.ALL:
		var pol := TradeSys.policy(w, g)
		var mode := int(pol["mode"])
		var keep := int(pol["keep"])
		var goal := TradeSys.reserve_goal(w, g)
		var title := Lang.t(Goods.name_key(g))
		if goal > 0 and mode != TradeSys.MODE_NONE:
			var preset := UI.button("%s · %d" % [title, goal], func() -> void:
				TradeSys.set_policy(world, g, mode, goal)
				show_tab("goods"), 120)
			preset.tooltip_text = Lang.t("fin.stock_target", [goal])
			grid.add_child(preset)
		else:
			var nm := _label(title, 14)
			nm.custom_minimum_size.x = 120
			grid.add_child(nm)
		var stock := _label("", 14, UI.GOLD)
		stock.custom_minimum_size.x = 50
		grid.add_child(stock)
		_live.append(func() -> void: stock.text = str(world.stock(g)))
		var mb := UI.button(Lang.t("world.mode.%d" % mode), func() -> void:
			TradeSys.set_policy(world, g, (mode + 1) % 3, keep)
			show_tab("goods"), 90)
		if mode == TradeSys.MODE_EXPORT:
			mb.add_theme_color_override("font_color", UI.GREEN)
		elif mode == TradeSys.MODE_IMPORT:
			mb.add_theme_color_override("font_color", UI.YELLOW)
		grid.add_child(mb)
		var minus := UI.button("−", func() -> void:
			TradeSys.set_policy(world, g, mode, keep - 10)
			show_tab("goods"), 30)
		minus.disabled = mode == TradeSys.MODE_NONE or keep <= 0
		grid.add_child(minus)
		var kl := _label(str(keep) if mode != TradeSys.MODE_NONE else "—", 14)
		kl.custom_minimum_size.x = 40
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(kl)
		var plus := UI.button("+", func() -> void:
			TradeSys.set_policy(world, g, mode, keep + 10)
			show_tab("goods"), 30)
		plus.disabled = mode == TradeSys.MODE_NONE or keep >= maxi(990, goal)
		grid.add_child(plus)
	_note(Lang.t("world.comforts", [int(roundf(w.comforts * 25.0))]))


# =======================================================================================
# Expeditions
# =======================================================================================

func _build_fleet() -> void:
	var w := world
	var title := UI.hbox(8)
	_pane.add_child(title)
	title.add_child(UI.icon_rect(Assets.sprite("warship_0"),Vector2(52,42)))
	title.add_child(UI.ink(Lang.t("world.dens"), 17, true))
	if w.dens.is_empty():
		_note(Lang.t("world.no_dens"))
		return
	_note(Lang.t("world.dens.help"))
	for id: String in w.dens:
		var d: Dictionary = w.dens[id]
		var row := UI.hbox(10)
		_pane.add_child(row)
		var nm := _label(Lang.t(PortDB.den_key(id)), 14, UI.GOLD if id == map.selected_den else UI.PAPER)
		nm.custom_minimum_size.x = 150
		row.add_child(nm)
		if TradeSys.den_active(w, id):
			row.add_child(_label(Lang.t("world.den.str", [int(float(d["str"]))]), 13, UI.RED))
			row.add_child(_label(Lang.t("world.days", [TradeSys.den_days(w, id)]), 13, UI.DIM))
			if id != map.selected_den:
				row.add_child(UI.button(Lang.t("world.den.pick"), func() -> void:
					map.selected_den = id
					show_tab("fleet")))
		else:
			row.add_child(_label(Lang.t("world.den.quiet", [int(d["quiet"])]), 13, UI.GREEN))
	_rule(_pane)
	var ready := TradeSys.war_ready(w)
	var troops := w.troops()
	var top := UI.hbox(14)
	_pane.add_child(top)
	top.add_child(_label(Lang.t("world.war_ready", [ready]), 14, UI.PAPER if ready > 0 else UI.YELLOW))
	top.add_child(_label(Lang.t("world.troops", [troops]), 14))
	if not w.fleet.is_empty():
		var st := _text("", WRAP, 14, UI.GOLD)
		_pane.add_child(st)
		_pane.add_child(UI.ink(Lang.t("folio.trade.convoy", [w.fleet.ships.size()]), 14, true))
		_progress(_pane, w.fleet)
		_live.append(func() -> void:
			if world.fleet.is_empty():
				return
			var left := maxi(0, int(world.fleet["days"]) - int(world.fleet["t"]))
			st.text = Lang.t("world.fleet.out" if str(world.fleet["state"]) == "out" else "world.fleet.back",
				[PortDB.den_key(str(world.fleet["den"])), left, int(world.fleet["men"])]))
		return
	var den := map.selected_den
	if not TradeSys.den_active(w, den):
		_note(Lang.t("world.den.none"))
		return
	var men := troops if _men < 0 else mini(_men, troops)
	var pick := UI.hbox(8)
	_pane.add_child(pick)
	pick.add_child(_label(Lang.t("world.men"), 14))
	var minus := UI.button("−", func() -> void:
		_men = maxi(0, men - 6)
		show_tab("fleet"), 30)
	minus.disabled = men <= 0
	pick.add_child(minus)
	var ml := _label(str(men), 15, UI.GOLD)
	ml.custom_minimum_size.x = 40
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick.add_child(ml)
	var plus := UI.button("+", func() -> void:
		_men = mini(troops, men + 6)
		show_tab("fleet"), 30)
	plus.disabled = men >= troops
	pick.add_child(plus)
	var power := TradeSys.fleet_power(w, ready, men)
	var foe := float(w.dens[den]["str"])
	var odds := "world.odds.poor"
	var col := UI.RED
	if power >= foe * 1.3:
		odds = "world.odds.good"
		col = UI.GREEN
	elif power >= foe * 0.95:
		odds = "world.odds.even"
		col = UI.YELLOW
	_pane.add_child(_text(Lang.t("world.power", [int(power), int(foe)]) + "  " + Lang.t(odds), WRAP, 14, col))
	var why := TradeSys.can_launch(w, den, men)
	var go := UI.button(Lang.t("world.launch", [PortDB.den_key(den)]), func() -> void:
		if TradeSys.launch(world, den, men):
			Sfx.play("start")
		_men = -1
		show_tab("fleet"), 220)
	go.disabled = why != ""
	_pane.add_child(go)
	if why != "":
		_note(Lang.t(why), UI.YELLOW)
	_note(Lang.t("world.fleet.help"))


# =======================================================================================
# The court and the log
# =======================================================================================

func _build_court() -> void:
	var w := world
	var fav := int(w.favor)
	var courier := UI.hbox(12)
	_pane.add_child(courier)
	var expression := "worried" if fav < 25 else ("pleased" if fav >= 70 else "neutral")
	if not w.request.is_empty():
		expression = "alert" if int(w.request.get("left",0))<=1 else "resolved"
	courier.add_child(UI.icon_rect(Portrait.sitter({"portrait_slot":OfficerSys.envoy_plate(w.setting_id)},w.setting_id,w.map_seed ^ 173,80,expression),Vector2(80,96)))
	var dispatch := UI.vbox(5)
	dispatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dispatch.alignment = BoxContainer.ALIGNMENT_CENTER
	courier.add_child(dispatch)
	dispatch.add_child(UI.ink(Lang.t("world.tab.court"),18,true))
	dispatch.add_child(_label(Lang.t("world.favor", [fav]), 15, UI.GREEN if fav >= 70 else (UI.RED if fav < 25 else UI.PAPER)))
	dispatch.add_child(_text(Lang.t("world.favor.help"),340,14,UI.DIM))
	if w.request.is_empty():
		_note(Lang.t("world.no_request"), UI.PAPER)
	else:
		var v := UI.vbox(4)
		_pane.add_child(v)
		var t := CourtSys.text_of(w.request)
		v.add_child(_text(Lang.t(t[0], t[1]), WRAP - 16, 14, UI.GOLD))
		v.add_child(_label(Lang.t("world.request.left", [int(w.request["left"])]), 13, UI.DIM))
		if int(w.request.get("reward", 0)) > 0:
			v.add_child(_label(Lang.t("world.request.reward", [int(w.request["reward"])]), 13, UI.DIM))
		if str(w.request["kind"]) != "den":
			var b := UI.button(Lang.t("world.deliver"), func() -> void:
				if CourtSys.deliver(world):
					Sfx.play("achievement")
				show_tab("court"), 160)
			b.disabled = not CourtSys.can_deliver(w)
			v.add_child(b)
	_rule(_pane)
	_pane.add_child(UI.ink(Lang.t("world.log"), 17, true))
	if w.voyage_log.is_empty():
		_note(Lang.t("world.log.empty"))
	var n := w.voyage_log.size()
	for i in range(n - 1, maxi(-1, n - 19), -1):
		var e: Dictionary = w.voyage_log[i]
		_pane.add_child(_text("%s  %s" % [Lang.date(int(e["y"]), int(e["m"])), Lang.t(str(e["key"]), e["args"])], WRAP, 13))
