class_name ArmyView
extends Node2D
## Soldiers on the map: every company as a small formation of figures, strength bars over
## them, and the flashes of a fight (arrows, powder smoke, dust, flames).

const COLS := 4
const GAP := 0.25                  # tiles between men in a formation
const CITY_COLOR := Color(0.35, 0.75, 0.95)
const FOE_COLOR := Color(0.95, 0.3, 0.25)
const MAX_FX := 90
const CompanyFlag := preload("res://src/view/company_flag.gd")
var _flags: Array[Texture2D] = []

var view: MapView
var selected: Squad

var _men: Dictionary = {}          # squad id -> Array of Sprite2D
var _pool: Array[Sprite2D] = []
var _fx: Array[Dictionary] = []
var _anim: float = 0.0
var _ping: Vector2 = Vector2.ZERO
var _ping_left: float = 0.0


func bind(v: MapView) -> void:
	view = v
	_flags.clear()
	for frame in 4:
		_flags.append(ImageTexture.create_from_image(CompanyFlag.make(v.world.setting_id,frame)))
	v.world.squad_removed.connect(_on_removed)
	v.world.fx.connect(_on_fx)


func reset() -> void:
	for id in _men:
		for sp: Sprite2D in _men[id]:
			sp.queue_free()
	_men.clear()
	for sp in _pool:
		sp.queue_free()
	_pool.clear()
	_fx.clear()
	selected = null


# =======================================================================================
# Positions
# =======================================================================================

## Where the company is right now, in tiles, smoothed inside the running tick.
func squad_tile(s: Squad) -> Vector2:
	var p := Vector2(s.x, s.y)
	if s.moving():
		var to := Vector2(s.path[s.pi]) - p
		var d := to.length()
		if d > 0.001:
			p += to / d * minf(d, float(s.unit()["speed"]) * view.alpha)
	return p


func squad_pos(s: Squad) -> Vector2:
	var t := squad_tile(s)
	return Iso.ground(t.x + 0.5, t.y + 0.5)


func _slot(s: Squad, i: int) -> Vector2:
	var cols := mini(COLS, maxi(1, s.n))
	var lat := (float(i % cols) - (cols - 1) * 0.5) * GAP
	var dep := -float(i / cols) * GAP + 0.12
	var h := (s.seed + i * 7919) % 97
	lat += (float(h % 7) - 3.0) * 0.012
	dep += (float(h / 7 % 7) - 3.0) * 0.012
	match s.face:
		0:
			return Vector2(dep, lat)
		1:
			return Vector2(-lat, dep)
		2:
			return Vector2(-dep, -lat)
	return Vector2(lat, -dep)


func squad_at_point(p: Vector2) -> Squad:
	var best: Squad = null
	var best_d := 20.0
	for s in view.world.squads:
		if s.dead:
			continue
		var d := (squad_pos(s) - Vector2(0, 8)).distance_to(p)
		if d < best_d:
			best_d = d
			best = s
	return best


func ping(tile: Vector2i) -> void:
	_ping = Iso.ground(tile.x + 0.5, tile.y + 0.5)
	_ping_left = 0.8


# =======================================================================================
# Sprites
# =======================================================================================

func _sprite() -> Sprite2D:
	if not _pool.is_empty():
		var old: Sprite2D = _pool.pop_back()
		old.visible = true
		return old
	var sp := Sprite2D.new()
	sp.centered = false
	sp.texture = Assets.walkers_tex
	sp.region_enabled = true
	sp.offset = -MapView.WALKER_FEET
	view.sorted.add_child(sp)
	return sp


func _on_removed(s: Squad) -> void:
	if selected == s:
		selected = null
	if not _men.has(s.id):
		return
	for sp: Sprite2D in _men[s.id]:
		sp.visible = false
		_pool.append(sp)
	_men.erase(s.id)


