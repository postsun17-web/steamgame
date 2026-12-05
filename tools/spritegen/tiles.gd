class_name TileGen
extends RefCounted
## Paints flat 64x32 ground tiles: grass by fertility tier, sand, bare rock, animated
## water with shore foam, and road pieces. Edge masks let a tile blend toward a
## different neighbour (bit order: see AtlasLayout.DIRS).

const TW := 64
const TH := 32

var pal: Dictionary


func _init(style: Dictionary) -> void:
	pal = style


static func inside(px: int, py: int) -> bool:
	return absf(px + 0.5 - 32.0) / 32.0 + absf(py + 0.5 - 16.0) / 16.0 <= 1.0


## Tile-space coordinates (u toward +x neighbour, v toward +y neighbour), each 0..1.
static func uv(px: int, py: int) -> Vector2:
	var a := (px + 0.5 - 32.0) / 32.0
	var b := (py + 0.5) / 16.0
	return Vector2((a + b) * 0.5, (b - a) * 0.5)


## Distance (in tile units) to the nearest edge whose bit is set in `mask`; 9 if none.
static func edge_dist(t: Vector2, mask: int) -> float:
	var d := 9.0
	if mask & 1:
		d = minf(d, t.y)
	if mask & 2:
		d = minf(d, 1.0 - t.x)
	if mask & 4:
		d = minf(d, 1.0 - t.y)
	if mask & 8:
		d = minf(d, t.x)
	return d


