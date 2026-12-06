class_name WorldMapView
extends Control
## The chart of the seas: coasts drawn like an old map, the ports of the age, pirate
## lairs, and the city's ships under way. Click a port or a lair to pick it.

signal port_clicked(id: String)
signal den_clicked(id: String)

const SEA := Color("#a3b8b0")
const SEA_MARK := Color("#90a8a2")
const SHALLOW := Color("#b9cabd")
const LAND := Color("#e7d9b0")
const LAND_MARK := Color("#d9c896")
const COAST_INK := Color("#6a5637")
const INK := Color("#3a2e1f")
const PAPER := Color("#f3ead2")
const ROUTE := Color("#9c3b2b")
const NATION := {
	"korea": Color("#3f6fb0"), "china": Color("#c8963c"), "japan": Color("#f4f1e8"), "other": Color("#5d9a63"),
}
## Which side of its dot a port's name goes on (default right).
const LABEL_SIDE := {
	"cheonghae": "L", "tamna": "D", "byeokran": "R", "busan": "U", "dengzhou": "U", "yangzhou": "L",
	"mingzhou": "L", "ningbo": "L", "quanzhou": "L", "guangzhou": "U", "hakata": "D", "bonotsu": "D",
	"hyogo": "U", "sakai": "D", "nagasaki": "L", "champa": "L", "hoian": "L",
}

static var _art: Dictionary = {}       # "WxH" -> ImageTexture

var world: World
var selected: String = ""              # port id
var selected_den: String = ""
var focus_dens := false
var _t: float = 0.0
var _tick: float = 0.0
var _occupied: Array[Rect2] = []


