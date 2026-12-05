class_name IsoCanvas
extends RefCounted
## A tiny software renderer that draws 3D shapes in 2:1 isometric projection with a
## depth buffer, quantised palette shading and ordered dithering.
##
## World units are pixels: one map tile is 32 x 32 units on the ground plane, z is up.
##   screen_x = ox + (x - y)
##   screen_y = oy + (x + y) / 2 - z
## Two points landing on the same pixel differ by k * (1,1,1), so the one with the larger
## z is nearer to the viewer - the depth buffer simply stores z.

enum { HIP, GABLE, HIPGABLE, ROUND }

const NX := Vector3(1, 0, 0)
const NY := Vector3(0, 1, 0)
const NZ := Vector3(0, 0, 1)
const EPS := 0.0005
const NONE := -1.0e9
const BAYER: Array[float] = [
	0.0 / 16.0, 8.0 / 16.0, 2.0 / 16.0, 10.0 / 16.0,
	12.0 / 16.0, 4.0 / 16.0, 14.0 / 16.0, 6.0 / 16.0,
	3.0 / 16.0, 11.0 / 16.0, 1.0 / 16.0, 9.0 / 16.0,
	15.0 / 16.0, 7.0 / 16.0, 13.0 / 16.0, 5.0 / 16.0,
]

var w: int
var h: int
var ox: float
var oy: float
var col: PackedColorArray
var zb: PackedFloat32Array
var light := Vector3(-0.45, 0.35, 0.82).normalized()
var ambient := 0.55
var diffuse := 0.55
var dither := 0.6
var sd: int = 0
var occluders: Array[PackedFloat32Array] = []


func _init(pw: int, ph: int, pox: float, poy: float, pseed: int = 0) -> void:
	w = pw
	h = ph
	ox = pox
	oy = poy
	sd = pseed
	col.resize(w * h)
	col.fill(Color(0, 0, 0, 0))
	zb.resize(w * h)
	zb.fill(NONE)


func lit(n: Vector3) -> float:
	return ambient + diffuse * maxf(0.0, n.dot(light))


func shade_color(m: Mat, shade: float, px: int, py: int, a: float, b: float) -> Color:
	var s := shade + m.pattern_shade(a, b, sd)
	if m.noise > 0.0:
		s += (Mat.hash2(px, py, sd) - 0.5) * m.noise * 2.0
	var f := (s - 0.48) / 0.58 * float(Mat.RAMP_N - 1)
	f += (BAYER[(py & 3) * 4 + (px & 3)] - 0.5) * dither
	var i := clampi(int(floor(f + 0.5)), 0, Mat.RAMP_N - 1)
	var c := m.ramp[i]
	if m.alpha < 1.0:
		c.a = m.alpha
	return c


func put(px: int, py: int, z: float, c: Color) -> void:
	if px < 0 or py < 0 or px >= w or py >= h:
		return
	var i := py * w + px
	if z < zb[i]:
		return
	zb[i] = z
	col[i] = c


## Plots a single world-space point.
func plot(x: float, y: float, z: float, c: Color, bias: float = 0.0) -> void:
	put(int(floor(ox + x - y)), int(floor(oy + (x + y) * 0.5 - z)), z + bias, c)


func plot_mat(x: float, y: float, z: float, m: Mat, shade: float, bias: float = 0.0) -> void:
	var px := int(floor(ox + x - y))
	var py := int(floor(oy + (x + y) * 0.5 - z))
	put(px, py, z + bias, shade_color(m, shade, px, py, x, y))


