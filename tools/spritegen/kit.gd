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

## Local coordinates run from the stern (-forward) to the bow (+forward).
## The dock and shipyard use the same hulls but retain their own cargo and rigging.
static func boat(c: IsoCanvas, st: Dictionary, cx: float, cy: float, length: float, beam: float, along_x: bool, sail: bool, z: float = 0.0, afloat: bool = false) -> void:
	var forward := IsoCanvas.NX if along_x else IsoCanvas.NY
	var across := IsoCanvas.NY if along_x else IsoCanvas.NX
	var origin := Vector3(cx, cy, z)
	var era := int(st.era)
	var ship := sail and afloat
	# Stern and bow half-widths, sheer at each end and fullness amidships.
	var sections: Array = [
		[0.38,0.28,2.5,3.0,0.82], [0.60,0.39,2.0,3.9,0.69],
		[0.67,0.44,2.7,2.5,0.52], [0.73,0.52,3.4,4.3,0.48],
	]
	var trim: Mat = st["wood_light"] if era == 0 else st["flag"]
	if st.nation == "china":
		sections = [[0.48,0.18,3.1,2.6,0.74], [0.70,0.12,4.7,3.2,0.68],
			[0.78,0.36,5.4,4.2,0.45], [0.60,0.21,4.0,5.3,0.60]]
		trim = st["red"] if era != 3 else st["gold"]
	elif st.nation == "japan":
		sections = [[0.22,0.06,2.8,3.2,0.85], [0.38,0.08,1.8,4.2,0.75],
			[0.48,0.10,2.7,5.2,0.73], [0.67,0.13,4.1,6.2,0.62]]
		trim = st["cloth_c"] if era >= 2 else st["wood_light"]
	var shape: Array = sections[era]
	var depth := 4.8 if ship else 2.7
	var count := ceili(length * 3.0)
	for i in count + 1:
		var t := float(i) / count
		var end := lerpf(float(shape[0]), float(shape[1]), t)
		var width := beam * lerpf(end, 1.0, pow(maxf(0.0, sin(t * PI)), float(shape[4])))
		var rise := pow(absf(t * 2.0 - 1.0), 3.0) * float(shape[2 if t < 0.5 else 3])
		if not ship:
			rise *= 0.7
		var mid := origin + forward * ((t - 0.5) * length)
		var rail := depth + rise
		var floor_z := rail - (1.15 if ship else 1.5)
		var plank := mid - across * width + Vector3(0, 0, floor_z)
		c.quad(plank, across * width * 2, forward * 0.42, st["deck"], IsoCanvas.NZ)
		for side: int in [-1, 1]:
			var lip := mid + across * width * side
			var h := rail
			while h >= 0.0:
				var point := lip + Vector3(0, 0, h)
				var mat: Mat = st["wood_h"]
				if h > rail - 0.75 or h < 0.9:
					mat = st["wood_dark"]
				elif h > rail - 1.6:
					mat = trim
				c.plot_mat(point.x, point.y, point.z, mat, c.lit(across) + 0.08)
				h -= 0.45
		if i == count:
			c.quad(mid - across * width, across * width * 2, Vector3(0,0,rail), st["wood_dark"], forward)
	if not afloat:
		if sail:
			_canvas_sail(c, st, origin, forward, across, length * 0.9, length * 0.58, 0)
		return
	if ship:
		_rig_merchant(c, st, origin, forward, across, length)
	else:
		_ferry(c, st, origin, forward, across, length, beam)


## A rounded reed canopy, open at both ends and secured by bamboo hoops.
static func _reed_cover(c: IsoCanvas, st: Dictionary, centre: Vector3, f: Vector3, b: Vector3, span: float, radius: float, cloth: Mat) -> void:
	for i in 16:
		var a := i * PI / 16.0
		var a1 := (i + 1) * PI / 16.0
		var p := centre + radius * (b * cos(a) + IsoCanvas.NZ * sin(a))
		var q := centre + radius * (b * cos(a1) + IsoCanvas.NZ * sin(a1))
		c.quad(p, f * span, q - p, cloth, (p - centre).normalized(), 0.1)
		for band: float in [0.0, 0.5, 1.0]:
			c.line3(p + f * span * band, q + f * span * band, (st.wood_dark as Mat).ramp[3], 0.45)


