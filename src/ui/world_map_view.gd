class_name WorldMapView
extends Control
## The chart of the seas: coasts drawn like an old map, the ports of the age, pirate
## lairs, and the city's ships under way. Click a port or a lair to pick it.

signal port_clicked(id: String)
signal den_clicked(id: String)

const SEA := Color("#91b5b0")
const SEA_MARK := Color("#80a5a2")
const SHALLOW := Color("#bad0bb")
const LAND := Color("#e4d2a4")
const LAND_MARK := Color("#d2bc89")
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
	# Short engraved crests. Draw before land so the coastline clips them.
	for i in px.x * px.y / 1100:
		var start := Vector2i(rng.randi_range(1, maxi(1, px.x - 19)), rng.randi_range(2, maxi(2, px.y - 5)))
		if px.x < 20 or px.y < 10:
			break
		for k in 2:
			var o := start + Vector2i(7 * k, 0)
			img.fill_rect(Rect2i(o + Vector2i(0, 1), Vector2i(3, 1)), SEA_MARK)
			img.fill_rect(Rect2i(o + Vector2i(3, 0), Vector2i(4, 1)), SEA_MARK)
		if i % 3 == 0:
			img.fill_rect(Rect2i(start + Vector2i(5, 3), Vector2i(7, 1)), SHALLOW)
	var polys: Array[PackedVector2Array] = []
	for poly in PortDB.COAST:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(PortDB.to_map(p.x, p.y) * Vector2(px))
		polys.append(pts)
	# Pale shallows hug every coast, then the land goes on top.
	for pts in polys:
		_stroke(img, pts, SEA_MARK, 15)
	for pts in polys:
		_stroke(img, pts, SHALLOW, 12)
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
	_relief(img, px, rng)
	_rose(img, Vector2(px.x * 0.86, px.y * 0.6), minf(px.x, px.y) * 0.085)
	# Frame.
	for k in [0, 3]:
		var c: Color = INK if k == 0 else COAST_INK
		img.fill_rect(Rect2i(k, k, px.x - k * 2, 1), c)
		img.fill_rect(Rect2i(k, px.y - 1 - k, px.x - k * 2, 1), c)
		img.fill_rect(Rect2i(k, k, 1, px.y - k * 2), c)
		img.fill_rect(Rect2i(px.x - 1 - k, k, 1, px.y - k * 2), c)
	return img


## Small overlapping ridges in the inland margins of the chart.
static func _relief(img: Image, px: Vector2i, rng: RandomNumberGenerator) -> void:
	for location: Vector2 in [Vector2(.105,.23), Vector2(.20,.17), Vector2(.24,.30),
			Vector2(.11,.38), Vector2(.26,.42), Vector2(.075,.49), Vector2(.153,.525),
			Vector2(.46,.039), Vector2(.602,.073), Vector2(.87,.13)]:
		var start := location * Vector2(px)
		for k in 5:
			var foot := start + Vector2(k * 8 - 16, rng.randi_range(-4, 5) + k)
			var h := rng.randi_range(7, 15)
			var peak := foot + Vector2(2, -h)
			var a := foot - Vector2(10, 0)
			var b := foot + Vector2(9, 0)
			var on_land := true
			for v: Vector2 in [a, b, peak, foot]:
				if not Rect2i(Vector2i.ZERO, px).has_point(Vector2i(v)):
					on_land = false
					break
				var p := img.get_pixelv(Vector2i(v))
				if p.b > p.r or p.r < 0.62:
					on_land = false
					break
			if not on_land:
				continue
			_fill(img, PackedVector2Array([a, peak, b]), Color("#cbbd8c"))
			_fill(img, PackedVector2Array([peak, foot, b]), Color("#afa979"))
			_stroke(img, PackedVector2Array([a, peak, b]), Color("#92845d"), 1)
			_stroke(img, PackedVector2Array([a, b]), LAND, 1)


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
	for k in 4:
		_fill(img, PackedVector2Array([c,star[4 * k],star[4 * k + 1]]), COAST_INK if k else ROUTE)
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
	var p := Vector2.ZERO
	var least := INF
	# Preserve the atlas label side where possible, but try the other sides
	# before covering a neighbouring island, port marker or longer translation.
	for dir: String in [side, "R", "L", "D", "U"]:
		var q := pos + Vector2(10, 4)
		match dir:
			"L": q = pos + Vector2(-10 - sz.x, 4)
			"U": q = pos + Vector2(-sz.x * 0.5, -12)
			"D": q = pos + Vector2(-sz.x * 0.5, sz.y + 7)
		q.x = clampf(q.x, 7.0, size.x - sz.x - 7.0)
		q.y = clampf(q.y, sz.y + 6.0, size.y - 9.0)
		var area := Rect2(q - Vector2(2, sz.y - 3), sz + Vector2(4, 4))
		var penalty := 0.0
		for other in _occupied:
			penalty += area.intersection(other).get_area()
		if penalty < least:
			least = penalty
			p = q
		if penalty == 0:
			break
	_occupied.append(Rect2(p - Vector2(2, sz.y - 3), sz + Vector2(4, 4)))
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(PAPER, 0.9))
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)