## Exact rasterisation of the parallelogram p + s*u + t*v (s, t in 0..1).
func quad(p: Vector3, u: Vector3, v: Vector3, m: Mat, n: Vector3, bias: float = 0.0, shade_add: float = 0.0) -> void:
	var s0 := Vector2(ox + p.x - p.y, oy + (p.x + p.y) * 0.5 - p.z)
	var us := Vector2(u.x - u.y, (u.x + u.y) * 0.5 - u.z)
	var vs := Vector2(v.x - v.y, (v.x + v.y) * 0.5 - v.z)
	var det := us.x * vs.y - us.y * vs.x
	if absf(det) < 0.0001:
		return
	var minx := int(floor(minf(minf(s0.x, s0.x + us.x), minf(s0.x + vs.x, s0.x + us.x + vs.x))))
	var maxx := int(ceil(maxf(maxf(s0.x, s0.x + us.x), maxf(s0.x + vs.x, s0.x + us.x + vs.x))))
	var miny := int(floor(minf(minf(s0.y, s0.y + us.y), minf(s0.y + vs.y, s0.y + us.y + vs.y))))
	var maxy := int(ceil(maxf(maxf(s0.y, s0.y + us.y), maxf(s0.y + vs.y, s0.y + us.y + vs.y))))
	minx = maxi(minx, 0)
	miny = maxi(miny, 0)
	maxx = mini(maxx, w - 1)
	maxy = mini(maxy, h - 1)
	var ul := u.length()
	var vl := v.length()
	var base := lit(n) + shade_add
	var inv := 1.0 / det
	for py in range(miny, maxy + 1):
		var dy := py + 0.5 - s0.y
		var row := py * w
		for px in range(minx, maxx + 1):
			var dx := px + 0.5 - s0.x
			var s := (dx * vs.y - dy * vs.x) * inv
			if s < -EPS or s > 1.0 + EPS:
				continue
			var t := (us.x * dy - us.y * dx) * inv
			if t < -EPS or t > 1.0 + EPS:
				continue
			var z := p.z + s * u.z + t * v.z + bias
			var i := row + px
			if z < zb[i]:
				continue
			zb[i] = z
			col[i] = shade_color(m, base, px, py, s * ul, t * vl)


## Axis-aligned box: draws the three faces the viewer can see.
func box(x0: float, y0: float, z0: float, x1: float, y1: float, z1: float, m: Mat, m_top: Mat = null, shadow: bool = true) -> void:
	if m_top == null:
		m_top = m
	quad(Vector3(x0, y0, z1), Vector3(x1 - x0, 0, 0), Vector3(0, y1 - y0, 0), m_top, NZ)
	quad(Vector3(x0, y1, z0), Vector3(x1 - x0, 0, 0), Vector3(0, 0, z1 - z0), m, NY)
	quad(Vector3(x1, y0, z0), Vector3(0, y1 - y0, 0), Vector3(0, 0, z1 - z0), m, NX)
	if shadow and z1 > 2.0:
		occluders.append(PackedFloat32Array([x0, y0, x1, y1, z1]))


## A rectangle painted on the left-facing (+y) wall of a box. `a` runs along +x from x0,
## `b` runs up from z0.
func rect_l(x0: float, y1: float, z0: float, a0: float, a1: float, b0: float, b1: float, m: Mat, bias: float = 0.45, shade_add: float = 0.0) -> void:
	quad(Vector3(x0 + a0, y1, z0 + b0), Vector3(a1 - a0, 0, 0), Vector3(0, 0, b1 - b0), m, NY, bias, shade_add)


## A rectangle painted on the right-facing (+x) wall of a box. `a` runs along +y from y0.
func rect_r(x1: float, y0: float, z0: float, a0: float, a1: float, b0: float, b1: float, m: Mat, bias: float = 0.45, shade_add: float = 0.0) -> void:
	quad(Vector3(x1, y0 + a0, z0 + b0), Vector3(0, a1 - a0, 0), Vector3(0, 0, b1 - b0), m, NX, bias, shade_add)


## Flat ground decal (yard, paving, field).
func ground(x0: float, y0: float, x1: float, y1: float, m: Mat, z: float = 0.05, shade_add: float = -0.06) -> void:
	quad(Vector3(x0, y0, z), Vector3(x1 - x0, 0, 0), Vector3(0, y1 - y0, 0), m, NZ, 0.0, shade_add)


