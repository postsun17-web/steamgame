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


## In SettingDB order within each country. Widths are half of a tile-space
## cross section. The soil and stone swatches differ in value and temperature.
const ROAD_STYLES := [
	[0.265, 0.325, "#c0a373", "#aaa795"], # Silla
	[0.292, 0.345, "#b69368", "#9ea7a3"], # Goryeo
	[0.280, 0.335, "#c5a577", "#b5b4a9"], # early Joseon
	[0.310, 0.365, "#ba9364", "#b7b5aa"], # late Joseon
	[0.325, 0.385, "#c69b69", "#b4a28f"], # Tang
	[0.300, 0.350, "#bc8e60", "#9a9d9e"], # Song
	[0.318, 0.370, "#bd915f", "#a5a5a0"], # Ming
	[0.340, 0.390, "#c09a69", "#979fa3"], # Qing
	[0.255, 0.310, "#c6aa80", "#bbb9ab"], # Heian
	[0.275, 0.320, "#b28d68", "#9b9b92"], # Kamakura
	[0.285, 0.340, "#b99d75", "#a2a59e"], # Muromachi
	[0.305, 0.355, "#c5a579", "#a7aba9"], # Edo
]


## The road atlas reuses a single piece for an arbitrary number of tiles.
## Wrap the lattice in u and v so a change of connection never cuts a rut.
static func _road_noise(t: Vector2, cells: int, seed_value: int) -> float:
	var p := t * cells
	var i := floori(p.x)
	var j := floori(p.y)
	var a := (i + 1) % cells
	var b := (j + 1) % cells
	var left := lerpf(Mat.hash2(i, j, seed_value), Mat.hash2(i, b, seed_value), p.y - j)
	var right := lerpf(Mat.hash2(a, j, seed_value), Mat.hash2(a, b, seed_value), p.y - j)
	return lerpf(left, right, p.x - i)


## A running bond or regular coursing. The shallow bevel catches light on
## only one side of the joint. Coordinates and joint sizes are in tile units.
static func _course(p: Vector2, cols: int, rows: int, stagger: bool, seed_value: int) -> int:
	var j := floori(p.y * rows)
	var u := p.x * cols + (0.5 if stagger and j % 2 else 0.0)
	var i := floori(u)
	var x := (u - i) / cols
	var y := p.y - float(j) / rows
	var seam := minf(x, y)
	if seam < 0.023:
		return 3
	var shade := 5 if Mat.hash2(i % cols, j % rows, seed_value) < 0.67 else 6
	if seam < 0.042:
		shade += 1
	return shade


## Rounded river stones or split fieldstone. A half-cell offset avoids long
## through joints, and the warped coordinates return to phase at tile edges.
static func _cobbles(p: Vector2, cols: int, rows: int, rough: float, seed_value: int) -> int:
	var y := p.y * rows + rough * sin(TAU * p.x * 2.0)
	var j := floori(y)
	var x := p.x * cols + (0.5 if j % 2 else 0.0) + rough * sin(TAU * p.y * 3.0)
	var i := floori(x)
	var f := Vector2(x - i - 0.5, y - j - 0.5)
	var r := maxf(absf(f.x), absf(f.y)) + 0.32 * minf(absf(f.x), absf(f.y))
	var grain := Mat.hash2(posmod(i, cols), posmod(j, rows), seed_value)
	if r > 0.47 + 0.05 * grain:
		return 3
	if r > 0.34:
		return 6 if f.x + f.y < 0 else 4
	return 5 + int(grain * 1.8)


## Basketweave blocks are squares of two bricks alternating by a quarter turn.
static func _basket(p: Vector2, n: int, seed_value: int) -> int:
	var ix := floori(p.x * n)
	var iy := floori(p.y * n)
	if (ix + iy) % 2 == 0:
		return _course(p, n, n * 2, false, seed_value)
	return _course(Vector2(p.y, p.x), n, n * 2, false, seed_value + 1)


## One continuous verge follows the union of connected arms. 'along' is
## longitudinal station, 'bank' is the distance inwards from the outer edge.
static func _earth(style: int, d: float, bank: float, along: float, grain: float, wear: float, tracks: bool) -> int:
	var shade := 5
	if wear > 0.65:
		shade = 6
	elif wear < 0.30:
		shade = 4
	if bank < 0.030:
		return 3 if grain < 0.8 else 4
	var rut := absf(d - 0.125 + (wear - 0.5) * 0.04)
	match style:
		0: # Narrow footpath breaking through loose grit.
			if bank < 0.085 and grain < 0.62:
				return 4
			if d < 0.075 and wear > 0.31:
				shade = 6
		1: # A shallow cart track between irregular river-stone edges.
			if bank < 0.076:
				return 3 + int(fposmod(along * 7, 1.0) > 0.22) * 2
			if tracks and rut < 0.022:
				shade -= 1
		2: # Compacted shoulder and a soft grass seam between two wheel runs.
			if bank < 0.067:
				return 4
			if tracks and d < 0.046:
				return 4 if wear > 0.35 else 5
			if tracks and rut < 0.040:
				shade = 6
		3: # A broad freight lane with a shallow drainage cut on both sides.
			if bank < 0.083:
				return 5 if bank < 0.050 else 3
			if tracks and rut < 0.026:
				shade = 4
		4: # Wide rammed-earth carriageway, sunken margins.
			if bank < 0.10:
				return 4 if bank < 0.073 else 6
			if tracks and d < 0.065:
				shade = 6
		5: # Closely spaced brushwood retainers at the ditch.
			if bank < 0.087:
				return 3 if fposmod(10 * along, 1.0) < 0.25 else 5
			if tracks and rut < 0.022:
				shade = 4
		6: # Raised central bed between two recessed wheelways.
			if bank < 0.065:
				return 4
			if tracks:
				if rut < 0.035:
					return 4
				if d < 0.070:
					shade = 6
		7: # Twin parallel shoulders, squared retaining blocks.
			if bank < 0.076:
				return 6 if fposmod(along * 4, 1.0) > 0.13 else 3
			if bank < 0.109:
				return 3
			if tracks and absf(d - 0.145) < 0.025:
				shade = 4
		8: # Light gravel path with a fine, broken outer contour.
			if grain > 0.86:
				return 6
			if bank < 0.076 and wear < 0.6:
				return 4
		9: # Dark worn centre between coarse banks.
			if bank < 0.089:
				return 4 if grain < 0.75 else 6
			if tracks and d < 0.076 and wear < 0.72:
				shade = 4
		10: # Short cross-laid timbers brace the outside of the path.
			if bank < 0.097:
				return 4 if fposmod(along * 6, 1.0) < 0.23 else 6
			if tracks and d < 0.062:
				shade = 6
		11: # Board-lined gutter along the busy street.
			if bank < 0.060:
				return 6 if fposmod(along * 3, 1.0) > 0.095 else 4
			if bank < 0.094:
				return 3
			if tracks and d > 0.105 and wear > 0.35:
				shade = 6
	if grain < 0.034:
		shade -= 1
	elif grain > 0.974:
		shade += 1
	return shade