static func _ferry(c: IsoCanvas, st: Dictionary, o: Vector3, f: Vector3, b: Vector3, length: float, beam: float) -> void:
	var era := int(st.era)
	var deck := o + IsoCanvas.NZ * 2.8
	var wood: Mat = st["wood_light"]
	for k: float in [-0.28, 0.02, 0.27]:
		c.quad(deck + f * k * length - b * beam * 0.77, f * 1.4, b * beam * 1.54, wood, IsoCanvas.NZ)
	# A single scull over the transom. A second line widens the immersed blade.
	var aft := deck - f * length * 0.33
	var blade := o - f * length * 0.51 + b * beam * 1.35
	c.line3(aft - b * 2 + IsoCanvas.NZ * 3, blade, wood.ramp[5])
	c.line3(blade, blade + f * 2 + IsoCanvas.NZ, wood.ramp[3])
	if st.nation == "china":
		if era in [0, 2]:
			_reed_cover(c, st, deck - f * length * 0.30, f, b, length * (0.34 if era == 0 else 0.58), beam * 0.82, st["thatch"] if era == 0 else st["cloth_b"])
		else:
			for k: int in [-1, 1]:
				_reed_cover(c, st, deck + f * (k * 4 - 3), f, b, 6, beam * 0.76, st["sack"] if era == 1 else st["wood_dark"])
			if era == 3:
				var post := deck + f * 8
				c.post(post.x, post.y, post.z, post.z + 7, st["red"])
				c.ellipsoid(post + IsoCanvas.NZ * 6, Vector3(1.5,1.5,2), st["cloth_a"])
	elif st.nation == "japan":
		if era == 0 or era == 3:
			var span := 7.0 if era == 0 else 13.0
			var start := deck - f * (span * 0.55)
			for k: float in [0.0, span]:
				for side: int in [-1, 1]:
					var foot := start + f * k + b * side * (beam - 0.6)
					c.post(foot.x, foot.y, foot.z, foot.z + 4.5, st["wood_dark"])
			c.quad(start - b * beam + IsoCanvas.NZ * 4.5, f * span, b * beam * 2, st["sack"] if era == 0 else st["cloth_b"], IsoCanvas.NZ)
		elif era == 2:
			_reed_cover(c, st, deck - f * 6, f, b, 8, beam, st["thatch_old"])
		else:
			c.line3(deck - f * 7, deck + f * 7 + b * 1.4, wood.ramp[6])
	else:
		if era == 1 or era == 3:
			_reed_cover(c, st, deck - f * 7, f, b, 7 if era == 1 else 11, beam * 0.88, st["cloth_b"] if era == 3 else st["sack"])
		if era >= 2:
			for k in 2:
				c.ellipsoid(deck + f * (3 + k * 3) + b, Vector3(2,2,2), st["sack"])
		if era == 0:
			c.ellipsoid(deck + f * 3, Vector3(2,2,1.7), st["cloth_d"])