## Sloped roof drawn as a height field over the rectangle x0..x1 / y0..y1 (eaves included).
## Options: type (HIP/GABLE/HIPGABLE/ROUND), axis (0 = ridge along x, 1 = along y),
## curve (>1 concave like tiled East Asian roofs, <1 bulging like thatch), lift (corner
## upturn in px), g (hip portion of a hip-and-gable roof), p (roundness for ROUND),
## thick (eave thickness), mat, ridge, gable, eave, bumps (thatch lumpiness).
func roof(x0: float, y0: float, x1: float, y1: float, ze: float, zr: float, o: Dictionary) -> void:
	var type: int = o.get("type", HIP)
	var axis: int = o.get("axis", 0)
	var curve: float = o.get("curve", 1.0)
	var lift: float = o.get("lift", 0.0)
	var g: float = o.get("g", 0.45)
	var pr: float = o.get("p", 2.6)
	var thick: float = o.get("thick", 2.0)
	var bumps: float = o.get("bumps", 0.0)
	var m: Mat = o["mat"]
	var m_ridge: Mat = o.get("ridge", m)
	var m_gable: Mat = o.get("gable", m)
	var m_eave: Mat = o.get("eave", m)
	var ridge_w: float = o.get("ridge_w", 1.3)
	var st := 0.5
	var nx := int(ceil((x1 - x0) / st)) + 1
	var ny := int(ceil((y1 - y0) / st)) + 1
	var hx := (x1 - x0) * 0.5
	var hy := (y1 - y0) * 0.5
	var cx := (x0 + x1) * 0.5
	var cy := (y0 + y1) * 0.5
	var hs := hy if axis == 0 else hx
	var hl := hx if axis == 0 else hy
	var zg := PackedFloat32Array()
	zg.resize(nx * ny)
	var kind := PackedByteArray()  # 0 slope across ridge, 1 hip end, 2 ridge cap
	kind.resize(nx * ny)
	for j in ny:
		var y := minf(y0 + j * st, y1)
		for i in nx:
			var x := minf(x0 + i * st, x1)
			var ex := minf(x - x0, x1 - x)
			var ey := minf(y - y0, y1 - y)
			var across := (ey if axis == 0 else ex) / hs
			var along := (ex if axis == 0 else ey) / hs
			var d := across
			var k := 0
			match type:
				HIP:
					if along < across:
						d = along
						k = 1
				HIPGABLE:
					if along < g and along < across:
						d = along
						k = 1
				ROUND:
					var qa := maxf(0.0, absf((x - cx) if axis == 0 else (y - cy)) - (hl - hs)) / hs
					var qb := absf((y - cy) if axis == 0 else (x - cx)) / hs
					var r := pow(pow(qa, pr) + pow(qb, pr), 1.0 / pr)
					d = 1.0 - r
					k = 1 if qa > qb else 0
			var idx := j * nx + i
			if d < 0.0:
				zg[idx] = NONE
				continue
			d = minf(d, 1.0)
			var z := ze + (zr - ze) * pow(d, curve)
			if lift > 0.0:
				var kx := 1.0 - ex / hx
				var ky := 1.0 - ey / hy
				z += lift * pow(kx * ky, 1.6)
			if bumps > 0.0:
				z += (Mat.vnoise(x * 0.16, y * 0.16, sd + 5) - 0.5) * bumps
			if type != ROUND and d > 1.0 - ridge_w / hs:
				k = 2
			elif type == HIP or type == HIPGABLE:
				var hip_zone := type == HIP or along < g + 0.02
				if hip_zone and absf(along - across) * hs < 0.9 and along < 1.0:
					k = 2
			zg[idx] = z
			kind[idx] = k
	var n_face := Vector3.ZERO
	for j in ny:
		var y := minf(y0 + j * st, y1)
		for i in nx:
			var idx := j * nx + i
			var z := zg[idx]
			if z <= NONE + 1.0:
				continue
			var x := minf(x0 + i * st, x1)
			# Normal from neighbouring heights.
			var zl := zg[idx - 1] if i > 0 else z
			var zr2 := zg[idx + 1] if i < nx - 1 else z
			var zu := zg[idx - nx] if j > 0 else z
			var zd := zg[idx + nx] if j < ny - 1 else z
			if zl <= NONE + 1.0:
				zl = z
			if zr2 <= NONE + 1.0:
				zr2 = z
			if zu <= NONE + 1.0:
				zu = z
			if zd <= NONE + 1.0:
				zd = z
			n_face = Vector3(-(zr2 - zl) / (2.0 * st), -(zd - zu) / (2.0 * st), 1.0).normalized()
			var k := kind[idx]
			var mm := m_ridge if k == 2 else m
			# Pattern coordinates: `a` runs along the eave, `b` down the slope.
			var a: float
			var b: float
			var slope_on_y := (axis == 0) != (k == 1)
			if slope_on_y:
				a = x
				b = y
			else:
				a = y
				b = x
			var px := int(floor(ox + x - y))
			var py := int(floor(oy + (x + y) * 0.5 - z))
			put(px, py, z, shade_color(mm, lit(n_face), px, py, a, b))
			# Close the surface toward the viewer: eave edge, gable wall or steep step.
			var z_px := zg[idx + 1] if i < nx - 1 else NONE
			var z_py := zg[idx + nx] if j < ny - 1 else NONE
			var out_x := z_px <= NONE + 1.0
			var out_y := z_py <= NONE + 1.0
			var bot_x := z - thick if out_x else z_px
			var bot_y := z - thick if out_y else z_py
			if bot_x < z - 0.7:
				var ms := m_eave if out_x else m_gable
				var sh := lit(NX) - (0.05 if out_x else 0.0)
				var zz := z - 0.7
				while zz >= bot_x:
					var qy := int(floor(oy + (x + y) * 0.5 - zz))
					put(px, qy, zz, shade_color(ms, sh, px, qy, y, zz))
					zz -= 0.7
			if bot_y < z - 0.7:
				var ms2 := m_eave if out_y else m_gable
				var sh2 := lit(NY) - (0.05 if out_y else 0.0)
				var zz2 := z - 0.7
				while zz2 >= bot_y:
					var qy2 := int(floor(oy + (x + y) * 0.5 - zz2))
					put(px, qy2, zz2, shade_color(ms2, sh2, px, qy2, x, zz2))
					zz2 -= 0.7
	occluders.append(PackedFloat32Array([x0, y0, x1, y1, ze + (zr - ze) * 0.55]))