## The leader points to the ship's true position. Prefer placing its hull
## over water even when the nearest unlabelled patch belongs to the mainland.
func _over_land(p: Vector2) -> bool:
	var q := p / size
	var ll := Vector2(lerpf(PortDB.LON0, PortDB.LON1, q.x), lerpf(PortDB.LAT1, PortDB.LAT0, q.y))
	for poly in PortDB.COAST:
		if Geometry2D.is_point_in_polygon(ll, poly):
			return true
	return false


func _ship_rect(p: Vector2, extent: Vector2) -> Rect2:
	var centre := p-Vector2(extent.x*0.5,extent.y*0.78)
	var bounds := Rect2(Vector2(6,6),size-Vector2(12,12))
	var fallback := Rect2()
	var least := INF
	for delta in [Vector2.ZERO,Vector2(28,0),Vector2(-28,0),Vector2(0,36),
			Vector2(0,-24),Vector2(30,30),Vector2(-30,30),Vector2(30,-26),Vector2(-30,-26),
			Vector2(52,0),Vector2(-52,0),Vector2(0,59),Vector2(0,-48)]:
		var rect := Rect2((centre+Vector2(delta)).round(),extent)
		if not bounds.encloses(rect):
			continue
		var hull := rect.position + extent * Vector2(0.39, 0.8)
		var overlap := 60.0 if _over_land(hull) else 0.0
		for other in _occupied:
			overlap += rect.intersection(other).get_area()
		if overlap < least:
			fallback = rect
			least = overlap
		if overlap == 0:
			break
	if not fallback.has_area():
		fallback = Rect2(centre.round(), extent)
	_occupied.append(fallback.grow(1))
	if fallback.position.distance_to(centre) > 2:
		draw_line(p, fallback.get_center(), COAST_INK, 1.0)
		draw_circle(p, 2, INK)
	return fallback


