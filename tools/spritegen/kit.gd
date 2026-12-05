class_name Kit
extends RefCounted
## Architectural building blocks: timber-framed halls, props, trees and rocks.
## Everything is positioned in ground units (one tile = 32 x 32).

const T := 32.0


static func rnd(sd: int, k: int) -> float:
	return Mat.hash2(sd, k, 977)


static func rr(sd: int, k: int, lo: float, hi: float) -> float:
	return lerpf(lo, hi, rnd(sd, k))


# ---------------------------------------------------------------------------------------
# Ground
# ---------------------------------------------------------------------------------------

## Ground patch with a ragged, natural edge (yards, worn earth).
static func yard(c: IsoCanvas, x0: float, y0: float, x1: float, y1: float, m: Mat, ragged: float = 2.2, z: float = 0.05) -> void:
	var x := x0
	while x <= x1:
		var y := y0
		while y <= y1:
			var e := minf(minf(x - x0, x1 - x), minf(y - y0, y1 - y))
			var lim := (Mat.vnoise(x * 0.3, y * 0.3, c.sd + 12)) * ragged
			if e >= lim:
				c.plot_mat(x, y, z, m, c.lit(IsoCanvas.NZ) - 0.06)
			y += 0.5
		x += 0.5


# ---------------------------------------------------------------------------------------
# Halls
# ---------------------------------------------------------------------------------------

