class_name Mat
extends RefCounted
## A paint material for the sprite generator: a hue-shifted colour ramp (dark -> light)
## plus a procedural surface pattern. Shading picks a ramp entry, so every surface is
## drawn with a small fixed palette - that is what gives the output its pixel-art look.

enum { PLAIN, PLANK_V, PLANK_H, STONE, BRICK, THATCH, TILE, DIRT, LEAF, LATTICE, WEAVE }

const RAMP_N := 8

var ramp: PackedColorArray
var pat: int = PLAIN
var scale: float = 4.0
var strength: float = 0.14
var noise: float = 0.05
var alpha: float = 1.0


static func make(base: Color, pattern: int = PLAIN, pscale: float = 4.0, pstrength: float = 0.14, pnoise: float = 0.05) -> Mat:
	var m := Mat.new()
	m.ramp = ramp_from(base)
	m.pat = pattern
	m.scale = pscale
	m.strength = pstrength
	m.noise = pnoise
	return m


static func hex(code: String, pattern: int = PLAIN, pscale: float = 4.0, pstrength: float = 0.14, pnoise: float = 0.05) -> Mat:
	return make(Color.html(code), pattern, pscale, pstrength, pnoise)


## Builds a ramp around `base`: shadows drift toward blue-violet and gain saturation,
## highlights drift toward warm yellow and lose a little saturation.
static func ramp_from(base: Color, n: int = RAMP_N) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(n)
	for i in n:
		var t := float(i) / float(n - 1)
		var v := lerpf(0.36, 1.2, t)
		var h := base.h
		var target := 0.69 if t < 0.55 else 0.13
		var amt := absf(t - 0.55) * 0.22
		var dh := target - h
		if dh > 0.5:
			dh -= 1.0
		elif dh < -0.5:
			dh += 1.0
		h = fposmod(h + dh * amt, 1.0)
		var s := clampf(base.s * lerpf(1.3, 0.78, t), 0.0, 1.0)
		var val := clampf(base.v * v, 0.0, 1.0)
		var c := Color.from_hsv(h, s, val, 1.0)
		out[i] = c
	return out


static func hash2(x: int, y: int, s: int = 0) -> float:
	var n := (x * 73856093) ^ (y * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffff) / 65535.0


## Smooth value noise in 0..1 (bilinear over a hashed lattice).
static func vnoise(x: float, y: float, s: int = 0) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var fx := x - xi
	var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a := hash2(xi, yi, s)
	var b := hash2(xi + 1, yi, s)
	var c := hash2(xi, yi + 1, s)
	var d := hash2(xi + 1, yi + 1, s)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


## Shade offset contributed by the surface pattern at local surface coordinates (a, b),
## both measured in pixels along the surface.
func pattern_shade(a: float, b: float, sd: int) -> float:
	match pat:
		PLAIN:
			return 0.0
		PLANK_V:
			var k := int(floor(a))
			var plank := floori(a / scale)
			var d := (hash2(plank, 7, sd) - 0.5) * strength
			if posmod(k, int(scale)) == 0:
				return d - strength
			return d
		PLANK_H:
			var k2 := int(floor(b))
			var plank2 := floori(b / scale)
			var d2 := (hash2(plank2, 11, sd) - 0.5) * strength
			if posmod(k2, int(scale)) == 0:
				return d2 - strength
			return d2
		STONE, BRICK:
			var bh := scale
			var bw := scale * (1.7 if pat == STONE else 2.2)
			var row := floori(b / bh)
			var off := (row & 1) * bw * 0.5
			var colm := floori((a + off) / bw)
			var blk := (hash2(colm, row, sd) - 0.5) * strength * 1.4
			if posmod(int(floor(b)), int(bh)) == 0:
				return blk - strength
			if posmod(int(floor(a + off)), int(bw)) == 0:
				return blk - strength * 0.8
			return blk
		THATCH:
			var streak := hash2(int(floor(a * 0.9)), int(floor(b * 0.28)), sd)
			var band := sin(b * 0.9) * 0.04
			return (streak - 0.5) * strength * 2.0 + band
		TILE:
			var k3 := posmod(int(floor(a)), int(scale))
			var rowt := posmod(int(floor(b)), 5)
			var o := 0.0
			if k3 == 0:
				o += strength
			elif k3 == int(scale) - 1:
				o -= strength * 0.9
			if rowt == 0:
				o -= strength * 0.45
			return o
		DIRT:
			return (vnoise(a * 0.22, b * 0.22, sd) - 0.5) * strength * 2.0
		LEAF:
			return (hash2(int(floor(a * 0.5)), int(floor(b * 0.5)), sd) - 0.5) * strength * 2.0 \
				+ (vnoise(a * 0.18, b * 0.18, sd + 3) - 0.5) * strength * 1.6
		LATTICE:
			if posmod(int(floor(a)), int(scale)) == 0 or posmod(int(floor(b)), int(scale)) == 0:
				return -strength
			return 0.0
		WEAVE:
			var wa := posmod(int(floor(a)), int(scale))
			var wb := posmod(int(floor(b)), int(scale))
			return strength * 0.6 if (wa < int(scale) / 2) != (wb < int(scale) / 2) else -strength * 0.6
	return 0.0