func _boat(p: Vector2, war: bool, returning: bool, count: int) -> void:
	var key := ("warship_" if war else "ship_") + ("1" if returning else "0")
	var sail := Color("#c0392b") if war else PAPER
	var bob := sin(_t * 2.0 + p.x * 0.1) * 0.8
	var o := p + Vector2(0, bob)
	if Assets.has_sprite(key):
		var vessel := Assets.sprite(key)
		var scale_factor := 31.0 / maxf(vessel.get_width(),vessel.get_height())
		var extent := (vessel.get_size()*scale_factor).round()
		var badge := 0 if count == 1 else 10 + str(count).length() * 8
		var rect := _ship_rect(p,extent + Vector2(badge, 0))
		rect.size = extent
		rect.position.y += roundf(bob)
		draw_texture_rect(vessel,rect,false)
		if badge > 0:
			var tag := Rect2(rect.end - Vector2(1, 19), Vector2(badge, 17))
			draw_rect(tag, ROUTE if war else INK)
			draw_string(get_theme_default_font(), tag.position + Vector2(0,13), "×" + str(count),
				HORIZONTAL_ALIGNMENT_CENTER, badge, 12, PAPER)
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
	var ports := TradeSys.ports(world)
	for port in ports:
		var dot := at(PortDB.lonlat(str(port.id)))
		_occupied.append(Rect2(dot - Vector2(8,8), Vector2(16,16)))
	for id: String in world.dens:
		_occupied.append(Rect2(at(TradeSys.den_pos(id)) - Vector2(7,7), Vector2(14,14)))
	_occupied.append(Rect2(at(PortDB.lonlat(home)) - Vector2(9,9), Vector2(18,18)))
	_occupied.append(Rect2(10, 10, 155, 78))
	var drawn := {}
	for s in world.ships:
		var dest := str(s["dest"])
		if dest != "" and not drawn.has(dest):
			drawn[dest] = true
			_route(dest, Color(INK, 0.4), 1.0)
	if selected != "" and not focus_dens:
		_route(selected, ROUTE, 2.0)
	if not world.fleet.is_empty():
		draw_dashed_line(at(PortDB.lonlat(home)), at(TradeSys.den_pos(world.fleet.den)), ROUTE, 2, 4)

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
	for port in ports:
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
	var cartouche := Rect2(13, 13, 148, 70)
	draw_rect(cartouche, Color(PAPER, 0.86))
	draw_rect(cartouche, COAST_INK, false, 1)
	draw_rect(cartouche.grow(-3), Color(COAST_INK, 0.45), false, 1)
	draw_string(font, Vector2(24,34), Lang.t("folio.trade.chart"), HORIZONTAL_ALIGNMENT_LEFT, 126, 12, ROUTE)
	draw_string(font, Vector2(24,54), title, HORIZONTAL_ALIGNMENT_LEFT, 126, 18, INK)
	draw_string(font, Vector2(24,72), Lang.date(world.year, world.month), HORIZONTAL_ALIGNMENT_LEFT, 126, 13, COAST_INK)
	draw_string(font, size * Vector2(.86,.6) - Vector2(12,51), Lang.t("folio.trade.north"), HORIZONTAL_ALIGNMENT_CENTER, 24, 12, INK)
	var hint := Lang.t("world.map_key")
	var groups := _voyage_groups()
	var count := 0
	for group in groups:
		if group.at_sea:
			count += int(group.count)
	var legend := Lang.t("folio.trade.sailing", [count]) + "     " + hint
	var length := font.get_string_size(legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 20
	var plate := Rect2(size - Vector2(length + 14, 40), Vector2(length, 26))
	draw_rect(plate, Color(PAPER, 0.92))
	draw_rect(plate, COAST_INK, false, 1)
	draw_string(font, plate.position + Vector2(10, 18), legend, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
	_occupied.append(plate)
	for group in groups:
		_boat(group.pos, group.war, group.returning, group.count)


## Keep ships on different legs separate. Only merge nearby marks sharing
## a destination and heading, so different progress remains visible.
func _voyage_groups() -> Array[Dictionary]:
	var groups: Array[Dictionary] = []
	for s in world.ships:
		var state := str(s["state"])
		if state not in ["out", "back", "port", "fleet"]:
			continue
		var pos := at(TradeSys.ship_pos(world, s))
		var key := state + "/" + str(s.get("dest", ""))
		var merged := false
		for group in groups:
			if group.key == key and pos.distance_to(group.pos) < 23:
				group.count += 1
				merged = true
				break
		if not merged:
			var back: bool = state == "back" or (state == "fleet" and world.fleet.get("state","") == "back")
			groups.append({"pos":pos, "key":key, "war":s.kind == "war", "returning":back, "count":1, "at_sea":state != "port"})
	return groups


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
