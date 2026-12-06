class_name MapView
extends Node2D
## Draws a World: terrain and roads as isometric tile layers, farms and bridges flat on
## the ground, and trees, buildings and walkers in one Y-sorted layer. It only reads the
## simulation; all changes arrive through World's signals.

const WALKER_FEET := Vector2(10, 23)
const OVERLAYS := MenuData.OVERLAYS

var world: World
var ground: TileMapLayer
var roads: TileMapLayer
var flats: Node2D
var tint: TileMapLayer
var sorted: Node2D
var nature: TileMapLayer
var marks: TileMapLayer
var ghost: Sprite2D
var status: Node2D
var army: ArmyView
var harbor := preload("res://src/view/harbor_view.gd").new()
var street := preload("res://src/view/street_view.gd").new()
var festival := preload("res://src/view/festival_night.gd").new()
var market_preview := preload("res://src/view/market_preview.gd").new()

## Fraction of a simulation tick that has passed since the last step (for smooth walkers).
var alpha: float = 0.0
var overlay: String = "none"
var selected_walker: Walker

var _bsprites: Dictionary = {}     # building id -> Sprite2D
var _bextra: Dictionary = {}       # building id -> Sprite2D (farm hut)
var _bridges: Dictionary = {}      # tile index -> Sprite2D
var _wsprites: Dictionary = {}     # walker id -> Sprite2D
var _pool: Array[Sprite2D] = []
var _anim: float = 0.0
var _overlay_dirty: bool = false
var _range_cells: Array[Vector2i] = []
var _status_dirty: bool = true
var _select: Rect2i = Rect2i()     # footprint of the selected building (zero size = none)
var _hover_point := Vector2.INF
var _hover_building: Building


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground = _layer(Assets.ground_tiles)
	add_child(ground)
	roads = _layer(Assets.ground_tiles)
	add_child(roads)
	flats = Node2D.new()
	add_child(flats)
	tint = _layer(Assets.mark_tiles)
	add_child(tint)
	sorted = Node2D.new()
	sorted.y_sort_enabled = true
	add_child(sorted)
	nature = _layer(Assets.nature_tiles)
	nature.y_sort_enabled = true
	sorted.add_child(nature)
	# The lantern wash sits behind all targeting, coverage, ghost and status art.
	add_child(festival)
	add_child(street)
	add_child(market_preview)
	marks = _layer(Assets.mark_tiles)
	add_child(marks)
	ghost = Sprite2D.new()
	ghost.centered = false
	ghost.visible = false
	add_child(ghost)
	status = StatusMarks.new()
	(status as StatusMarks).view = self
	add_child(status)
	army = ArmyView.new()
	add_child(army)


func _layer(ts: TileSet) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.tile_set = ts
	# Cell (0, 0) is centred on (32, 16) in the layer; shift so its top corner is the origin.
	l.position = Vector2(-Iso.HW, 0)
	return l


# =======================================================================================
# Binding to a world
# =======================================================================================

func bind(w: World) -> void:
	world = w
	w.tile_changed.connect(_on_tile_changed)
	w.building_added.connect(_on_building_added)
	w.building_removed.connect(_on_building_removed)
	w.building_changed.connect(_on_building_changed)
	w.walker_removed.connect(_on_walker_removed)
	w.day_passed.connect(_on_day)
	w.trade_changed.connect(_refresh_berths)
	w.trade_changed.connect(street.invalidate)
	w.notice.connect(street.on_notice)
	festival.bind(w)
	army.bind(self)
	_season_setup()
	rebuild()


func rebuild() -> void:
	harbor.dirty = true
	street.reset(world)
	ground.clear()
	roads.clear()
	nature.clear()
	tint.clear()
	marks.clear()
	market_preview.hide()
	for id in _bsprites:
		(_bsprites[id] as Node).queue_free()
	_bsprites.clear()
	for id in _bextra:
		(_bextra[id] as Node).queue_free()
	_bextra.clear()
	for k in _bridges:
		(_bridges[k] as Node).queue_free()
	_bridges.clear()
	for id in _wsprites:
		(_wsprites[id] as Node).queue_free()
	_wsprites.clear()
	army.reset()
	for y in world.h:
		for x in world.w:
			_paint_tile(x, y)
	for b: Building in world.buildings.values():
		_on_building_added(b)
	_overlay_dirty = true