## Ellipsoid (tree crowns, bushes, jars, sacks, boulders).
func ellipsoid(c: Vector3, r: Vector3, m: Mat, shade_add: float = 0.0, shadow: bool = false) -> void:
	var scx := ox + c.x - c.y
	var scy := oy + (c.x + c.y) * 0.5 - c.z
	var ex := r.x + r.y
	var ey := (r.x + r.y) * 0.5 + r.z
	var minx := maxi(int(floor(scx - ex)), 0)
	var maxx := mini(int(ceil(scx + ex)), w - 1)
	var miny := maxi(int(floor(scy - ey)), 0)
	var maxy := mini(int(ceil(scy + ey)), h - 1)
	var ix := 1.0 / r.x
	var iy := 1.0 / r.y
	var iz := 1.0 / r.z
	var qa := ix * ix + iy * iy + iz * iz
	for py in range(miny, maxy + 1):
		var syp := py + 0.5 - oy
		for px in range(minx, maxx + 1):
			var sxp := px + 0.5 - ox
			var gx := syp + sxp * 0.5
			var gy := syp - sxp * 0.5
			var ax := (gx - c.x) * ix
			var ay := (gy - c.y) * iy
			var az := -c.z * iz
			var qb := 2.0 * (ax * ix + ay * iy + az * iz)
			var qc := ax * ax + ay * ay + az * az - 1.0
			var disc := qb * qb - 4.0 * qa * qc
			if disc < 0.0:
				continue
			var t := (-qb + sqrt(disc)) / (2.0 * qa)
			if t < 0.0:
				continue
			var i := py * w + px
			if t < zb[i]:
				continue
			var hx := gx + t - c.x
			var hy := gy + t - c.y
			var hz := t - c.z
			var n := Vector3(hx * ix * ix, hy * iy * iy, hz * iz * iz).normalized()
			zb[i] = t
			col[i] = shade_color(m, lit(n) + shade_add, px, py, float(px), float(py))
	if shadow:
		occluders.append(PackedFloat32Array([c.x - r.x * 0.7, c.y - r.y * 0.7, c.x + r.x * 0.7, c.y + r.y * 0.7, c.z + r.z * 0.6]))