func _process(delta: float) -> void:
	if view == null or view.world == null:
		return
	_anim += delta
	var w := view.world
	for s in w.squads:
		if s.dead:
			continue
		var list: Array = _men.get(s.id, [])
		while list.size() < s.n:
			list.append(_sprite())
		while list.size() > s.n:
			var sp: Sprite2D = list.pop_back()
			sp.visible = false
			_pool.append(sp)
		_men[s.id] = list
		var base := squad_tile(s)
		var role: int = s.unit()["role"]
		var moving := s.moving()
		var fighting := s.state == Squad.State.FIGHT or s.state == Squad.State.LOOT
		for i in list.size():
			var sp: Sprite2D = list[i]
			var o := _slot(s, i)
			sp.position = Iso.ground(base.x + 0.5 + o.x, base.y + 0.5 + o.y)
			var frame := 0
			if moving:
				frame = (int(_anim * 7.0) + i) % AtlasLayout.WALKER_FRAMES
			elif fighting:
				frame = (int(_anim * 5.0) + i * 3) % 2
				sp.position.y -= 1.0 if (int(_anim * 5.0) + i) % 3 == 0 else 0.0
			sp.region_rect = Assets.walker_region(role, s.face, frame)
	# Effects.
	var k := 0
	while k < _fx.size():
		var e: Dictionary = _fx[k]
		e["t"] = float(e["t"]) + delta
		if float(e["t"]) >= float(e["life"]):
			_fx.remove_at(k)
		else:
			k += 1
	if _ping_left > 0.0:
		_ping_left -= delta
	if not w.squads.is_empty() or not _fx.is_empty() or _ping_left > 0.0 or _was_busy:
		_was_busy = not w.squads.is_empty() or not _fx.is_empty()
		queue_redraw()

var _was_busy: bool = false


# =======================================================================================
# Effects
# =======================================================================================

const LIFE := {"arrow": 0.36, "gun": 0.7, "clash": 0.22, "fall": 0.45, "ram": 0.35, "raze": 1.1, "fire": 2.6}


func _on_fx(kind: String, a: Vector2, b: Vector2) -> void:
	if _fx.size() >= MAX_FX:
		return
	var pa := Iso.ground(a.x + 0.5, a.y + 0.5)
	var pb := Iso.ground(b.x + 0.5, b.y + 0.5)
	_fx.append({"kind": kind, "a": pa, "b": pb, "t": 0.0, "life": float(LIFE.get(kind, 0.4)), "seed": _fx.size() * 37 + int(a.x * 13.0 + a.y * 7.0)})


func _puff(at: Vector2, r: float, col: Color) -> void:
	draw_rect(Rect2(at - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), col)
	draw_rect(Rect2(at - Vector2(r * 0.6, r), Vector2(r * 1.2, r * 2.0)), col)