static func _paving(style: int, p: Vector2, d: float, bank: float, along: float, seed_value: int) -> int:
	if bank < 0.026:
		return 2
	# Longitudinal edging has integral divisions, including at end caps.
	var joint := fposmod(along * (3 if style % 2 else 4), 1.0) < 0.10
	match style:
		0:
			return _cobbles(p, 5, 6, 0.19, seed_value)
		1:
			if bank < 0.077:
				return 4 if joint else 6
			return _course(p, 4, 6, true, seed_value)
		2:
			if bank < 0.11:
				return _cobbles(p, 8, 8, 0.09, seed_value)
			return _course(p, 3, 4, false, seed_value)
		3:
			if bank < 0.075:
				return 3 if joint else 6
			if bank < 0.102:
				return 3
			return _course(p, 3, 6, true, seed_value)
		4:
			if bank < 0.082:
				return 3 if joint else 5
			return _course(p, 4, 4, false, seed_value)
		5:
			return _basket(p, 4, seed_value)
		6:
			if bank < 0.09:
				return 3 if joint else 6
			if bank < 0.12:
				return 3
			return _course(p, 4, 8, true, seed_value)
		7:
			if bank < 0.079:
				return 3 if joint else 6
			if d < 0.11:
				return 4 if joint else 6
			if d < 0.143:
				return 3
			return _basket(p, 4, seed_value)
		8:
			if bank < 0.124:
				return _cobbles(p, 8, 8, 0.13, seed_value)
			return _cobbles(p, 3, 4, 0.13, seed_value)
		9:
			return _cobbles(p, 4, 6, 0.25, seed_value)
		10:
			if bank < 0.066:
				return 5 if joint else 4
			# Diagonally set stone squares.
			return _course(Vector2(p.x + p.y, p.x - p.y + 1), 3, 3, false, seed_value)
		_:
			if bank < 0.069:
				return 3 if joint else 6
			if bank < 0.103:
				return 3
			return _course(p, 5, 4, true, seed_value)


## kind 0 = packed-earth path, 1 = stone-paved road. mask marks connected neighbours.
func road(kind: int, mask: int, sd: int) -> Image:
	var img := _blank()
	var nation := str(pal.get("nation", "korea"))
	var style := (4 if nation == "china" else (8 if nation == "japan" else 0)) + clampi(int(pal.get("era", 0)), 0, 3)
	var profile: Array = ROAD_STYLES[style]
	var half := float(profile[kind])
	var ramp := Mat.ramp_from(Color.html(profile[2 + kind]))
	# The caller offsets the seed by the mask. Remove that offset so the same
	# stone course continues through straights, bends and junctions.
	var sd0 := sd - mask + style * 73
	var centre := Vector2(0.5, 0.5)
	var ends: Array[Vector2] = []
	if mask & 1:
		ends.append(Vector2(0.5, -0.02))
	if mask & 2:
		ends.append(Vector2(1.02, 0.5))
	if mask & 4:
		ends.append(Vector2(0.5, 1.02))
	if mask & 8:
		ends.append(Vector2(-0.02, 0.5))
	for py in TH:
		for px in TW:
			if not inside(px, py):
				continue
			var t := uv(px, py)
			var d := t.distance_to(centre)
			var along := t.x
			for e in ends:
				var arm := _seg_dist(t, centre, e)
				if arm < d:
					d = arm
					along = t.x if e.y == 0.5 else t.y
			if d > half + 0.04:
				continue
			var grain := Mat.hash2(px, py, sd0)
			var wear := _road_noise(t, 6, sd0)
			# Taper erosion to zero in the last few pixels of a connecting arm.
			var fade := smoothstep(0.025, 0.16, edge_dist(t, mask))
			var rag := (wear - 0.5) * (0.072 if kind == 0 else 0.016) * fade
			var bank := half + rag - d
			if bank < 0.0:
				continue
			var idx: int
			if kind == 0:
				var tracks := mask == 5 or mask == 10 or t.distance_to(centre) > 0.24
				idx = _earth(style, d, bank, along, grain, wear, tracks)
			else:
				idx = _paving(style, t, d, bank, along, sd0)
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