# =======================================================================================
# Terrain
# =======================================================================================

func _hash(x: int, y: int) -> int:
	var n := x * 73856093 ^ y * 19349663
	n = (n ^ (n >> 13)) * 1274126177
	return absi(n ^ (n >> 16))


func _mask(x: int, y: int, test: Callable) -> int:
	var m := 0
	for i in 4:
		var d := AtlasLayout.DIRS[i]
		if world.inb(x + d.x, y + d.y) and test.call(world.terrain[(y + d.y) * world.w + x + d.x]):
			m |= 1 << i
	return m


func _paint_tile(x: int, y: int) -> void:
	if not world.inb(x, y):
		return
	var L := AtlasLayout
	var i := y * world.w + x
	var t := world.terrain[i]
	var cell := Vector2i(x, y)
	var hsh := _hash(x, y)
	var atlas: Vector2i
	match t:
		Terrain.SHALLOW:
			atlas = L.water_cell(0, _mask(x, y, func(n: int) -> bool: return Terrain.is_land(n)))
		Terrain.DEEP:
			atlas = L.water_cell(1, _mask(x, y, func(n: int) -> bool: return n == Terrain.SHALLOW or Terrain.is_land(n)))
		Terrain.RIVER:
			atlas = L.water_cell(2, _mask(x, y, func(n: int) -> bool: return Terrain.is_land(n)))
		Terrain.SAND:
			atlas = L.sand_cell(hsh % L.SAND_VARIANTS)
		Terrain.ROCK:
			atlas = L.rock_cell(hsh % L.ROCK_VARIANTS)
		_:
			var tier := clampi(world.fert[i], 0, L.GRASS_TIERS - 1)
			var m := _mask(x, y, func(n: int) -> bool: return n == Terrain.SAND or Terrain.is_water(n))
			atlas = L.grass_mask_cell(tier, m) if m != 0 else L.grass_variant_cell(tier, hsh % L.GRASS_VARIANTS)
	ground.set_cell(cell, Assets.SRC_TERRAIN, atlas)

	# Road or bridge.
	var r := world.road[i]
	if r == Terrain.ROAD_DIRT or r == Terrain.ROAD_PAVED:
		var m := 0
		for k in 4:
			var d := L.DIRS[k]
			if world.road_at(x + d.x, y + d.y) != 0:
				m |= 1 << k
		roads.set_cell(cell, Assets.SRC_ROADS, L.road_cell(0 if r == Terrain.ROAD_DIRT else 1, m))
	else:
		roads.erase_cell(cell)
	if r == Terrain.ROAD_BRIDGE:
		var along_x := world.road_at(x - 1, y) != 0 or world.road_at(x + 1, y) != 0
		var along_y := world.road_at(x, y - 1) != 0 or world.road_at(x, y + 1) != 0
		var sp_name := "bridge_0" if along_x or not along_y else "bridge_1"
		var sp: Sprite2D = _bridges.get(i)
		if sp == null:
			sp = Sprite2D.new()
			sp.centered = false
			flats.add_child(sp)
			_bridges[i] = sp
		sp.texture = Assets.sprite(sp_name)
		sp.position = Iso.top(x, y)
		sp.offset = -Assets.anchor(sp_name)
	elif _bridges.has(i):
		(_bridges[i] as Node).queue_free()
		_bridges.erase(i)

	# Tree or peak.
	var v := world.nat[i]
	if t == Terrain.FOREST and v >= 1:
		nature.set_cell(cell, 0, L.nature_cell(L.NATURE_FOREST_BASE + clampi(v - 1, 0, 9)))
	elif t == Terrain.ROCK and v >= 1:
		nature.set_cell(cell, 0, L.nature_cell(L.NATURE_ROCK_BASE + clampi(v - 1, 0, 5)))
	else:
		nature.erase_cell(cell)


func _on_tile_changed(x: int, y: int) -> void:
	if Terrain.is_water(world.terrain_at(x,y)):
		harbor.dirty = true
	_paint_tile(x, y)
	_overlay_dirty = true