## A timber-framed hall: stone footing, walls with posts and beams, doors, and a roof.
## Options: base, wall, roof ("thatch" | "tile" | "tile_hip"), walls ("mud" | "plaster" |
## "wood" | "open"), axis, rise, eave, door_l / door_r / win_l / win_r (arrays of
## [from, to] spans along the face), posts (spacing), paint (true = red pillars).
static func hall(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, o: Dictionary = {}) -> void:
	var base_h: float = o.get("base", 2.0)
	var wall_h: float = o.get("wall", 12.0)
	var roof_kind: String = o.get("roof", "thatch")
	var wall_kind: String = o.get("walls", "mud")
	var rp: Dictionary = (st["roof_" + roof_kind] as Dictionary).duplicate()
	var ov: float = o.get("eave", rp["eave"])
	var rise: float = o.get("rise", rp["rise"])
	var axis: int = o.get("axis", 0 if (x1 - x0) >= (y1 - y0) else 1)
	var paint: bool = o.get("paint", false)
	var spacing: float = o.get("posts", 8.0)
	var m_post: Mat = st["red"] if paint else st["wood"]
	var m_beam: Mat = st["green"] if paint else st["wood_dark"]
	var zt := base_h + wall_h
	var lx := x1 - x0
	var ly := y1 - y0

	if base_h > 0.0:
		c.box(x0 - 1.5, y0 - 1.5, 0.0, x1 + 1.5, y1 + 1.5, base_h, st["stone"])

	if wall_kind == "open":
		c.quad(Vector3(x0, y0, base_h + 0.1), Vector3(lx, 0, 0), Vector3(0, ly, 0), st["deck"], IsoCanvas.NZ, 0.0, -0.1)
		var px := x0
		while px <= x1 + 0.01:
			c.post(px, y1, base_h, zt, m_post, true)
			c.post(px, y0, base_h, zt, m_post, false)
			px += lx / maxf(1.0, roundf(lx / spacing))
		var py := y0
		while py <= y1 + 0.01:
			c.post(x1, py, base_h, zt, m_post, true)
			c.post(x0, py, base_h, zt, m_post, false)
			py += ly / maxf(1.0, roundf(ly / spacing))
		c.occluders.append(PackedFloat32Array([x0, y0, x1, y1, zt]))
	else:
		var m_wall: Mat = st[wall_kind] if st.has(wall_kind) else st["mud"]
		c.box(x0, y0, base_h, x1, y1, zt, m_wall)
		# Shade under the eaves.
		c.rect_l(x0, y1, base_h, 0.0, lx, wall_h - 4.0, wall_h, m_wall, 0.2, -0.13)
		c.rect_r(x1, y0, base_h, 0.0, ly, wall_h - 4.0, wall_h, m_wall, 0.2, -0.1)
		# Doors and windows.
		for span in o.get("door_l", []):
			c.rect_l(x0, y1, base_h, span[0] - 0.8, span[1] + 0.8, 0.0, wall_h - 2.2, m_beam, 0.5)
			c.rect_l(x0, y1, base_h, span[0], span[1], 0.6, wall_h - 3.0, st[o.get("door_mat", "paper")], 0.6)
		for span in o.get("door_r", []):
			c.rect_r(x1, y0, base_h, span[0] - 0.8, span[1] + 0.8, 0.0, wall_h - 2.2, m_beam, 0.5)
			c.rect_r(x1, y0, base_h, span[0], span[1], 0.6, wall_h - 3.0, st[o.get("door_mat", "paper")], 0.6, 0.08)
		for span in o.get("win_l", []):
			c.rect_l(x0, y1, base_h, span[0] - 0.7, span[1] + 0.7, wall_h * 0.36, wall_h - 2.6, m_beam, 0.5)
			c.rect_l(x0, y1, base_h, span[0], span[1], wall_h * 0.36 + 0.7, wall_h - 3.3, st["paper"], 0.6)
		for span in o.get("win_r", []):
			c.rect_r(x1, y0, base_h, span[0] - 0.7, span[1] + 0.7, wall_h * 0.36, wall_h - 2.6, m_beam, 0.5)
			c.rect_r(x1, y0, base_h, span[0], span[1], wall_h * 0.36 + 0.7, wall_h - 3.3, st["paper"], 0.6, 0.08)
		# Timber frame: posts, sill and top beam.
		if wall_kind != "wood":
			var nlx := maxi(1, int(roundf(lx / spacing)))
			for i in nlx + 1:
				var a := lx * i / nlx
				a = clampf(a, 0.7, lx - 0.7)
				c.rect_l(x0, y1, base_h, a - 0.7, a + 0.7, 0.0, wall_h, m_post, 0.7)
			var nly := maxi(1, int(roundf(ly / spacing)))
			for i in nly + 1:
				var a2 := ly * i / nly
				a2 = clampf(a2, 0.7, ly - 0.7)
				c.rect_r(x1, y0, base_h, a2 - 0.7, a2 + 0.7, 0.0, wall_h, m_post, 0.7)
			c.rect_l(x0, y1, base_h, 0.0, lx, wall_h - 1.8, wall_h, m_beam, 0.8)
			c.rect_r(x1, y0, base_h, 0.0, ly, wall_h - 1.8, wall_h, m_beam, 0.8)
			if wall_kind == "plaster":
				c.rect_l(x0, y1, base_h, 0.0, lx, 0.0, 1.2, m_beam, 0.8)
				c.rect_r(x1, y0, base_h, 0.0, ly, 0.0, 1.2, m_beam, 0.8)

	rp["axis"] = axis
	if roof_kind == "thatch":
		rp["mat"] = st["thatch_old"] if o.get("old", false) else st["thatch"]
		rp["eave"] = st["thatch_edge"]
		if st.has("thatch_gable"):
			rp["gable"] = st[st["thatch_gable"]]
			rp["ridge"] = st["thatch_edge"]
	else:
		rp["mat"] = st["tile"]
		rp["ridge"] = st["tile_ridge"]
		rp["gable"] = st["plaster"]
		rp["eave"] = st["wood_dark"]
		if paint:
			rp["eave"] = st["green"]
	if o.has("p"):
		rp["p"] = o["p"]
	c.roof(x0 - ov, y0 - ov, x1 + ov, y1 + ov, zt - 1.0, zt - 1.0 + rise, rp)


## Low dry-stone wall along one edge of a rectangle. side: 0 = y0 edge, 1 = x1, 2 = y1, 3 = x0.
static func stone_wall(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, sides: Array, hgt: float = 4.5, gap: Array = []) -> void:
	var th := 2.0
	for s in sides:
		match s:
			0:
				c.box(x0, y0, 0, x1, y0 + th, hgt, st["stone_wall"], null, false)
			1:
				_wall_run(c, st, x1 - th, y0, x1, y1, hgt, gap if gap.size() > 0 and gap[0] == 1 else [], true)
			2:
				_wall_run(c, st, x0, y1 - th, x1, y1, hgt, gap if gap.size() > 0 and gap[0] == 2 else [], false)
			3:
				c.box(x0, y0, 0, x0 + th, y1, hgt, st["stone_wall"], null, false)


