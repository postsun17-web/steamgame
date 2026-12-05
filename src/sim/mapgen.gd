class_name MapGen
extends RefCounted
## Procedural maps. The diamond is drawn with (0, 0) at the top of the screen, so "inland"
## is toward small x + y and the sea lies toward the bottom: hills behind, water in front.

const KINDS: Array[String] = ["harbor", "delta", "island", "peninsula"]
const SIZES := {"small": 100, "medium": 128, "large": 160}


static func _noise(sd: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.frequency = freq
	return n


static func _gauss(dx: float, sx: float, dy: float, sy: float) -> float:
	return exp(-(dx * dx / (2.0 * sx * sx) + dy * dy / (2.0 * sy * sy)))


static func generate(w: World, kind: String, sd: int, size: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	if kind == "random" or not KINDS.has(kind):
		kind = KINDS[rng.randi() % KINDS.size()]
	w.map_kind = kind
	w.map_seed = sd
	w.init_map(size, size)
	var n1 := _noise(sd, 0.017, 4)
	var n2 := _noise(sd + 101, 0.04, 3)
	var n3 := _noise(sd + 202, 0.07, 2)
	var n4 := _noise(sd + 303, 0.032, 2)
	var elev := PackedFloat32Array()
	elev.resize(size * size)
	var bay_x := rng.randf_range(-0.18, 0.18)
	for y in size:
		for x in size:
			var nx := float(x) / float(size - 1)
			var ny := float(y) / float(size - 1)
			var d := (nx + ny) * 0.5
			var cross := nx - ny
			var base := 0.0
			match kind:
				"harbor":
					base = (0.56 - d) * 2.4
					base -= 0.8 * _gauss(cross - bay_x, 0.17, d - 0.5, 0.09)
					base += 0.3 * _gauss(absf(cross - bay_x) - 0.5, 0.12, d - 0.6, 0.08)
					if d > 0.58:
						base += maxf(0.0, n2.get_noise_2d(x * 1.2, y * 1.2) - 0.22) * 1.9
				"delta":
					base = (0.6 - d) * 2.2
					base -= 0.35 * _gauss(cross - bay_x, 0.1, d - 0.58, 0.08)
				"island":
					var r := Vector2(nx - 0.5, ny - 0.5).length()
					base = (0.37 - r) * 3.1
					base -= 0.5 * _gauss(cross - bay_x, 0.1, d - 0.68, 0.07)
				"peninsula":
					base = (0.34 - d) * 2.2 + 1.25 * _gauss(cross - bay_x, 0.2, 0.0, 9.0) * clampf((0.84 - d) * 3.0, 0.0, 1.0)
					base -= 0.35 * _gauss(cross - bay_x - 0.2, 0.07, d - 0.56, 0.07)
			elev[y * size + x] = base + n1.get_noise_2d(x, y) * 0.5
	# ---- Terrain classes --------------------------------------------------------------
	for y in size:
		for x in size:
			var i := y * size + x
			var e := elev[i]
			var t := Terrain.GRASS
			if e < -0.24:
				t = Terrain.DEEP
			elif e < 0.0:
				t = Terrain.SHALLOW
			elif e < 0.05:
				t = Terrain.SAND
			else:
				var ridged := 1.0 - absf(n2.get_noise_2d(x, y))
				if e > 0.3 and e * 0.45 + ridged * 0.75 > 0.98:
					t = Terrain.ROCK
			w.terrain[i] = t
	if kind == "delta" or (kind == "harbor" and rng.randf() < 0.6) or (kind == "peninsula" and rng.randf() < 0.4):
		_carve_river(w, elev, rng)
	# ---- Forest, soil, decoration variants ----------------------------------------------
	for y in size:
		for x in size:
			var i := y * size + x
			var t := w.terrain[i]
			var e := elev[i]
			if t == Terrain.GRASS:
				if n3.get_noise_2d(x, y) + (e - 0.25) * 0.5 > 0.2:
					t = Terrain.FOREST
					w.terrain[i] = t
			var hsh := (x * 73856093) ^ (y * 19349663) ^ (sd * 83492791)
			hsh = (hsh ^ (hsh >> 13)) & 0x7fffffff
			if t == Terrain.FOREST:
				# Pines on the heights, broadleaf lower down, a little bamboo.
				var roll := hsh % 100
				if roll < 6:
					w.nat[i] = 9 + hsh % 2
				elif roll < 6 + int(clampf(e * 90.0, 20.0, 75.0)):
					w.nat[i] = 1 + (hsh >> 4) % 4
				else:
					w.nat[i] = 5 + (hsh >> 4) % 4
			elif t == Terrain.ROCK:
				w.nat[i] = 1 + hsh % 6
			else:
				w.nat[i] = hsh % 251
			if t == Terrain.GRASS or t == Terrain.FOREST:
				var f := n4.get_noise_2d(x, y)
				w.fert[i] = 2 if f > 0.1 else (0 if f < -0.32 else 1)
			else:
				w.fert[i] = 0
	_fertile_banks(w)


## A river from the inland edge down to the sea, two to three tiles wide.
static func _carve_river(w: World, elev: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	var size := w.w
	var p := Vector2(rng.randf_range(size * 0.15, size * 0.5), 1.0)
	if rng.randf() < 0.5:
		p = Vector2(1.0, rng.randf_range(size * 0.15, size * 0.5))
	var ang := PI * 0.25
	var wobble := _noise(int(rng.randi() % 100000), 0.03, 2)
	for step in size * 4:
		var xi := int(p.x)
		var yi := int(p.y)
		if not w.inb(xi, yi):
			break
		if elev[yi * size + xi] < -0.02 and step > 6:
			break
		for j in range(-1, 2):
			for i in range(-1, 2):
				if absi(i) + absi(j) > 1 and (step % 3) != 0:
					continue
				var tx := xi + i
				var ty := yi + j
				if w.inb(tx, ty) and not Terrain.is_water(w.terrain[ty * size + tx]):
					w.terrain[ty * size + tx] = Terrain.RIVER
		ang = PI * 0.25 + wobble.get_noise_2d(p.x, p.y) * 1.25
		p += Vector2(cos(ang), sin(ang)) * 0.8


static func _fertile_banks(w: World) -> void:
	for y in w.h:
		for x in w.w:
			if w.terrain[y * w.w + x] != Terrain.RIVER:
				continue
			for j in range(y - 3, y + 4):
				for i in range(x - 3, x + 4):
					if w.inb(i, j):
						var t := w.terrain[j * w.w + i]
						if t == Terrain.GRASS or t == Terrain.FOREST:
							w.fert[j * w.w + i] = 2


## Breadth-first search over tiles. `passable` and `goal` take (x, y). Returns the path
## from `from` to the first goal tile reached, or [] when there is none.
static func bfs(w: World, from: Vector2i, passable: Callable, goal: Callable, limit: int = 1 << 30) -> Array[Vector2i]:
	var size := w.w
	var parent := PackedInt32Array()
	parent.resize(w.w * w.h)
	parent.fill(-2)
	var queue: Array[int] = [from.y * size + from.x]
	parent[queue[0]] = -1
	var head := 0
	var found := -1
	while head < queue.size() and head < limit:
		var cur: int = queue[head]
		head += 1
		var cx := cur % size
		var cy := cur / size
		if goal.call(cx, cy):
			found = cur
			break
		for d in AtlasLayout.DIRS:
			var tx := cx + d.x
			var ty := cy + d.y
			if not w.inb(tx, ty):
				continue
			var ti := ty * size + tx
			if parent[ti] != -2:
				continue
			if not passable.call(tx, ty) and not goal.call(tx, ty):
				continue
			parent[ti] = cur
			queue.append(ti)
	var path: Array[Vector2i] = []
	if found < 0:
		return path
	var k := found
	while k >= 0:
		path.append(Vector2i(k % size, k / size))
		k = parent[k]
	path.reverse()
	return path


## Picks the founding site: open land with the sea close by, not hugging the map edge.
static func find_start(w: World) -> Vector2i:
	var size := w.w
	var land := PackedInt32Array()
	var sea := PackedInt32Array()
	land.resize((size + 1) * (size + 1))
	sea.resize((size + 1) * (size + 1))
	for y in size:
		for x in size:
			var t := w.terrain[y * size + x]
			var l := 1 if (t == Terrain.GRASS or t == Terrain.SAND or t == Terrain.FOREST) else 0
			var s := 1 if (t == Terrain.SHALLOW or t == Terrain.DEEP) else 0
			var i := (y + 1) * (size + 1) + x + 1
			land[i] = l + land[i - 1] + land[i - size - 1] - land[i - size - 2]
			sea[i] = s + sea[i - 1] + sea[i - size - 1] - sea[i - size - 2]
	var best := Vector2i(size / 2, size / 2)
	var best_score := -1.0e9
	var margin := 16
	for y in range(margin, size - margin, 2):
		for x in range(margin, size - margin, 2):
			var t := w.terrain[y * size + x]
			if not Terrain.is_land(t) or t == Terrain.ROCK:
				continue
			var l := _sat(land, size, x - 8, y - 8, x + 8, y + 8)
			var s := _sat(sea, size, x - 11, y - 11, x + 11, y + 11)
			if l < 230:
				continue
			var centre := Vector2(x - size * 0.5, y - size * 0.5).length()
			var score := l + minf(s, 90.0) * 1.2 - centre * 0.5
			if s < 10:
				score -= 120.0
			if score > best_score:
				best_score = score
				best = Vector2i(x, y)
	return best


static func _sat(t: PackedInt32Array, size: int, x0: int, y0: int, x1: int, y1: int) -> int:
	x0 = clampi(x0, 0, size - 1)
	y0 = clampi(y0, 0, size - 1)
	x1 = clampi(x1, 0, size - 1)
	y1 = clampi(y1, 0, size - 1)
	var s := size + 1
	return t[(y1 + 1) * s + x1 + 1] - t[y0 * s + x1 + 1] - t[(y1 + 1) * s + x0] + t[y0 * s + x0]