# =======================================================================================
# Buildings
# =======================================================================================

func sprite_name(b: Building) -> String:
	var d := b.def
	if d.is_house():
		var tr := HousingDB.tier(b.tier)
		return "%s_%d" % [tr["sprite"], b.variant % int(tr["variants"])]
	if d.farm != "":
		return "%s_%d" % [d.sprite, clampi(b.stage, 0, 3)]
	if d.effect == "wall" or d.effect == "tower":
		return "%s_%d" % [d.sprite, _wall_shape(b.x, b.y)] if d.effect == "wall" else d.sprite + "_0"
	if d.effect == "gate":
		return "gate_%d" % gate_shape(b.x, b.y)
	if d.effect == "canal":
		return "canal_%d" % _canal_shape(b.x, b.y)
	return "%s_%d" % [d.sprite, b.variant % maxi(1, d.variants)]


func _carries_water(x: int, y: int) -> bool:
	if not world.inb(x, y):
		return false
	if world.terrain[y * world.w + x] == Terrain.RIVER:
		return true
	var o := world.building_at(x, y)
	return o != null and (o.def.effect == "canal" or o.def_id == "reservoir")


## 0 = channel along x, 1 = along y, 2 = junction or bend.
func _canal_shape(x: int, y: int) -> int:
	var along_x := _carries_water(x - 1, y) or _carries_water(x + 1, y)
	var along_y := _carries_water(x, y - 1) or _carries_water(x, y + 1)
	if along_x and along_y:
		return 2
	return 1 if along_y else 0


func _defence_at(x: int, y: int) -> bool:
	var o := world.building_at(x, y)
	return o != null and o.def.is_defence()


## 0 = wall along x, 1 = along y, 2 = corner or junction.
func _wall_shape(x: int, y: int) -> int:
	var along_x := _defence_at(x - 1, y) or _defence_at(x + 1, y)
	var along_y := _defence_at(x, y - 1) or _defence_at(x, y + 1)
	if along_x and along_y:
		return 2
	return 1 if along_y else 0


## 0 = the road runs along x through the gate, 1 = along y.
func gate_shape(x: int, y: int) -> int:
	if world.road_at(x - 1, y) != 0 or world.road_at(x + 1, y) != 0:
		return 0
	if world.road_at(x, y - 1) != 0 or world.road_at(x, y + 1) != 0:
		return 1
	return 1 if _defence_at(x - 1, y) or _defence_at(x + 1, y) else 0


func _linked_shape(b: Building) -> bool:
	return b.def.effect == "canal" or b.def_id == "reservoir" or b.def.is_defence()


func _refresh_canals_near(b: Building) -> void:
	var n := b.def.size
	for j in range(b.y - 1, b.y + n + 1):
		for i in range(b.x - 1, b.x + n + 1):
			var o := world.building_at(i, j)
			if o != null and o != b and (o.def.effect == "canal" or o.def.is_defence()):
				_refresh_building(o)


func _place_sprite(sp: Sprite2D, sp_name: String, x: int, y: int, n: int, flat: bool) -> void:
	sp.texture = Assets.sprite(sp_name)
	var anchor := Assets.anchor(sp_name)
	if flat:
		sp.position = Iso.top(x, y)
		sp.offset = -anchor
	else:
		# Sorted by the centre of the footprint.
		sp.position = Iso.ground(x + n * 0.5, y + n * 0.5)
		sp.offset = -anchor - Vector2(0, n * Iso.HH)


func _on_building_added(b: Building) -> void:
	_hover_point = Vector2.INF
	street.register(b,sorted)
	var sp := Sprite2D.new()
	sp.centered = false
	if b.def.flat:
		flats.add_child(sp)
	else:
		sorted.add_child(sp)
	_bsprites[b.id] = sp
	if not b.def.flat:
		sp.self_modulate = _cast
	if b.def.farm != "" and b.def.flat and Assets.has_sprite("farmhut_0"):
		var hut := Sprite2D.new()
		hut.centered = false
		sorted.add_child(hut)
		_place_sprite(hut, "farmhut_0", b.x, b.y, 1, false)
		_bextra[b.id] = hut
	_refresh_building(b)
	if b.def.place == "pier" or b.def_id == "fishery":
		harbor.dirty = true
	if _linked_shape(b):
		_refresh_canals_near(b)
	_overlay_dirty = true
	_status_dirty = true