func _init(w: World, map_size: Vector2i) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	world = w
	custom_minimum_size = Vector2(map_size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _process(delta: float) -> void:
	_t += delta
	_tick += delta
	if _tick >= 0.1:
		_tick = 0.0
		queue_redraw()


# =======================================================================================
# The chart itself, painted once
# =======================================================================================

static func art(px: Vector2i) -> ImageTexture:
	var key := "%dx%d" % [px.x, px.y]
	if not _art.has(key):
		_art[key] = ImageTexture.create_from_image(render(px))
	return _art[key]


static func render(px: Vector2i) -> Image:
	var img := Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
	img.fill(SEA)
	var rng := RandomNumberGenerator.new()
	rng.seed = 828
	# Little wave strokes.
	for i in px.x * px.y / 420:
		img.fill_rect(Rect2i(rng.randi() % px.x, rng.randi() % px.y, rng.randi_range(3, 7), 1), SEA_MARK)
	var polys: Array[PackedVector2Array] = []
	for poly in PortDB.COAST:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(PortDB.to_map(p.x, p.y) * Vector2(px))
		polys.append(pts)
	# Pale shallows hug every coast, then the land goes on top.
	for pts in polys:
		_stroke(img, pts, SHALLOW, 9)
	for pts in polys:
		_stroke(img, pts, PAPER, 3)
	for pts in polys:
		_fill(img, pts, LAND)
	for i in px.x * px.y / 260:
		var x := rng.randi() % px.x
		var y := rng.randi() % px.y
		if img.get_pixel(x, y).is_equal_approx(LAND):
			img.set_pixel(x, y, LAND_MARK)
	for pts in polys:
		_stroke(img, pts, COAST_INK, 1)
	_rose(img, Vector2(px.x * 0.86, px.y * 0.6), minf(px.x, px.y) * 0.085)
	# Frame.
	for k in [0, 3]:
		var c: Color = INK if k == 0 else COAST_INK
		img.fill_rect(Rect2i(k, k, px.x - k * 2, 1), c)
		img.fill_rect(Rect2i(k, px.y - 1 - k, px.x - k * 2, 1), c)
		img.fill_rect(Rect2i(k, k, 1, px.y - k * 2), c)
		img.fill_rect(Rect2i(px.x - 1 - k, k, 1, px.y - k * 2), c)
	return img


static func _fill(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	var lo := 1e9
	var hi := -1e9
	for p in pts:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var w := img.get_width()
	for y in range(maxi(0, int(floor(lo))), mini(img.get_height() - 1, int(ceil(hi))) + 1):
		var yc := y + 0.5
		var xs: Array[float] = []
		for i in n:
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (a.y <= yc and b.y > yc) or (b.y <= yc and a.y > yc):
				xs.append(a.x + (yc - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var xa := clampi(int(roundf(xs[k])), 0, w)
			var xb := clampi(int(roundf(xs[k + 1])), 0, w)
			if xb > xa:
				img.fill_rect(Rect2i(xa, y, xb - xa, 1), col)


static func _stroke(img: Image, pts: PackedVector2Array, col: Color, thick: int) -> void:
	var n := pts.size()
	var half := thick / 2
	var bounds := Rect2i(0, 0, img.get_width(), img.get_height())
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var steps := maxi(1, int(ceil(a.distance_to(b))))
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			var r := Rect2i(int(p.x) - half, int(p.y) - half, thick, thick).intersection(bounds)
			if r.size.x > 0 and r.size.y > 0:
				img.fill_rect(r, col)


## A small compass rose in the empty ocean.
static func _rose(img: Image, c: Vector2, r: float) -> void:
	var star := PackedVector2Array()
	for i in 16:
		var ang := TAU * i / 16.0 - PI / 2.0
		var len := r if i % 4 == 0 else (r * 0.55 if i % 2 == 0 else r * 0.2)
		star.append(c + Vector2(cos(ang), sin(ang)) * len)
	_fill(img, star, PAPER)
	_stroke(img, star, COAST_INK, 1)
	var ring := PackedVector2Array()
	for i in 40:
		var ang := TAU * i / 40.0
		ring.append(c + Vector2(cos(ang), sin(ang)) * r * 0.62)
	_stroke(img, ring, COAST_INK, 1)


# =======================================================================================
# What moves on it
# =======================================================================================

func at(lonlat: Vector2) -> Vector2:
	return PortDB.to_map(lonlat.x, lonlat.y) * size


func _route(dest: String, col: Color, width: float) -> void:
	var way := PortDB.route(TradeSys.home(world), dest)
	if way.size() < 2:
		return
	for i in range(1, way.size()):
		draw_dashed_line(at(way[i - 1]), at(way[i]), col, width, 6.0)


func _label(pos: Vector2, text: String, side: String, col: Color, font_size: int = 12) -> void:
	var font := get_theme_default_font()
	var sz := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var p := pos + Vector2(8, 4)
	match side:
		"L":
			p = pos + Vector2(-8 - sz.x, 4)
		"U":
			p = pos + Vector2(-sz.x / 2.0, -9)
		"D":
			p = pos + Vector2(-sz.x / 2.0, 17)
	p.x = clampf(p.x, 6.0, size.x - sz.x - 6.0)
	_occupied.append(Rect2(p-Vector2(2,sz.y-2),sz+Vector2(4,4)))
	_occupied.append(Rect2(pos-Vector2(8,8),Vector2(16,16)))
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(PAPER, 0.9))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


## Keep compact merchant drawings clear of ports and labels on short routes.
func _ship_rect(p: Vector2, extent: Vector2) -> Rect2:
	var centre := p-Vector2(extent.x*0.5,extent.y*0.78)
	var bounds := Rect2(Vector2(2,2),size-Vector2(4,4))
	for delta in [Vector2.ZERO,Vector2(28,0),Vector2(-28,0),Vector2(0,36),
			Vector2(0,-24),Vector2(30,30),Vector2(-30,30),Vector2(30,-26),Vector2(-30,-26)]:
		var rect := Rect2((centre+Vector2(delta)).round(),extent)
		if not bounds.encloses(rect):
			continue
		var free := true
		for other in _occupied:
			if rect.intersects(other):
				free = false
				break
		if free:
			_occupied.append(rect)
			if delta != Vector2.ZERO:
				draw_line(p,rect.get_center(),COAST_INK,1.0)
				draw_circle(p,2,INK)
			return rect
	return Rect2((p-extent*0.28).round(),(extent*0.56).round())


func _boat(p: Vector2, war: bool, returning: bool) -> void:
	var key := ("warship_" if war else "ship_") + ("1" if returning else "0")
	var sail := Color("#c0392b") if war else PAPER
	var bob := sin(_t * 2.0 + p.x * 0.1) * 0.8
	var o := p + Vector2(0, bob)
	if Assets.has_sprite(key):
		var vessel := Assets.sprite(key)
		var scale_factor := 31.0 / maxf(vessel.get_width(),vessel.get_height())
		var extent := (vessel.get_size()*scale_factor).round()
		var rect := _ship_rect(p,extent)
		rect.position.y += roundf(bob)
		draw_texture_rect(vessel,rect,false)
		return
	draw_colored_polygon(PackedVector2Array([o + Vector2(-6, 1), o + Vector2(6, 1), o + Vector2(4, 5), o + Vector2(-4, 5)]), INK)
	draw_rect(Rect2(o + Vector2(-3, -7), Vector2(6, 7)), sail)
	draw_rect(Rect2(o + Vector2(-3, -7), Vector2(6, 7)), INK, false, 1.0)


func _draw() -> void:
	if world == null or size.x < 8.0:
		return
	_occupied.clear()
	draw_texture_rect(art(Vector2i(size)), Rect2(Vector2.ZERO, size), false)
	var home := TradeSys.home(world)
	var drawn := {}
	for s in world.ships:
		var dest := str(s["dest"])
		if dest != "" and not drawn.has(dest):
			drawn[dest] = true
			_route(dest, Color(INK, 0.4), 1.0)
	if selected != "" and not focus_dens:
		_route(selected, ROUTE, 2.0)

	# Lairs.
	for id: String in world.dens:
		var p := at(TradeSys.den_pos(id))
		var live := TradeSys.den_active(world, id)
		var col := Color("#b02a1e") if live else Color(INK, 0.35)
		if focus_dens and id == selected_den:
			draw_arc(p, 11.0, 0.0, TAU, 24, ROUTE, 2.0)
		draw_line(p + Vector2(-5, -5), p + Vector2(5, 5), col, 2.5)
		draw_line(p + Vector2(-5, 5), p + Vector2(5, -5), col, 2.5)
		if live:
			_label(p, str(int(float(world.dens[id]["str"]))), "R", col, 11)

	# Ports.
	for port in TradeSys.ports(world):
		var id := str(port["id"])
		var p := at(Vector2(float(port["lon"]), float(port["lat"])))
		var seen := TradeSys.known(world, id)
		if not focus_dens and id == selected:
			draw_arc(p, 10.0, 0.0, TAU, 24, ROUTE, 2.0)
		draw_circle(p, 5.5, INK)
		draw_circle(p, 3.8, NATION.get(str(port["nation"]), PAPER) if seen else Color("#8d8674"))
		_label(p, Lang.t(PortDB.name_key(id)) if seen else "?", str(LABEL_SIDE.get(id, "R")), INK if seen else Color(INK, 0.6))

	# Home.
	var hp := at(PortDB.lonlat(home))
	draw_circle(hp, 8.0, INK)
	draw_circle(hp, 6.0, Color("#e2c069"))
	draw_circle(hp, 2.5, INK)
	_label(hp, Lang.t(PortDB.name_key(home)), str(LABEL_SIDE.get(home, "R")), Color("#7a2c1e"), 13)
	var font := get_theme_default_font()
	var title := Lang.t(PortDB.name_key(home))
	var place := Vector2(22, 39)
	draw_string(font, place, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, INK)
	draw_line(Vector2(22, 49), Vector2(147, 49), COAST_INK, 1.0)
	draw_string(font, Vector2(22, 68), Lang.date(world.year, world.month), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COAST_INK)
	var hint := Lang.t("world.map_key")
	draw_string(font, Vector2(0, size.y - 22), hint, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 18, 13, INK)

	# All members of the single expedition share one position.
	var fleet_drawn := false
	for s in world.ships:
		var state := str(s["state"])
		if state == "out" or state == "back" or state == "port" or state == "fleet":
			if state == "fleet":
				if fleet_drawn:
					continue
				fleet_drawn = true
			var returning: bool = state == "back" or (state == "fleet" and world.fleet.get("state","") == "back")
			_boat(at(TradeSys.ship_pos(world, s)), str(s["kind"]) == "war", returning)


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var best := ""
	var best_d := 16.0
	var lair := ""
	for port in TradeSys.ports(world):
		var d := mb.position.distance_to(at(Vector2(float(port["lon"]), float(port["lat"]))))
		if d < best_d:
			best_d = d
			best = str(port["id"])
	for id: String in world.dens:
		var distance := mb.position.distance_to(at(TradeSys.den_pos(id)))
		if distance < minf(14.0, best_d):
			lair = id
			best_d = distance
	if lair != "":
		selected_den = lair
		Sfx.play("click")
		den_clicked.emit(lair)
		accept_event()
	elif best != "":
		selected = best
		Sfx.play("click")
		port_clicked.emit(best)
		accept_event()
