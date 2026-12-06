class_name BuildTools
extends Node
## The player's hand on the map: selecting, laying roads, placing buildings and
## demolishing, each with a live preview of what the click will do and what it costs.

signal tool_changed
## Text for the floating hint beside the cursor ("" hides it).
signal hint(text: String, ok: bool)

enum Mode { SELECT, ROAD, BUILD, DEMOLISH, ORDER }

var game: Game
var mode: int = Mode.SELECT
var road_kind: int = Terrain.ROAD_DIRT
var def: BuildingDef
var hover: Vector2i = Vector2i(-1, -1)
var dragging: bool = false
var drag_from: Vector2i

var _plan: Array[Vector2i] = []
var _plan_cost: int = 0
var _plan_ok: bool = false


func _init(g: Game) -> void:
	game = g


func world() -> World:
	return game.world


# =======================================================================================
# Tool selection
# =======================================================================================

func set_select() -> void:
	mode = Mode.SELECT
	def = null
	dragging = false
	tool_changed.emit()
	refresh()


func set_road(kind: int) -> void:
	mode = Mode.ROAD
	road_kind = kind
	def = null
	dragging = false
	game.clear_selection()
	tool_changed.emit()
	refresh()


func set_build(def_id: String) -> void:
	var d := BuildingDB.get_def(def_id)
	if d == null:
		return
	mode = Mode.BUILD
	def = d
	dragging = false
	game.clear_selection()
	tool_changed.emit()
	refresh()


## The next click tells the selected company where to stand.
func set_order() -> void:
	mode = Mode.ORDER
	def = null
	dragging = false
	tool_changed.emit()
	refresh()


## Single-tile pieces that are laid by dragging (houses, canals, walls, gardens).
func _drags() -> bool:
	return def != null and def.size == 1 and def.place != "road" and def.workers == 0 and def.radius_service == ""


func set_demolish() -> void:
	mode = Mode.DEMOLISH
	def = null
	dragging = false
	game.clear_selection()
	tool_changed.emit()
	refresh()


## Drops the current drag, or else the current tool. Returns true if it did something.
func cancel() -> bool:
	if dragging:
		dragging = false
		refresh()
		return true
	if mode != Mode.SELECT:
		set_select()
		return true
	return false


func undo() -> void:
	if world().undo():
		Sfx.play("undo")
		game.hud.toast(Lang.t("hud.undone"))
	else:
		Sfx.play("error")
	refresh()


# =======================================================================================
# Pointer
# =======================================================================================

## Last pointer position on the window, taken from the input events themselves.
var pointer: Vector2 = Vector2.ZERO


func _mouse_tile() -> Vector2i:
	return Iso.to_tile(game.cam.screen_to_map(pointer))


func _mouse_map() -> Vector2:
	return game.cam.screen_to_map(pointer)


func pointer_moved(at: Vector2) -> void:
	pointer = at
	var t := _mouse_tile()
	if t != hover:
		hover = t
		refresh()


func press(at: Vector2) -> void:
	pointer = at
	hover = _mouse_tile()
	match mode:
		Mode.SELECT:
			var sq: Squad = game.map.army.squad_at_point(_mouse_map())
			if sq != null:
				game.select_squad(sq)
				Sfx.play("select")
				return
			var wk := game.map.walker_at_point(_mouse_map())
			if wk != null:
				game.select_walker(wk)
				Sfx.play("select")
				return
			var ship: int = game.map.harbor.ship_at(_mouse_map())
			if ship >= 0:
				game.select_ship(ship)
				Sfx.play("select")
				return
			var b := game.map.building_at_point(_mouse_map())
			if b != null:
				game.select_building(b)
				Sfx.play("select")
			else:
				game.clear_selection()
		Mode.ORDER:
			game.order_squad(hover)
			set_select()
		Mode.ROAD, Mode.DEMOLISH:
			dragging = true
			drag_from = hover
			refresh()
		Mode.BUILD:
			if _drags():
				dragging = true
				drag_from = hover
				refresh()
			else:
				_commit_build()


func release(at: Vector2) -> void:
	pointer = at
	if not dragging:
		return
	# Make sure the plan matches where the button was actually let go.
	hover = _mouse_tile()
	refresh()
	dragging = false
	match mode:
		Mode.ROAD:
			_commit_road()
		Mode.DEMOLISH:
			_commit_demolish()
		Mode.BUILD:
			_commit_build()
	refresh()