func _refresh_building(b: Building) -> void:
	var sp: Sprite2D = _bsprites.get(b.id)
	if sp == null:
		return
	_place_sprite(sp, sprite_name(b), b.x, b.y, b.def.size, b.def.flat)
	if b.paused:
		sp.modulate = Color(0.72, 0.72, 0.78)
	elif b.def.effect == "canal" and b.stage == 0:
		# A canal that reaches no water lies dry.
		sp.modulate = Color(0.86, 0.74, 0.56)
	else:
		sp.modulate = Color.WHITE


func _on_building_changed(b: Building) -> void:
	_hover_point = Vector2.INF
	street.changed(b)
	if b.def_id in ["dock","fishery"]:
		harbor.dirty = true
	_refresh_building(b)
	_status_dirty = true


func _on_building_removed(b: Building) -> void:
	_hover_point = Vector2.INF
	_hover_building = null
	street.remove(b)
	if _bsprites.has(b.id):
		(_bsprites[b.id] as Node).queue_free()
		_bsprites.erase(b.id)
	if _bextra.has(b.id):
		(_bextra[b.id] as Node).queue_free()
		_bextra.erase(b.id)
	if b.def.place == "pier" or b.def_id == "fishery":
		harbor.dirty = true
	if _linked_shape(b):
		_refresh_canals_near(b)
	_overlay_dirty = true
	_status_dirty = true


func _refresh_berths() -> void:
	harbor.day(world)


func _on_day() -> void:
	_refresh_berths()
	if overlay != "none":
		_overlay_dirty = true
	_status_dirty = true


## Top-most building whose silhouette covers the map-view point, else the one on the tile.
func building_at_point(p: Vector2) -> Building:
	var best: Building = null
	var best_y := -INF
	var t := Iso.to_tile(p)
	for j in range(t.y - 1, t.y + 7):
		for i in range(t.x - 1, t.x + 7):
			var b := world.building_at(i, j)
			if b == null or b.def.flat or not _bsprites.has(b.id):
				continue
			var sp: Sprite2D = _bsprites[b.id]
			if sp.position.y <= best_y:
				continue
			if Assets.sprite_hit(sprite_name(b), p - sp.position - sp.offset):
				best = b
				best_y = sp.position.y
	if best != null:
		return best
	return world.building_at(t.x, t.y)


# =======================================================================================
# Walkers
# =======================================================================================

func _walker_sprite(wk: Walker) -> Sprite2D:
	var sp: Sprite2D = _wsprites.get(wk.id)
	if sp != null:
		return sp
	if _pool.is_empty():
		sp = Sprite2D.new()
		sp.centered = false
		sp.texture = Assets.walkers_tex
		sp.region_enabled = true
		sp.offset = -WALKER_FEET
		sorted.add_child(sp)
	else:
		sp = _pool.pop_back()
		sp.visible = true
	_wsprites[wk.id] = sp
	return sp


func _on_walker_removed(wk: Walker) -> void:
	var sp: Sprite2D = _wsprites.get(wk.id)
	if sp != null:
		sp.visible = false
		_pool.append(sp)
		_wsprites.erase(wk.id)


## Map-view position of a walker's feet, extrapolated inside the current tick.
func walker_pos(wk: Walker) -> Vector2:
	var p := clampf(wk.prog + wk.speed * alpha, 0.0, 1.0)
	return Iso.ground(lerpf(wk.x, wk.nx, p) + 0.5, lerpf(wk.y, wk.ny, p) + 0.5)


func walker_at_point(p: Vector2) -> Walker:
	var best: Walker = null
	var best_d := 14.0
	for wk in world.walkers:
		if wk.dead:
			continue
		var d := (walker_pos(wk) - Vector2(0, 9)).distance_to(p)
		if d < best_d:
			best_d = d
			best = wk
	return best