static func _wall_run(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, hgt: float, gap: Array, along_y: bool) -> void:
	if gap.is_empty():
		c.box(x0, y0, 0, x1, y1, hgt, st["stone_wall"], null, false)
		return
	var g0: float = gap[1]
	var g1: float = gap[2]
	if along_y:
		c.box(x0, y0, 0, x1, y0 + g0, hgt, st["stone_wall"], null, false)
		c.box(x0, y0 + g1, 0, x1, y1, hgt, st["stone_wall"], null, false)
	else:
		c.box(x0, y0, 0, x0 + g0, y1, hgt, st["stone_wall"], null, false)
		c.box(x0 + g1, y0, 0, x1, y1, hgt, st["stone_wall"], null, false)


## Woven brushwood fence (posts and rails).
static func fence(c: IsoCanvas, st: Dictionary, ax: float, ay: float, bx: float, by: float, hgt: float = 4.0) -> void:
	var n := int(maxf(absf(bx - ax), absf(by - ay)) / 4.0)
	var wm: Mat = st["wood_light"]
	for i in n + 1:
		var t := float(i) / maxf(1.0, n)
		c.post(lerpf(ax, bx, t), lerpf(ay, by, t), 0.0, hgt, wm)
	c.line3(Vector3(ax, ay, hgt - 1.0), Vector3(bx, by, hgt - 1.0), wm.ramp[4])
	c.line3(Vector3(ax, ay, hgt - 2.6), Vector3(bx, by, hgt - 2.6), wm.ramp[3])


# ---------------------------------------------------------------------------------------
# Props
# ---------------------------------------------------------------------------------------

static func jar(c: IsoCanvas, st: Dictionary, x: float, y: float, s: float = 1.0) -> void:
	c.ellipsoid(Vector3(x, y, 2.4 * s), Vector3(2.2 * s, 2.2 * s, 2.6 * s), st["jar"], 0.0, true)
	c.cyl(x, y, 1.2 * s, 4.4 * s, 5.2 * s, st["jar"], st["jar_dark"])


static func jars(c: IsoCanvas, st: Dictionary, x: float, y: float, n: int, sd: int) -> void:
	for i in n:
		jar(c, st, x + (i % 3) * 3.6 + rr(sd, i, -0.5, 0.5), y + (i / 3) * 3.4, rr(sd, i + 9, 0.8, 1.15))


static func sack(c: IsoCanvas, st: Dictionary, x: float, y: float, z: float = 0.0) -> void:
	c.ellipsoid(Vector3(x, y, z + 1.8), Vector3(2.6, 2.0, 1.9), st["sack"], 0.0, z < 1.0)


static func sacks(c: IsoCanvas, st: Dictionary, x: float, y: float, n: int) -> void:
	for i in n:
		var layer := i / 3
		sack(c, st, x + (i % 3) * 4.0 + layer * 1.6, y + layer * 0.8, layer * 3.0)


static func crate(c: IsoCanvas, st: Dictionary, x: float, y: float, s: float = 4.0, z: float = 0.0) -> void:
	c.box(x, y, z, x + s, y + s, z + s * 0.85, st["wood_light"], null, z < 1.0)
	c.rect_l(x, y + s, z, 0.0, s, s * 0.38, s * 0.5, st["wood_dark"], 0.3)


static func barrel(c: IsoCanvas, st: Dictionary, x: float, y: float) -> void:
	c.cyl(x, y, 2.3, 0.0, 5.0, st["wood"], st["wood_dark"], true)


static func logs(c: IsoCanvas, st: Dictionary, x: float, y: float, n: int, length: float, along_x: bool = true) -> void:
	var m: Mat = st["trunk"]
	var k := 0
	var row := 0
	var per := n
	while k < n:
		var cnt := maxi(1, per - row)
		for i in cnt:
			if k >= n:
				break
			var off := i * 2.6 + row * 1.3
			var z := 1.3 + row * 2.2
			if along_x:
				c.box(x, y + off, z - 1.2, x + length, y + off + 2.4, z + 1.0, m, null, row == 0)
				c.rect_r(x + length, y + off, z - 1.2, 0.5, 1.9, 0.5, 1.8, st["wood_light"], 0.2)
			else:
				c.box(x + off, y, z - 1.2, x + off + 2.4, y + length, z + 1.0, m, null, row == 0)
				c.rect_l(x + off, y + length, z - 1.2, 0.5, 1.9, 0.5, 1.8, st["wood_light"], 0.2)
			k += 1
		row += 1