## Vertical cylinder (posts, logs on end, well rings, kiln stacks).
func cyl(cx: float, cy: float, r: float, z0: float, z1: float, m: Mat, m_top: Mat = null, shadow: bool = false) -> void:
	if m_top == null:
		m_top = m
	var scx := ox + cx - cy
	var minx := maxi(int(floor(scx - r * 1.5 - 1.0)), 0)
	var maxx := mini(int(ceil(scx + r * 1.5 + 1.0)), w - 1)
	var miny := maxi(int(floor(oy + (cx + cy) * 0.5 - z1 - r)), 0)
	var maxy := mini(int(ceil(oy + (cx + cy) * 0.5 - z0 + r)), h - 1)
	for py in range(miny, maxy + 1):
		var syp := py + 0.5 - oy
		for px in range(minx, maxx + 1):
			var sxp := px + 0.5 - ox
			var gx := syp + sxp * 0.5 - cx
			var gy := syp - sxp * 0.5 - cy
			var i := py * w + px
			# Top cap at z = z1.
			var tx := gx + z1
			var ty := gy + z1
			if tx * tx + ty * ty <= r * r:
				if z1 >= zb[i]:
					zb[i] = z1
					col[i] = shade_color(m_top, lit(NZ), px, py, tx, ty)
				continue
			# Side: (gx + t)^2 + (gy + t)^2 = r^2, nearer root.
			var qb := 2.0 * (gx + gy)
			var qc := gx * gx + gy * gy - r * r
			var disc := qb * qb - 8.0 * qc
			if disc < 0.0:
				continue
			var t := (-qb + sqrt(disc)) / 4.0
			if t < z0 or t > z1 or t < zb[i]:
				continue
			var n := Vector3(gx + t, gy + t, 0.0).normalized()
			zb[i] = t
			col[i] = shade_color(m, lit(n), px, py, atan2(n.y, n.x) * r, t)
	if shadow:
		occluders.append(PackedFloat32Array([cx - r, cy - r, cx + r, cy + r, z1]))


## Thin 3D line (ropes, poles, masts, fence rails).
func line3(a: Vector3, b: Vector3, c: Color, bias: float = 0.3) -> void:
	var sa := Vector2(a.x - a.y, (a.x + a.y) * 0.5 - a.z)
	var sb := Vector2(b.x - b.y, (b.x + b.y) * 0.5 - b.z)
	var steps := int(ceil(maxf(absf(sb.x - sa.x), absf(sb.y - sa.y)) * 1.5)) + 1
	for k in steps + 1:
		var t := float(k) / float(steps)
		var p := a.lerp(b, t)
		plot(p.x, p.y, p.z, c, bias)