func _process(delta: float) -> void:
	if world == null:
		return
	_anim += delta
	_season_step(delta)
	var game := get_parent() as Game
	var inspecting := overlay != "none" or (game != null and (game.modal or game.tools.mode != BuildTools.Mode.SELECT))
	festival.advance(delta,inspecting)
	if market_preview.visible and market_preview.version != world.road_version:
		market_preview.show_at(world,market_preview.origin)
	street.celebrate(festival.active,festival.elapsed)
	harbor.animate(world,sorted,alpha,_cast)
	street.animate(world, sorted, alpha, _cast, overlay == "none")
	_street_focus()
	for wk in world.walkers:
		if wk.dead:
			continue
		var sp := _walker_sprite(wk)
		sp.position = walker_pos(wk)
		var moving := wk.nx != wk.x or wk.ny != wk.y
		var frame := (int(_anim * 7.0) + wk.id) % AtlasLayout.WALKER_FRAMES if moving else 0
		sp.region_rect = Assets.walker_region(AtlasLayout.outfit_row(wk.role,wk.seed), wk.dir(), frame)
	if _overlay_dirty:
		_overlay_dirty = false
		_paint_overlay()
	if _status_dirty or selected_walker != null:
		_status_dirty = false
		status.queue_redraw()


# =======================================================================================
# Overlays, ranges and cursors
# =======================================================================================

## Use the same roof hit test as a click, including when the camera moves under the pointer.
func _street_focus() -> void:
	var game := get_parent() as Game
	if overlay != "none" or (game != null and (game.modal or game.tools == null or game.tools.mode != BuildTools.Mode.SELECT)):
		street.focus(world, null)
		return
	var b: Building
	if not world.districts.is_empty() and get_viewport().gui_get_hovered_control() == null:
		var p := get_local_mouse_position()
		if p != _hover_point:
			_hover_point = p
			_hover_building = building_at_point(p)
		b = _hover_building
	if not street.has_district(world,b) and _select.size.x > 0:
		b = world.building_at(_select.position.x,_select.position.y)
	street.focus(world,b)

func set_overlay(id: String) -> void:
	overlay = id
	_overlay_dirty = true


## Highlights the tiles within `r` of a footprint (wells, land-value effects).
func show_range(x: int, y: int, n: int, r: int) -> void:
	_range_cells.clear()
	if r > 0:
		for j in range(y - r, y + n + r):
			for i in range(x - r, x + n + r):
				if world.inb(i, j):
					_range_cells.append(Vector2i(i, j))
	_overlay_dirty = true


func clear_range() -> void:
	if not _range_cells.is_empty():
		_range_cells.clear()
		_overlay_dirty = true


var _problem_homes := {}

func _paint_overlay() -> void:
	tint.clear()
	_problem_homes.clear()
	if overlay.begins_with("need_"):
		var survey := preload("res://src/sim/local_voice.gd").scan(world)
		for id in survey.get(overlay.trim_prefix("need_"), []):
			_problem_homes[id] = true
	var white := Assets.MARK_WHITE
	if overlay != "none":
		for y in world.h:
			for x in world.w:
				var alt := _overlay_alt(x, y)
				if alt > 0:
					tint.set_cell(Vector2i(x, y), 0, white, alt)
	for c in _range_cells:
		if tint.get_cell_source_id(c) < 0:
			tint.set_cell(c, 0, white, 8)
	_fade_buildings()


## While an overlay is shown the buildings turn see-through so the colours on the ground
## can be read; the buildings an overlay is about (its service, its polluters) stay solid.
func _fade_buildings() -> void:
	var on := overlay != "none"
	# The land is dimmed a little so the overlay colours stand out against the grass.
	var land := Color(0.6, 0.62, 0.68) if on else Color.WHITE
	ground.modulate = land
	roads.modulate = land
	flats.modulate = land
	nature.modulate = land
	for id in _bsprites:
		var alpha_now := 1.0
		if on:
			var b: Building = world.buildings.get(id)
			if b != null and not b.def.flat and not _overlay_source(b):
				alpha_now = 0.4
		(_bsprites[id] as Sprite2D).self_modulate.a = alpha_now
		if _bextra.has(id):
			(_bextra[id] as Sprite2D).self_modulate.a = alpha_now