# =======================================================================================
# Plans (what the current gesture would do)
# =======================================================================================

static func l_path(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return Iso.l_path(a, b)


static func rect_tiles(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	return Iso.rect_tiles(a, b)


func _road_tile_ok(t: Vector2i) -> bool:
	var w := world()
	match road_kind:
		Terrain.ROAD_BRIDGE:
			return w.can_bridge(t.x, t.y)
		Terrain.ROAD_PAVED:
			return w.can_road(t.x, t.y) or w.road_at(t.x, t.y) == Terrain.ROAD_DIRT
	return w.can_road(t.x, t.y)


func _road_tile_skip(t: Vector2i) -> bool:
	# Tiles that already carry this road are simply passed over.
	var r := world().road_at(t.x, t.y)
	if road_kind == Terrain.ROAD_PAVED:
		return r == Terrain.ROAD_PAVED or r == Terrain.ROAD_BRIDGE
	return r != 0


func _road_unit_cost() -> int:
	match road_kind:
		Terrain.ROAD_BRIDGE:
			return Balance.BRIDGE_COST
		Terrain.ROAD_PAVED:
			return Balance.PAVED_ROAD_COST
	return Balance.ROAD_COST


func build_origin(t: Vector2i) -> Vector2i:
	var off := (def.size - 1) / 2
	return t - Vector2i(off, off)


func refresh() -> void:
	var map := game.map
	map.clear_marks()
	map.clear_range()
	_plan.clear()
	_plan_cost = 0
	_plan_ok = false
	var w := world()
	match mode:
		Mode.SELECT:
			var b := game.selected_building
			if b != null and w.buildings.has(b.id):
				map.mark_select(b.x, b.y, b.def.size)
				var r := b.def.radius if b.def.radius_service != "" else 0
				if r > 0:
					map.show_range(b.x, b.y, b.def.size, r)
			hint.emit("", true)
		Mode.ROAD:
			var tiles: Array[Vector2i] = [hover]
			if dragging:
				tiles = l_path(drag_from, hover)
			var bad := 0
			for t in tiles:
				if _road_tile_skip(t):
					continue
				if _road_tile_ok(t):
					_plan.append(t)
					map.mark(t, true)
				else:
					bad += 1
					map.mark(t, false)
			_plan_cost = _plan.size() * _road_unit_cost()
			_plan_ok = not _plan.is_empty() and _can_pay_roads(_plan.size())
			var name_key := "tool.road" if road_kind == Terrain.ROAD_DIRT else ("tool.paved" if road_kind == Terrain.ROAD_PAVED else "tool.bridge")
			if _plan.is_empty():
				hint.emit(Lang.t("err.cannot_road") if bad > 0 else Lang.t(name_key), bad == 0)
			elif not _plan_ok:
				hint.emit(Lang.t("err.no_funds"), false)
			else:
				hint.emit(Lang.t("hint.count_cost", [name_key, _plan.size(), _plan_cost]), true)
		Mode.BUILD:
			_refresh_build()
		Mode.ORDER:
			var sq := game.selected_squad
			if sq == null or sq.dead:
				set_select()
				return
			map.mark(hover, w.inb(hover.x, hover.y) and w.building_at(hover.x, hover.y) == null and Terrain.is_land(w.terrain_at(hover.x, hover.y)))
			hint.emit(Lang.t("squad.move.hint"), true)
		Mode.DEMOLISH:
			var tiles: Array[Vector2i] = [hover]
			if dragging:
				tiles = rect_tiles(drag_from, hover)
			var seen := {}
			var n := 0
			for t in tiles:
				if not w.inb(t.x, t.y):
					continue
				var b := w.building_at(t.x, t.y)
				var hit := false
				if b != null:
					hit = not b.def.unique
					if hit and not seen.has(b.id):
						seen[b.id] = true
						n += 1
				elif w.road_at(t.x, t.y) != 0 or w.terrain_at(t.x, t.y) == Terrain.FOREST:
					hit = true
					n += 1
				if hit:
					_plan.append(t)
				map.mark(t, not hit)
			_plan_ok = n > 0
			hint.emit(Lang.t("hint.demolish", [n]) if n > 0 else Lang.t("tool.demolish"), true)


func _can_pay_roads(n: int) -> bool:
	match road_kind:
		Terrain.ROAD_BRIDGE:
			return world().can_afford(n * Balance.BRIDGE_COST, n * Balance.BRIDGE_WOOD)
		Terrain.ROAD_PAVED:
			return world().can_afford(n * Balance.PAVED_ROAD_COST, 0, n * Balance.PAVED_ROAD_STONE)
	return world().can_afford(n * Balance.ROAD_COST)


func _refresh_build() -> void:
	var map := game.map
	var w := world()
	var n := def.size
	if n == 1 and dragging and _drags():
		var err_seen := ""
		for t in (l_path(drag_from, hover) if def.effect == "wall" else rect_tiles(drag_from, hover)):
			var e := w.can_place(def, t.x, t.y)
			if e == "":
				_plan.append(t)
			elif err_seen == "":
				err_seen = e
			map.mark(t, e == "")
		_plan_cost = _plan.size() * w.cost_of(def)
		_plan_ok = not _plan.is_empty() and w.can_afford(_plan_cost, def.wood * _plan.size(), def.stone * _plan.size())
		if _plan.is_empty():
			hint.emit(Lang.t(err_seen if err_seen != "" else def.name_key()), false)
		elif not _plan_ok:
			hint.emit(Lang.t("err.no_funds"), false)
		else:
			hint.emit(Lang.t("hint.count_cost", [def.name_key(), _plan.size(), _plan_cost]), true)
		return
	var o := build_origin(hover)
	var err := w.can_place(def, o.x, o.y)
	var affordable := w.can_afford(w.cost_of(def), def.wood, def.stone)
	var ok := err == "" and affordable
	for j in n:
		for i in n:
			map.mark(o + Vector2i(i, j), ok)
	var sprite := def.sprite + "_0"
	if def.effect == "gate":
		sprite = "gate_%d" % map.gate_shape(o.x, o.y)
	if def.is_house():
		sprite = "lot_0"
	elif def.farm != "":
		sprite = def.sprite + "_2"
	map.show_ghost(sprite, o.x, o.y, ok)
	if def.id == "market" and err == "":
		map.market_preview.show_at(w,o)
	if def.radius_service != "" and def.radius > 0:
		map.show_range(o.x, o.y, n, def.radius)
	if err == "":
		_plan.append(o)
		_plan_cost = w.cost_of(def)
	_plan_ok = ok
	if err != "":
		hint.emit(Lang.t(err), false)
	elif not affordable:
		hint.emit(Lang.t("err.no_funds"), false)
	else:
		var text := Lang.t("hint.cost", [def.name_key(), w.cost_of(def)])
		if def.id == "market":
			text += "\n" + Lang.t("market.preview")
		if def.needs_road and not _would_touch_road(o):
			text += "\n" + Lang.t("hint.no_road_near")
		hint.emit(text, true)


func _would_touch_road(o: Vector2i) -> bool:
	var w := world()
	var reach := 2 if def.is_house() else 1
	var n := def.size
	for j in range(o.y - reach, o.y + n + reach):
		for i in range(o.x - reach, o.x + n + reach):
			if i >= o.x and i < o.x + n and j >= o.y and j < o.y + n:
				continue
			if reach == 1 and (i < o.x or i >= o.x + n) and (j < o.y or j >= o.y + n):
				continue
			if w.road_at(i, j) != 0:
				return true
	return false


# =======================================================================================
# Commit
# =======================================================================================

func _commit_road() -> void:
	if not _plan_ok:
		if not _plan.is_empty() or dragging:
			Sfx.play("error")
		return
	var w := world()
	var laid: Array[Vector2i] = []
	for t in _plan:
		if w.place_road(t.x, t.y, road_kind):
			laid.append(t)
	if laid.is_empty():
		Sfx.play("error")
		return
	w.push_road_undo(laid, laid.size() * _road_unit_cost())
	Sfx.play("road")


func _commit_build() -> void:
	if not _plan_ok or _plan.is_empty():
		Sfx.play("error")
		return
	var w := world()
	var placed := 0
	for t in _plan:
		if w.place(def.id, t.x, t.y) != null:
			placed += 1
	if placed > 0:
		Sfx.play("build")
	else:
		Sfx.play("error")
	refresh()


func _commit_demolish() -> void:
	if not _plan_ok:
		return
	var w := world()
	var n := 0
	for t in _plan:
		if w.demolish(t.x, t.y) != "":
			n += 1
	if n > 0:
		Sfx.play("demolish")