func _draw() -> void:
	if view == null or view.world == null:
		return
	var w := view.world
	# Selection ring and where the company was told to stand.
	if selected != null and not selected.dead:
		var c := squad_pos(selected)
		var ring := PackedVector2Array()
		for i in 17:
			var a := TAU * i / 16.0
			ring.append(c + Vector2(cos(a) * 26.0, sin(a) * 13.0))
		draw_polyline(ring, Color(0.1, 0.08, 0.06, 0.8), 3.0)
		draw_polyline(ring, Color(1.0, 0.86, 0.4), 1.5)
		if selected.side == 0 and selected.post.x >= 0:
			var p := Iso.ground(selected.post.x + 0.5, selected.post.y + 0.5)
			if p.distance_to(c) > 12.0:
				draw_line(c, p, Color(1.0, 0.86, 0.4, 0.45), 1.0)
				draw_rect(Rect2(p - Vector2(1, 14), Vector2(2, 14)), Color(0.2, 0.15, 0.1))
				draw_colored_polygon(PackedVector2Array([p + Vector2(1, -14), p + Vector2(9, -11), p + Vector2(1, -8)]), CITY_COLOR)
	if _ping_left > 0.0:
		var r := 6.0 + (0.8 - _ping_left) * 26.0
		var pr := PackedVector2Array()
		for i in 13:
			var a := TAU * i / 12.0
			pr.append(_ping + Vector2(cos(a) * r, sin(a) * r * 0.5))
		draw_polyline(pr, Color(1.0, 0.9, 0.5, clampf(_ping_left / 0.8, 0.0, 1.0)), 2.0)
	# Strength bars.
	for s in w.squads:
		if s.dead:
			continue
		var p := squad_pos(s) - Vector2(11, 34)
		if s.side == 0:
			draw_texture(_flags[(int(_anim*5.0)+s.id)%4],(p-Vector2(17,8)).round())
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(24, 5)), Color(0.08, 0.06, 0.05, 0.85))
		var col := CITY_COLOR if s.side == 0 else FOE_COLOR
		draw_rect(Rect2(p, Vector2(22.0 * clampf(s.strength(), 0.0, 1.0), 3)), col)
	# Flashes of the fight.
	for e: Dictionary in _fx:
		var t := float(e["t"]) / float(e["life"])
		var a: Vector2 = e["a"]
		var b: Vector2 = e["b"]
		var sd: int = e["seed"]
		match str(e["kind"]):
			"arrow":
				var arc := Vector2(0, -sin(PI * t) * minf(22.0, a.distance_to(b) * 0.18) - 10.0)
				var head := a.lerp(b, t) + arc
				var tail := a.lerp(b, maxf(0.0, t - 0.12)) + Vector2(0, -sin(PI * maxf(0.0, t - 0.12)) * minf(22.0, a.distance_to(b) * 0.18) - 10.0)
				draw_line(tail, head, Color(0.25, 0.18, 0.12), 1.5)
				draw_rect(Rect2(head - Vector2(1, 1), Vector2(2, 2)), Color(0.85, 0.85, 0.8))
			"gun":
				var muzzle := a + Vector2(0, -11) + (b - a).normalized() * 8.0
				if t < 0.15:
					_puff(muzzle, 3.0, Color(1.0, 0.92, 0.5))
					draw_line(muzzle, b + Vector2(0, -9), Color(1.0, 0.95, 0.7, 0.5), 1.0)
				_puff(muzzle + Vector2(0, -t * 9.0), 3.0 + t * 5.0, Color(0.85, 0.85, 0.82, 0.7 * (1.0 - t)))
			"clash":
				var m := a.lerp(b, 0.5) + Vector2(0, -10)
				var r := 2.0 + t * 5.0
				var col := Color(1.0, 0.95, 0.75, 1.0 - t)
				draw_line(m - Vector2(r, r * 0.5), m + Vector2(r, r * 0.5), col, 1.5)
				draw_line(m - Vector2(-r, r * 0.5), m + Vector2(-r, r * 0.5), col, 1.5)
			"fall":
				_puff(a + Vector2((sd % 9) - 4, -6.0 - t * 4.0), 2.0 + t * 3.0, Color(0.75, 0.2, 0.15, 0.8 * (1.0 - t)))
			"ram":
				_puff(b + Vector2((sd % 11) - 5, -6.0 - t * 6.0), 3.0 + t * 4.0, Color(0.72, 0.64, 0.5, 0.75 * (1.0 - t)))
			"raze":
				for i in 5:
					var off := Vector2(((sd + i * 31) % 37) - 18, -((sd + i * 17) % 13) - t * 18.0)
					_puff(a + off, 5.0 + t * 9.0, Color(0.7, 0.62, 0.5, 0.8 * (1.0 - t)))
			"fire":
				for i in 4:
					var ox := float(((sd + i * 29) % 25) - 12)
					var hgt := 8.0 + float((int(_anim * 9.0) + i * 5 + sd) % 7)
					var base := a + Vector2(ox, -4.0)
					var fade := 1.0 - maxf(0.0, t - 0.7) / 0.3
					draw_colored_polygon(PackedVector2Array([base + Vector2(-4, 0), base + Vector2(4, 0), base + Vector2(0, -hgt)]), Color(0.95, 0.4, 0.1, 0.9 * fade))
					draw_colored_polygon(PackedVector2Array([base + Vector2(-2, 0), base + Vector2(2, 0), base + Vector2(0, -hgt * 0.6)]), Color(1.0, 0.85, 0.3, 0.9 * fade))
				_puff(a + Vector2(0, -18.0 - t * 22.0), 5.0 + t * 6.0, Color(0.25, 0.23, 0.22, 0.5 * (1.0 - t)))