func _overlay_source(b: Building) -> bool:
	var d := b.def
	match overlay:
		"water":
			return d.radius_service == "water"
		"food":
			return d.service == "food"
		"edu", "health", "religion", "safety", "fire":
			return d.service == overlay
		"pol":
			return d.pollute > 0
		"des":
			return d.des >= 3 and not d.is_house()
	return false


func _overlay_alt(x: int, y: int) -> int:
	if overlay.begins_with("need_"):
		var home := world.building_at(x,y)
		return 6 if home != null and _problem_homes.has(home.id) else 0
	var i := y * world.w + x
	var t := world.terrain[i]
	match overlay:
		"water":
			if not Terrain.is_land(t):
				return 0
			var b := world.building_at(x, y)
			if world.water_cov[i] > 0:
				return 1
			return 6 if b != null and b.def.is_house() and not HousingSys.watered(world, b) else 0
		"des":
			if not Terrain.is_land(t):
				return 0
			var v := world.des[i]
			if v >= 6:
				return 2
			if v >= 2:
				return 3
			if v <= -4:
				return 6
			if v <= -1:
				return 5
			return 0
		"fert":
			if t != Terrain.GRASS:
				return 0
			return [5, 4, 2][clampi(world.fert[i], 0, 2)]
		"road":
			var b := world.building_at(x, y)
			if b == null or not b.def.needs_road:
				return 0
			if not b.has_road:
				return 6
			return 2 if world.linked_to_entry(b.access) else 4
		"food":
			var b := world.building_at(x, y)
			if b == null or not b.def.is_house() or b.pop <= 0:
				return 0
			var months := float(b.stored_food()) / maxf(1.0, b.pop * Balance.FOOD_PER_PERSON_MONTH)
			if months >= 1.5:
				return 2
			if months >= 0.5:
				return 4
			return 6
		"edu", "health", "religion", "safety":
			# Houses by how long the service will last; its buildings in blue.
			var b := world.building_at(x, y)
			if b == null:
				return 0
			if b.def.service == overlay:
				return 1
			if not b.def.is_house() or b.pop <= 0:
				return 0
			var days := int(b.svc.get(overlay, 0))
			if days <= 0:
				return 6
			return 2 if days > Balance.SERVICE_DAYS / 3 else 4
		"fire":
			var b := world.building_at(x, y)
			if b == null:
				return 0
			if b.def.service == "fire":
				return 1
			if HazardSys.fire_rate(b) <= 0.0 or b.def.unique:
				return 0
			if b.fire_risk >= Balance.FIRE_WARN_RISK:
				return 6
			if b.fire_risk >= 30.0:
				return 5
			return 4 if b.fire_risk >= 12.0 else 2
		"pol":
			var p := world.pol[i]
			if p <= 0:
				return 0
			if p >= 5:
				return 6
			return 5 if p >= 3 else 4
		"labor":
			# Workplaces by how many of their posts are filled.
			var b := world.building_at(x, y)
			if b == null or b.def.workers <= 0:
				return 0
			if b.paused or not b.has_road:
				return 9
			var ratio := b.staff_ratio()
			if ratio >= 1.0:
				return 2
			return 4 if ratio >= 0.5 else 6
		"growth":
			# Houses that can still grow (green), are settled (yellow) or are slipping (red).
			var b := world.building_at(x, y)
			if b == null or not b.def.is_house() or b.pop <= 0:
				return 0
			if b.devolve_days > 0:
				return 6
			if b.tier >= HousingDB.MAX_TIER:
				return 1
			return 2 if b.missing.is_empty() else (4 if b.missing.size() <= 2 else 5)
	return 0


func clear_marks() -> void:
	marks.clear()
	market_preview.hide()
	ghost.visible = false
	if _select.size.x != 0:
		_select = Rect2i()
		_status_dirty = true


func mark(cell: Vector2i, ok: bool) -> void:
	marks.set_cell(cell, 0, Assets.MARK_VALID if ok else Assets.MARK_INVALID)