## Vertical post with a little shading, 1-2 px wide.
func post(x: float, y: float, z0: float, z1: float, m: Mat, wide: bool = false) -> void:
	var zz := z0
	while zz <= z1:
		var px := int(floor(ox + x - y))
		var py := int(floor(oy + (x + y) * 0.5 - zz))
		put(px, py, zz + 0.4, shade_color(m, lit(NY), px, py, 0.0, zz))
		if wide:
			put(px + 1, py, zz + 0.4, shade_color(m, lit(NX), px + 1, py, 0.0, zz))
		zz += 0.5


## Darkens ground around the registered occluders (walls and roofs) on the side away
## from the light. Transparent pixels receive a translucent shadow; opaque ground decals
## are darkened in place.
func cast_shadows(strength: float = 0.3, max_h: float = 22.0) -> void:
	if occluders.is_empty():
		return
	var lx := light.x
	var ly := light.y
	var lz := light.z
	for py in h:
		var syp := py + 0.5 - oy
		for px in w:
			var i := py * w + px
			var c := col[i]
			var opaque := c.a > 0.9
			if opaque and zb[i] > 0.7:
				continue
			var sxp := px + 0.5 - ox
			var gx := syp + sxp * 0.5
			var gy := syp - sxp * 0.5
			var hit := false
			for oc in occluders:
				var smax := minf(oc[4], max_h) / lz
				var a0 := (oc[0] - gx) / lx
				var a1 := (oc[2] - gx) / lx
				var b0 := (oc[1] - gy) / ly
				var b1 := (oc[3] - gy) / ly
				var lo := maxf(maxf(minf(a0, a1), minf(b0, b1)), 0.0)
				var hi := minf(minf(maxf(a0, a1), maxf(b0, b1)), smax)
				if lo <= hi:
					hit = true
					break
			if not hit:
				continue
			if opaque:
				var k := 1.0 - strength * 0.85
				col[i] = Color(c.r * k, c.g * k, c.b * minf(1.0, k * 1.08), 1.0)
			elif c.a < 0.05:
				# Checker-dithered edge keeps the shadow pixel-crisp.
				col[i] = Color(0.05, 0.07, 0.16, strength)


## Dark selective outline along the silhouette and softer lines along depth creases.
func outline(edge: float = 0.58, crease: float = 0.8) -> void:
	var src := col.duplicate()
	for y in h:
		for x in w:
			var i := y * w + x
			var c := src[i]
			if c.a < 0.9:
				continue
			var z := zb[i]
			if z < 1.0:
				continue
			var is_edge := false
			var is_crease := false
			for k in 4:
				var nx := x + (1 if k == 0 else (-1 if k == 1 else 0))
				var ny := y + (1 if k == 2 else (-1 if k == 3 else 0))
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					is_edge = true
					break
				var j := ny * w + nx
				if src[j].a < 0.9:
					is_edge = true
					break
				var dz := zb[j] - z
				if dz > 3.0:
					is_crease = true
			if is_edge:
				col[i] = Color(c.r * edge, c.g * edge, minf(1.0, c.b * edge * 1.12), 1.0)
			elif is_crease:
				col[i] = Color(c.r * crease, c.g * crease, minf(1.0, c.b * crease * 1.06), 1.0)


func to_image() -> Image:
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	var n := w * h
	for i in n:
		var c := col[i]
		var o := i * 4
		bytes[o] = c.r8
		bytes[o + 1] = c.g8
		bytes[o + 2] = c.b8
		bytes[o + 3] = c.a8
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)


## Tight bounding box of everything drawn, as Rect2i (empty canvas -> zero rect).
func used_rect() -> Rect2i:
	var minx := w
	var miny := h
	var maxx := -1
	var maxy := -1
	for y in h:
		for x in w:
			if col[y * w + x].a > 0.0:
				minx = mini(minx, x)
				maxx = maxi(maxx, x)
				miny = mini(miny, y)
				maxy = maxi(maxy, y)
	if maxx < 0:
		return Rect2i()
	return Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)