## Sail plans are expressed as fractions of the hull length. The smaller sails are
## offset along the keel so both headings read clearly on the isometric grid.
static func _rig_merchant(c: IsoCanvas, st: Dictionary, o: Vector3, f: Vector3, b: Vector3, length: float) -> void:
	var plans: Array = [
		[[0.01,0.91,0.58]], [[-0.20,0.70,0.33],[0.15,1.02,0.49]],
		[[-0.09,1.06,0.64]], [[-0.23,0.87,0.41],[0.18,1.08,0.48]]
	]
	if st.nation == "china":
		plans = [
			[[0.04,0.98,0.64]], [[-0.22,0.74,0.39],[0.13,1.05,0.54]],
			[[-0.32,0.70,0.29],[0.0,1.16,0.44],[0.32,0.83,0.30]],
			[[-0.18,1.08,0.52],[0.26,0.80,0.38]]
		]
	elif st.nation == "japan":
		plans = [
			[[-0.06,0.82,0.47]], [[0.02,0.99,0.53]],
			[[-0.10,1.03,0.56],[0.27,0.63,0.26]], [[-0.02,1.14,0.69]]
		]
	var plan: Array = plans[int(st.era)]
	var rope := (st.wood_dark as Mat).ramp[4]
	for mast: Array in plan:
		var foot := o + f * (float(mast[0]) * length)
		var h := float(mast[1]) * length
		var head := foot + IsoCanvas.NZ * (h - 1)
		var stay := -0.41 if float(mast[0]) <= 0 else 0.41
		c.line3(head, o + f * length * stay + IsoCanvas.NZ * 6, rope)
		if plan.size() == 1:
			c.line3(head, o - f * length * stay + IsoCanvas.NZ * 6, rope)
		_canvas_sail(c, st, foot, f, b, h, float(mast[2]) * length, int(st.era))
		if h > length * 0.89:
			c.quad(head, -f * 6 + IsoCanvas.NZ * 0.5, IsoCanvas.NZ * 2.2, st["flag"], b, 0.5, 0.18)


## Woven sails bow between stays. Junk battens follow the raised outer corner,
## Japanese cloth has vertical seams, and Korean matting has broad horizontal panels.
static func _canvas_sail(c: IsoCanvas, st: Dictionary, foot: Vector3, f: Vector3, b: Vector3, height: float, width: float, era: int) -> void:
	var junk: bool = st.nation == "china"
	var square: bool = st.nation == "japan"
	var canvas: Mat = st["cloth_c"] if square or era >= 2 else st["sack"]
	if junk and era in [1, 3]:
		canvas = st["cloth_a"] if era == 3 else st["thatch_old"]
	var spar: Mat = st["wood_dark"]
	c.post(foot.x, foot.y, foot.z + 1, foot.z + height + 2, spar, width > 17)
	var axis := b - f * 0.12
	var rows := ceili(height * 2.3)
	var cols := ceili(width * 2.8)
	var bottom := maxf(8.0, height * 0.26)
	var span := height - bottom - 2.0
	var stripes := 4 + era if junk else 3
	for j in rows + 1:
		var t := float(j) / rows
		var taper := 1.0
		var shift := 0.0
		if junk:
			taper = 1.0 - 0.35 * t * t
			shift = 0.14 * t
		elif square:
			taper = 0.76 + 0.24 * t
		else:
			taper = 1.0 - 0.12 * t
			shift = -0.08 * t
		for i in cols + 1:
			var u := float(i) / cols
			var x := width * ((u - 0.5) * taper + shift)
			var billow := sin(u * PI) * sin(t * PI) * width * 0.11
			var lift := span * (u - 0.5) * (0.44 * t + 0.04) if junk else 0.0
			var p := foot + axis * x + f * billow + IsoCanvas.NZ * (bottom + span * t + lift)
			var mat := canvas
			var light := 0.90 + 0.11 * sin(u * PI) - u * 0.12
			if square:
				var seam := fposmod(u * (5 + era), 1.0)
				if seam < 0.13:
					light -= 0.17
				if era > 0 and (t > 0.84 and t < 0.92 or era == 3 and t > 0.09 and t < 0.16):
					mat = st["cloth_b"]
			elif junk:
				if fposmod(t * stripes, 1.0) < 0.135:
					mat = spar
				elif u < 0.06 or u > 0.94:
					mat = st["wood_light"]
			else:
				if fposmod(t * stripes, 1.0) < 0.095:
					light -= 0.22
				if (era != 0 and u < 0.085) or t > 0.89 and t < 0.96:
					mat = st["cloth_b"] if era != 1 else st["cloth_a"]
			if j <= 1 or j >= rows - 1:
				mat = spar
			c.plot_mat(p.x, p.y, p.z, mat, light, 0.65)