## Outlines the footprint of the selected building (drawn above it, so it stays visible).
func mark_select(x: int, y: int, n: int) -> void:
	_select = Rect2i(x, y, n, n)
	_status_dirty = true


func show_ghost(sp_name: String, x: int, y: int, ok: bool) -> void:
	if not Assets.has_sprite(sp_name):
		ghost.visible = false
		return
	ghost.texture = Assets.sprite(sp_name)
	ghost.position = Iso.top(x, y)
	ghost.offset = -Assets.anchor(sp_name)
	ghost.modulate = Color(0.85, 1.0, 0.85, 0.72) if ok else Color(1.0, 0.5, 0.45, 0.6)
	ghost.visible = true


## Small warning pips above buildings that cannot work.
class StatusMarks:
	extends Node2D
	var view: MapView

	# Mark the actual routes in the household ledger, never a line across water.
	func _house_routes(home: Building) -> void:
		if home == null or not home.def.is_house() or not home.has_road: return
		var shopping := int(home.ledger.get("last_shop", -1))
		var targets := home.ledger.get("jobs",{}).keys() as Array
		if shopping >= 0: targets.append(str(shopping))
		for id in targets:
			var target := view.world.buildings.get(int(id)) as Building
			if target == null or target.paused or not target.has_road: continue
			var path := view.world.road_path(home.access,target.access)
			if path.is_empty() or path.size() > EconomySys.COMMUTE_LIMIT+1: continue
			var tint := Color("72e7cc") if target.id == shopping else Color("f4cb75")
			for i in path.size():
				var p := Iso.centre(path[i].x,path[i].y)
				var side := 3 if i == path.size()-1 else 2
				draw_rect(Rect2(p-Vector2.ONE*(side+1),Vector2.ONE*(side+1)*2),Color("143132"))
				draw_rect(Rect2(p-Vector2.ONE*side,Vector2.ONE*side*2),tint)

	func _draw() -> void:
		if view == null or view.world == null:
			return
		var sel := view._select
		if sel.size.x > 0:
			_house_routes(view.world.building_at(sel.position.x,sel.position.y))
			var ring := PackedVector2Array([
				Iso.top(sel.position.x, sel.position.y), Iso.top(sel.end.x, sel.position.y),
				Iso.top(sel.end.x, sel.end.y), Iso.top(sel.position.x, sel.end.y),
				Iso.top(sel.position.x, sel.position.y)])
			draw_polyline(ring, Color(0.1, 0.08, 0.06, 0.85), 4.0)
			draw_polyline(ring, Color(1.0, 0.86, 0.4), 2.0)
		for b: Building in view.world.buildings.values():
			var d := b.def
			var col := Color(0, 0, 0, 0)
			if d.needs_road and not b.has_road:
				col = Color(0.95, 0.3, 0.25)
			elif b.paused:
				col = Color(0.6, 0.6, 0.66)
			elif b.closed:
				col = Color(0.75, 0.5, 0.9)
			elif b.fire_risk >= Balance.FIRE_WARN_RISK:
				col = Color(1.0, 0.5, 0.15)
			elif d.workers > 0 and b.staff == 0 and not d.is_house():
				col = Color(1.0, 0.8, 0.25)
			if col.a == 0.0:
				continue
			var n := d.size
			var head := 12.0 if d.flat else 26.0 + n * 12.0
			var p := Iso.ground(b.x + n * 0.5, b.y + n * 0.5) - Vector2(0, head)
			draw_rect(Rect2(p + Vector2(-4, -9), Vector2(8, 13)), Color(0.1, 0.08, 0.08, 0.9))
			draw_rect(Rect2(p + Vector2(-3, -8), Vector2(6, 11)), col)
			draw_rect(Rect2(p + Vector2(-1, -6), Vector2(2, 5)), Color(0.12, 0.08, 0.06))
			draw_rect(Rect2(p + Vector2(-1, 0), Vector2(2, 2)), Color(0.12, 0.08, 0.06))
		# Marker over the selected person.
		var wk := view.selected_walker
		if wk != null and not wk.dead:
			var p := view.walker_pos(wk) - Vector2(0, 27)
			var pts := PackedVector2Array([p + Vector2(-4, -6), p + Vector2(4, -6), p])
			draw_colored_polygon(pts, Color(0.1, 0.08, 0.06))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, -5), p + Vector2(2.5, -5), p + Vector2(0, -1.5)]), Color(0.95, 0.8, 0.4))