static func stone_blocks(c: IsoCanvas, st: Dictionary, x: float, y: float, n: int, sd: int) -> void:
	for i in n:
		var bx := x + (i % 2) * 6.0 + rr(sd, i, -0.6, 0.6)
		var by := y + (i / 2) * 5.0
		var s := rr(sd, i + 5, 3.6, 5.0)
		c.box(bx, by, 0.0, bx + s, by + s * 0.8, s * 0.7, st["stone"], null, true)


static func banner(c: IsoCanvas, st: Dictionary, x: float, y: float, hgt: float, m: Mat) -> void:
	c.post(x, y, 0.0, hgt, st["wood_dark"], false)
	c.quad(Vector3(x + 0.6, y, hgt - 9.0), Vector3(5.5, 0, 0), Vector3(0, 0, 8.0), m, IsoCanvas.NY, 0.5, 0.1)
	c.plot(x, y, hgt + 0.6, (st["gold"] as Mat).ramp[6], 0.5)


## Cloth awning on four poles (market stalls).
static func stall(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, cloth: Mat, hgt: float = 9.0) -> void:
	c.post(x0, y0, 0.0, hgt + 2.0, st["wood_dark"])
	c.post(x1, y0, 0.0, hgt + 2.0, st["wood_dark"])
	c.post(x0, y1, 0.0, hgt, st["wood_dark"])
	c.post(x1, y1, 0.0, hgt, st["wood_dark"])
	c.box(x0 + 0.6, y0 + 0.6, 0.0, x1 - 0.6, y1 - 1.0, 3.2, st["wood_light"], null, false)
	var slope := Vector3(0, y1 - y0 + 2.0, -2.6)
	c.quad(Vector3(x0 - 1.0, y0 - 1.0, hgt + 2.4), Vector3(x1 - x0 + 2.0, 0, 0), slope, cloth, Vector3(0, 0.3, 0.95).normalized())
	c.occluders.append(PackedFloat32Array([x0, y0, x1, y1, hgt]))


static func goods(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, sd: int) -> void:
	var mats: Array = [st["cloth_a"], st["crop_gold"], st["crop_green"], st["fish"], st["cloth_d"], st["jar"]]
	var x := x0
	var k := 0
	while x < x1:
		var y := y0
		while y < y1:
			var m: Mat = mats[int(rnd(sd, k) * mats.size()) % mats.size()]
			c.ellipsoid(Vector3(x, y, 4.2), Vector3(1.5, 1.5, 1.2), m)
			k += 1
			y += 3.0
		x += 3.0


# ---------------------------------------------------------------------------------------
# Trees, bushes, rocks
# ---------------------------------------------------------------------------------------

## Red pine with a leaning trunk and flat cloud-like foliage layers.
static func pine(c: IsoCanvas, st: Dictionary, x: float, y: float, hgt: float, sd: int) -> void:
	var lean := rr(sd, 1, -3.0, 3.0)
	var tm: Mat = st["trunk_pine"]
	var top := Vector3(x + lean, y - lean * 0.4, hgt * 0.8)
	c.line3(Vector3(x, y, 0), Vector3(x + lean * 0.4, y, hgt * 0.4), tm.ramp[3])
	c.line3(Vector3(x + 0.8, y, 0), Vector3(x + lean * 0.4 + 0.8, y, hgt * 0.4), tm.ramp[2])
	c.line3(Vector3(x + lean * 0.4, y, hgt * 0.4), top, tm.ramp[3])
	var layers := 3 + int(rnd(sd, 2) * 2.0)
	for i in layers:
		var t := float(i) / float(layers)
		var r := lerpf(hgt * 0.3, hgt * 0.15, t) * rr(sd, 10 + i, 0.85, 1.15)
		var cz := lerpf(hgt * 0.52, hgt * 0.98, t)
		var ox := rr(sd, 20 + i, -2.5, 2.5) + lean * (0.5 + t * 0.5)
		var oy := rr(sd, 30 + i, -2.5, 2.5) - lean * 0.2
		var m: Mat = st["leaf_pine"] if (i + sd) % 2 == 0 else st["leaf_pine2"]
		c.ellipsoid(Vector3(x + ox, y + oy, cz), Vector3(r, r, r * 0.42), m)
	c.occluders.append(PackedFloat32Array([x - 3, y - 3, x + 3, y + 3, hgt * 0.5]))