## Split silk streamers, drawn as ribbons so their silhouette survives at city scale.
static func silk_streamer(c: IsoCanvas, at: Vector3, heading: Vector3, span: float, silk: Mat, hem: Mat) -> void:
	for i in 24:
		var t := i / 24.0
		var flutter := 1.5 * sin(7.5 * t) - 1.2 * t
		var p := at - heading * (span * t) + IsoCanvas.NZ * flutter
		for j in 9:
			if t > 0.65 and absf(j - 4) < (t - 0.65) * 10:
				continue
			c.plot_mat(p.x, p.y, p.z - j * 0.5, hem if j == 0 else silk, 0.88 + flutter * 0.07, 0.5)


## Embroidered panels for the ceremonial fleet. Motifs are invented floral,
## lozenge and sunburst patterns, independent of the palette of the merchant ships.
static func silk_panel(c: IsoCanvas, st: Dictionary, at: Vector3, f: Vector3, b: Vector3, h: float, w: float, silk: Mat, edge: Mat) -> void:
	var e := int(st.era)
	var post_top := at + IsoCanvas.NZ * h
	c.post(at.x, at.y, 3.0, h + 3.0, st.wood_dark, w > 17)
	c.ellipsoid(post_top + IsoCanvas.NZ * 3, Vector3(1.1, 1.1, 1.2), st.gold)
	silk_streamer(c, post_top + IsoCanvas.NZ * 2.5, f, w * 0.63, edge, st.gold)
	var base := maxf(13, h * 0.32)
	var rows := ceili((h - base) * 3.1)
	var cols := ceili(w * 3)
	for j in rows + 1:
		var t := float(j) / rows
		var span := 1.0 - 0.12 * t
		var rake := 0.0
		if st.nation == "china":
			span = 1.0 - t * t * 0.46
			rake = 0.17 * t
		elif st.nation == "japan":
			span = 0.70 + t * 0.30
		for i in cols + 1:
			var u := float(i) / cols
			var x := w * ((u - 0.5) * span + rake)
			var lift := 0.0
			if st.nation == "china":
				lift = (u - 0.5) * t * h * 0.20
			elif st.nation == "korea":
				lift = 1.8 * cos(u * TAU) * (1.0 - t)
			var fold := sin(u * PI) * sin(t * PI)
			var p := at + b * x + f * (fold * 2.0 - x * 0.15) + IsoCanvas.NZ * (lerpf(base, h - 2, t) + lift)
			var dx := (u - 0.5) * 2
			var dy := (t - 0.5) * 2.3
			var radius := sqrt(dx * dx + dy * dy)
			var angle := atan2(dy, dx)
			var ink := silk
			var gold: Mat = st.gold
			var border := minf(minf(u, 1.0-u), minf(t, 1.0-t))
			if border < 0.055:
				ink = edge
			elif border < 0.09:
				ink = gold
			elif st.nation == "korea" and radius < 0.39 + 0.12 * cos(angle * (4 + e)):
				ink = gold if radius < 0.16 else edge
			elif st.nation == "china" and absf(dx) + absf(dy) < 0.66:
				ink = edge if absf(dx) + absf(dy) < 0.39 else gold
			elif st.nation == "japan" and (radius < 0.24 or absf(radius - 0.43) < 0.065):
				ink = edge
			elif e == 3 and absf(dy) > 0.74:
				ink = edge
			var shade := 0.84 + 0.13 * fold + 0.045 * cos(u * 32.0)
			if st.nation == "china" and fposmod(t * 5.0, 1.0) < 0.11:
				shade -= 0.23
			c.plot_mat(p.x, p.y, p.z, ink, shade, 0.75)