# =======================================================================================
# Seasons
# =======================================================================================

const SEASON_SHADER := "shader_type canvas_item;
uniform float snow = 0.0;
uniform vec3 tint = vec3(1.0);
void fragment() {
	vec4 c = COLOR;
	float land = step(c.b + 0.03, max(c.r, c.g));
	float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	vec3 white = vec3(0.90, 0.93, 0.97) * (0.74 + lum * 0.45);
	c.rgb = mix(c.rgb * tint, white, snow * land * 0.86);
	COLOR = c;
}"

## Colour cast of the land for each month (index 0 = January).
const MONTH_TINT: Array[Color] = [
	Color(0.93, 0.96, 1.02), Color(0.94, 0.97, 1.02), Color(1.0, 1.0, 0.98), Color(1.0, 1.01, 0.98),
	Color(0.99, 1.02, 0.97), Color(0.97, 1.02, 0.95), Color(0.96, 1.02, 0.94), Color(0.98, 1.02, 0.94),
	Color(1.03, 1.0, 0.9), Color(1.08, 0.97, 0.8), Color(1.06, 0.95, 0.82), Color(0.97, 0.96, 0.96),
]
const MONTH_SNOW: Array[float] = [1.0, 0.75, 0.1, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.55]

var _season_mat: ShaderMaterial
var _tint_now: Color = Color.WHITE
var _snow_now: float = 0.0
var _cast: Color = Color.WHITE
var _cast_applied: Color = Color(-1, -1, -1)


func _season_setup() -> void:
	var sh := Shader.new()
	sh.code = SEASON_SHADER
	_season_mat = ShaderMaterial.new()
	_season_mat.shader = sh
	ground.material = _season_mat
	roads.material = _season_mat
	nature.material = _season_mat
	_season_step(100.0)


## Eases the land toward the look of the current month and weather.
func _season_step(delta: float) -> void:
	if world == null or _season_mat == null:
		return
	var m := clampi(world.month - 1, 0, 11)
	# Blend toward next month as the days pass.
	var f := clampf(float(world.day - 1) / float(Balance.DAYS_PER_MONTH), 0.0, 1.0)
	var tint_to: Color = MONTH_TINT[m].lerp(MONTH_TINT[(m + 1) % 12], f)
	var snow_to: float = lerpf(MONTH_SNOW[m], MONTH_SNOW[(m + 1) % 12], f)
	match world.weather:
		"rain":
			tint_to = tint_to * Color(0.9, 0.92, 0.96)
		"storm":
			tint_to = tint_to * Color(0.8, 0.83, 0.9)
		"snow":
			snow_to = minf(1.0, snow_to + 0.35)
	if world.effects.has("drought"):
		tint_to = tint_to * Color(1.06, 0.98, 0.82)
	var k := clampf(delta * 0.8, 0.0, 1.0)
	_tint_now = _tint_now.lerp(tint_to, k)
	_snow_now = lerpf(_snow_now, snow_to, k)
	_season_mat.set_shader_parameter("tint", Vector3(_tint_now.r, _tint_now.g, _tint_now.b))
	_season_mat.set_shader_parameter("snow", _snow_now)
	if overlay != "none":
		return
	# Buildings only take the colour cast.
	_cast = _tint_now.lerp(Color(0.9, 0.93, 1.0), _snow_now * 0.35)
	if absf(_cast.r - _cast_applied.r) + absf(_cast.g - _cast_applied.g) + absf(_cast.b - _cast_applied.b) < 0.006:
		return
	_cast_applied = _cast
	var cast := _cast
	flats.modulate = cast.lerp(Color(0.93, 0.95, 0.98), _snow_now * 0.6)
	for id in _bsprites:
		var sp: Sprite2D = _bsprites[id]
		if sp.get_parent() == sorted:
			sp.self_modulate = Color(cast.r, cast.g, cast.b, sp.self_modulate.a)