## Round-crowned broadleaf tree.
static func tree(c: IsoCanvas, st: Dictionary, x: float, y: float, hgt: float, sd: int, light_leaf: bool = false) -> void:
	var tm: Mat = st["trunk"]
	c.line3(Vector3(x, y, 0), Vector3(x, y, hgt * 0.5), tm.ramp[3])
	c.line3(Vector3(x + 0.8, y, 0), Vector3(x + 0.8, y, hgt * 0.5), tm.ramp[2])
	var m: Mat = st["leaf_light"] if light_leaf else st["leaf_broad"]
	var r := hgt * 0.3
	c.ellipsoid(Vector3(x, y, hgt * 0.66), Vector3(r, r, r * 0.9), m)
	var blobs := 3 + int(rnd(sd, 3) * 3.0)
	for i in blobs:
		var ang := rnd(sd, 40 + i) * TAU
		var d := r * rr(sd, 50 + i, 0.45, 0.8)
		var rb := r * rr(sd, 60 + i, 0.5, 0.75)
		c.ellipsoid(Vector3(x + cos(ang) * d, y + sin(ang) * d, hgt * rr(sd, 70 + i, 0.55, 0.85)), Vector3(rb, rb, rb * 0.85), m)
	c.occluders.append(PackedFloat32Array([x - 3, y - 3, x + 3, y + 3, hgt * 0.5]))


static func bush(c: IsoCanvas, st: Dictionary, x: float, y: float, r: float, sd: int) -> void:
	var m: Mat = st["leaf_broad"] if rnd(sd, 4) < 0.6 else st["leaf_light"]
	c.ellipsoid(Vector3(x, y, r * 0.6), Vector3(r, r, r * 0.75), m)
	c.ellipsoid(Vector3(x + r * 0.6, y - r * 0.3, r * 0.5), Vector3(r * 0.7, r * 0.7, r * 0.55), m)


static func bamboo(c: IsoCanvas, st: Dictionary, x: float, y: float, hgt: float, sd: int) -> void:
	var m: Mat = st["leaf_bamboo"]
	for i in 5:
		var bx := x + rr(sd, i, -4.0, 4.0)
		var by := y + rr(sd, i + 8, -4.0, 4.0)
		var hh := hgt * rr(sd, i + 16, 0.75, 1.0)
		c.line3(Vector3(bx, by, 0), Vector3(bx + 1.0, by, hh), m.ramp[3])
		c.ellipsoid(Vector3(bx + 1.0, by, hh), Vector3(3.0, 3.0, 4.5), m)


static func boulder(c: IsoCanvas, st: Dictionary, x: float, y: float, r: float, sd: int) -> void:
	var m: Mat = st["rock"] if rnd(sd, 5) < 0.5 else st["rock_dark"]
	c.ellipsoid(Vector3(x, y, r * 0.45), Vector3(r, r * rr(sd, 6, 0.7, 1.0), r * rr(sd, 7, 0.55, 0.8)), m, 0.0, true)