func _blank() -> Image:
	var img := Image.create(TW, TH, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


## Extends the diamond by one pixel so neighbouring tiles never show a seam.
static func bleed(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in TH:
		for x in TW:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for k in 4:
				var nx := x + (1 if k == 0 else (-1 if k == 1 else 0))
				var ny := y + (1 if k == 2 else (-1 if k == 3 else 0))
				if nx < 0 or ny < 0 or nx >= TW or ny >= TH:
					continue
				var c := src.get_pixel(nx, ny)
				if c.a > 0.0:
					img.set_pixel(x, y, c)
					break


func _grass_color(tier: int, px: int, py: int, sd: int) -> Color:
	var ramp: PackedColorArray = pal["grass_ramps"][tier]
	var n := Mat.vnoise(px * 0.11 + sd * 7.3, py * 0.2 + sd * 3.1, sd)
	var hsh := Mat.hash2(px, py, sd)
	var idx := 5
	if n < 0.36:
		idx = 4
	elif n > 0.74:
		idx = 6
	# Short grass strokes: a darker pixel with a lighter one above it.
	if hsh < 0.07:
		idx -= 1
	elif hsh > 0.955:
		idx += 1
	var c := ramp[clampi(idx, 0, Mat.RAMP_N - 1)]
	if tier == 2:
		var f := Mat.hash2(px / 2, py, sd + 91)
		if f > 0.985:
			c = pal["flower_a"]
		elif f < 0.012:
			c = pal["flower_b"]
	elif tier == 0:
		if Mat.hash2(px, py / 2, sd + 17) > 0.93:
			c = pal["dry_grass"]
	return c


func _sand_color(px: int, py: int, sd: int) -> Color:
	var ramp: PackedColorArray = pal["sand_ramp"]
	var n := Mat.vnoise(px * 0.09 + sd * 5.0, py * 0.18 + sd, sd + 2)
	var idx := 5 if n < 0.6 else 6
	var hsh := Mat.hash2(px, py, sd + 4)
	if hsh < 0.05:
		idx -= 1
	elif hsh > 0.985:
		idx -= 2
	return ramp[clampi(idx, 0, Mat.RAMP_N - 1)]


func grass(tier: int, mask: int, sd: int) -> Image:
	var img := _blank()
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var c := _grass_color(tier, px, py, sd)
			if mask != 0:
				var d := edge_dist(uv(px, py), mask)
				var edge := 0.2 + (Mat.vnoise(px * 0.3, py * 0.3, sd + 40) - 0.5) * 0.16
				if d < edge:
					var th := d / edge
					if Mat.hash2(px, py, sd + 41) > th * 1.15:
						c = _sand_color(px, py, sd)
					elif th < 0.55:
						c = c.darkened(0.08)
			img.set_pixel(px, py, c)
	bleed(img)
	return img


func sand(sd: int) -> Image:
	var img := _blank()
	for py in TH:
		for px in TW:
			if inside(px, py):
				img.set_pixel(px, py, _sand_color(px, py, sd))
	bleed(img)
	return img


func rock(sd: int) -> Image:
	var img := _blank()
	var ramp: PackedColorArray = pal["rock_ramp"]
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var n := Mat.vnoise(px * 0.14 + sd * 3.0, py * 0.28, sd + 8)
			var idx := 3 + int(n * 3.2)
			var hsh := Mat.hash2(px, py, sd + 9)
			if hsh < 0.08:
				idx -= 1
			var c := ramp[clampi(idx, 0, Mat.RAMP_N - 1)]
			if Mat.hash2(px / 3, py / 2, sd + 10) > 0.9:
				c = (pal["grass_ramps"][0] as PackedColorArray)[4]
			img.set_pixel(px, py, c)
	bleed(img)
	return img


## kind: 0 shallow sea, 1 deep sea, 2 river. For shallow water and rivers the mask marks
## land neighbours (foam / bank); for deep water it marks shallow neighbours.
func water(kind: int, mask: int, frame: int, sd: int) -> Image:
	var img := _blank()
	var ramp: PackedColorArray = pal["water_ramps"][kind]
	var shallow: PackedColorArray = pal["water_ramps"][0]
	var ph := frame * TAU / 4.0
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var t := uv(px, py)
			# Long horizontal ripples that drift with the frame.
			var wv := sin(py * 0.95 + px * 0.16 + ph) * 0.5 + sin(py * 0.47 - px * 0.07 + ph * 2.0 + sd) * 0.5
			var idx := 4
			if wv > 0.62:
				idx = 5
			elif wv < -0.7:
				idx = 3
			var glint := Mat.hash2(px / 2, py, sd + frame * 13)
			if glint > 0.992 and wv > 0.2:
				idx = 7
			var c := ramp[clampi(idx, 0, Mat.RAMP_N - 1)]
			if mask != 0:
				var d := edge_dist(t, mask)
				if kind == 1:
					var edge := 0.42
					if d < edge and Mat.hash2(px, py, sd + 3) > d / edge:
						c = shallow[clampi(idx, 0, Mat.RAMP_N - 1)]
				else:
					var wob := sin((px + py * 2) * 0.35 + ph) * 0.035
					var dd := d + wob
					if dd < 0.07:
						c = pal["wet_sand"]
					elif dd < 0.15:
						c = pal["foam"]
					elif dd < 0.3:
						c = ramp[clampi(idx + 1, 0, Mat.RAMP_N - 1)]
						if Mat.hash2(px, py, sd + frame) > 0.88:
							c = pal["foam"]
			img.set_pixel(px, py, c)
	bleed(img)
	return img


## kind 0 = packed-earth path, 1 = stone-paved road. mask marks connected neighbours.
func road(kind: int, mask: int, sd: int) -> Image:
	var img := _blank()
	var ramp: PackedColorArray = pal["road_ramps"][kind]
	var ends: Array[Vector2] = []
	if mask & 1:
		ends.append(Vector2(0.5, -0.02))
	if mask & 2:
		ends.append(Vector2(1.02, 0.5))
	if mask & 4:
		ends.append(Vector2(0.5, 1.02))
	if mask & 8:
		ends.append(Vector2(-0.02, 0.5))
	var centre := Vector2(0.5, 0.5)
	var half := 0.3 if kind == 0 else 0.34
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var t := uv(px, py)
			var d := t.distance_to(centre)
			for e in ends:
				d = minf(d, _seg_dist(t, centre, e))
			var rag := (Mat.vnoise(px * 0.35, py * 0.5, sd) - 0.5) * (0.1 if kind == 0 else 0.03)
			var lim := half + rag
			if d > lim:
				continue
			var idx := 5
			var n := Mat.vnoise(px * 0.2 + sd, py * 0.4, sd + 1)
			if kind == 0:
				if n > 0.62:
					idx = 6
				elif n < 0.3:
					idx = 4
				if d > lim - 0.06:
					idx -= 2
				if Mat.hash2(px, py, sd + 2) > 0.965:
					idx -= 2
			else:
				# Stone slabs laid along both tile axes.
				var gu := int(floor(t.x * 5.0 + 0.001))
				var gv := int(floor(t.y * 5.0 + 0.001))
				var fu := t.x * 5.0 - gu
				var fv := t.y * 5.0 - gv
				idx = 4 + int(Mat.hash2(gu, gv, sd + 6) * 2.6)
				if fu < 0.13 or fv < 0.13:
					idx = 2
				if d > lim - 0.045:
					idx = 2
			img.set_pixel(px, py, ramp[clampi(idx, 0, Mat.RAMP_N - 1)])
	return img


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Diamond outline / fill used for the build cursor and selection highlights.
func cursor(fill: Color, line: Color) -> Image:
	var img := _blank()
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var t := uv(px, py)
			var d := minf(minf(t.x, 1.0 - t.x), minf(t.y, 1.0 - t.y))
			img.set_pixel(px, py, line if d < 0.07 else fill)
	return img