## Craggy peak: a noisy cone drawn as a height field, rock on steep faces and moss on
## gentle ones.
static func peak(c: IsoCanvas, st: Dictionary, cx: float, cy: float, radius: float, hgt: float, sd: int) -> void:
	var st_ := 0.5
	var n := int(radius * 2.0 / st_) + 1
	var zg := PackedFloat32Array()
	zg.resize(n * n)
	var x0 := cx - radius
	var y0 := cy - radius
	for j in n:
		for i in n:
			var x := x0 + i * st_
			var y := y0 + j * st_
			var dx := (x - cx) / radius
			var dy := (y - cy) / radius
			var r := sqrt(dx * dx + dy * dy)
			var ridge := Mat.vnoise(x * 0.11 + sd, y * 0.11, sd + 1)
			var fine := Mat.vnoise(x * 0.3, y * 0.3 + sd, sd + 2)
			var prof := maxf(0.0, 1.0 - r * (0.92 + (ridge - 0.5) * 0.5))
			var z := hgt * pow(prof, 0.85) * (0.78 + ridge * 0.4) + (fine - 0.5) * 3.0 * prof
			zg[j * n + i] = z if prof > 0.0 else IsoCanvas.NONE
	var rock: Mat = st["rock"]
	var rock_d: Mat = st["rock_dark"]
	var moss: Mat = st["moss"]
	for j in n:
		for i in n:
			var idx := j * n + i
			var z := zg[idx]
			if z <= IsoCanvas.NONE + 1.0:
				continue
			var x := x0 + i * st_
			var y := y0 + j * st_
			var zl := zg[idx - 1] if i > 0 and zg[idx - 1] > IsoCanvas.NONE + 1.0 else z
			var zr := zg[idx + 1] if i < n - 1 and zg[idx + 1] > IsoCanvas.NONE + 1.0 else z
			var zu := zg[idx - n] if j > 0 and zg[idx - n] > IsoCanvas.NONE + 1.0 else z
			var zd := zg[idx + n] if j < n - 1 and zg[idx + n] > IsoCanvas.NONE + 1.0 else z
			var nrm := Vector3(-(zr - zl), -(zd - zu), 2.0 * st_ * 1.6).normalized()
			var steep := 1.0 - nrm.z
			var m := rock
			if steep < 0.3 + (Mat.vnoise(x * 0.2, y * 0.2, sd + 6) - 0.5) * 0.3 and z < hgt * 0.72:
				m = moss
			elif Mat.vnoise(x * 0.25, y * 0.25, sd + 7) > 0.6:
				m = rock_d
			var px := int(floor(c.ox + x - y))
			var py := int(floor(c.oy + (x + y) * 0.5 - z))
			c.put(px, py, z, c.shade_color(m, c.lit(nrm), px, py, x, y))
			var zn := minf(zr if i < n - 1 else 0.0, zd if j < n - 1 else 0.0)
			if i < n - 1 and zg[idx + 1] <= IsoCanvas.NONE + 1.0:
				zn = 0.0
			if j < n - 1 and zg[idx + n] <= IsoCanvas.NONE + 1.0:
				zn = 0.0
			var zz := z - 0.7
			while zz >= zn:
				var qy := int(floor(c.oy + (x + y) * 0.5 - zz))
				c.put(px, qy, zz, c.shade_color(rock_d, c.lit(IsoCanvas.NY) - 0.08, px, qy, x, zz))
				zz -= 0.7
	c.occluders.append(PackedFloat32Array([cx - radius * 0.5, cy - radius * 0.5, cx + radius * 0.5, cy + radius * 0.5, hgt * 0.6]))


# ---------------------------------------------------------------------------------------
# Boats
# ---------------------------------------------------------------------------------------

## Flat-bottomed plank boat. along_x chooses the heading; `sail` adds a mast and mat sail.
static func boat(c: IsoCanvas, st: Dictionary, cx: float, cy: float, length: float, beam: float, along_x: bool, sail: bool, z: float = 0.0) -> void:
	var m: Mat = st["wood"]
	var md: Mat = st["wood_dark"]
	var steps := int(length * 2.0)
	for i in steps + 1:
		var t := float(i) / steps
		var wdt := beam * (0.35 + 0.65 * sin(t * PI))
		var rise := pow(absf(t - 0.5) * 2.0, 2.4) * 3.0
		var a := (t - 0.5) * length
		var k := -wdt
		while k <= wdt:
			var x := cx + (a if along_x else k)
			var y := cy + (k if along_x else a)
			var edge := absf(k) > wdt - 1.0
			c.plot_mat(x, y, z + (3.0 + rise if edge else 1.2), md if edge else m, c.lit(IsoCanvas.NZ) - (0.0 if edge else 0.12))
			if edge and k > 0:
				var zz := z + 2.4 + rise
				while zz >= z:
					c.plot_mat(x, y, zz, m, c.lit(IsoCanvas.NY if along_x else IsoCanvas.NX))
					zz -= 0.7
			k += 0.5
	if sail:
		var mh := length * 0.95
		c.post(cx, cy, z, z + mh, md, true)
		var sw := length * 0.34
		if along_x:
			c.quad(Vector3(cx, cy - sw, z + mh * 0.3), Vector3(0, sw * 2.0, 0), Vector3(0, 0, mh * 0.66), st["sack"], IsoCanvas.NX, 0.6, 0.12)
		else:
			c.quad(Vector3(cx - sw, cy, z + mh * 0.3), Vector3(sw * 2.0, 0, 0), Vector3(0, 0, mh * 0.66), st["sack"], IsoCanvas.NY, 0.6, 0.12)
