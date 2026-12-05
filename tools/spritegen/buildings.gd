class_name SpriteCatalog
extends RefCounted
## What gets drawn: every object sprite of the game, as a list of entries
##   { name, n (footprint in tiles), head (pixels of headroom), fn (Callable(canvas, style, variant)),
##     variants, flat (drawn on the ground layer, no outline/shadow) }.
## Sprite names are `<name>_<variant>`.

const T := 32.0


static func entries() -> Array[Dictionary]:
	var e: Array[Dictionary] = []
	# Nature
	e.append({"name": "pine", "n": 1, "head": 56, "fn": _pines, "variants": 4, "nature": true})
	e.append({"name": "tree", "n": 1, "head": 52, "fn": _trees, "variants": 4, "nature": true})
	e.append({"name": "bamboo", "n": 1, "head": 44, "fn": _bamboo, "variants": 2, "nature": true})
	e.append({"name": "mount", "n": 1, "head": 78, "fn": _mount, "variants": 6, "nature": true})
	e.append({"name": "rocks", "n": 1, "head": 24, "fn": _rocks, "variants": 3, "nature": true})
	# Housing
	e.append({"name": "house1", "n": 1, "head": 34, "fn": _house1, "variants": 3})
	e.append({"name": "house2", "n": 1, "head": 38, "fn": _house2, "variants": 3})
	e.append({"name": "house3", "n": 1, "head": 42, "fn": _house3, "variants": 3})
	e.append({"name": "lot", "n": 1, "head": 12, "fn": _lot, "variants": 2})
	# Public and commerce
	e.append({"name": "well", "n": 1, "head": 34, "fn": _well, "variants": 1})
	e.append({"name": "market", "n": 2, "head": 46, "fn": _market, "variants": 1})
	e.append({"name": "office", "n": 3, "head": 60, "fn": _office, "variants": 1})
	e.append({"name": "granary", "n": 2, "head": 48, "fn": _granary, "variants": 1})
	e.append({"name": "warehouse", "n": 2, "head": 46, "fn": _warehouse, "variants": 1})
	e.append({"name": "garden", "n": 1, "head": 34, "fn": _garden, "variants": 2})
	# Food and industry
	e.append({"name": "paddy", "n": 3, "head": 10, "fn": _paddy, "variants": 4, "flat": true})
	e.append({"name": "field", "n": 3, "head": 10, "fn": _field, "variants": 4, "flat": true})
	e.append({"name": "farmhut", "n": 1, "head": 34, "fn": _farmhut, "variants": 1})
	e.append({"name": "fishery", "n": 2, "head": 40, "fn": _fishery, "variants": 1})
	e.append({"name": "lumber", "n": 2, "head": 50, "fn": _lumber, "variants": 1})
	e.append({"name": "quarry", "n": 2, "head": 44, "fn": _quarry, "variants": 1})
	# Port
	e.append({"name": "dock", "n": 2, "head": 44, "fn": _dock, "variants": 1})
	e.append({"name": "bridge", "n": 1, "head": 16, "fn": _bridge, "variants": 2})
	# Ships (variant 0 heads along x, 1 along y)
	e.append({"name": "boat", "n": 1, "head": 30, "fn": _boat, "variants": 2, "ship": true})
	e.append({"name": "ship", "n": 1, "head": 60, "fn": _ship, "variants": 2, "ship": true})
	return e


# ---------------------------------------------------------------------------------------
# Nature
# ---------------------------------------------------------------------------------------

static func _pines(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var n := 2 + (v % 2)
	for i in n:
		var x := Kit.rr(c.sd, 100 + i, 7.0, 25.0)
		var y := Kit.rr(c.sd, 110 + i, 7.0, 25.0)
		Kit.pine(c, st, x, y, Kit.rr(c.sd, 120 + i, 30.0, 44.0), c.sd + i * 7)
	Kit.bush(c, st, Kit.rr(c.sd, 130, 6.0, 26.0), Kit.rr(c.sd, 131, 6.0, 26.0), 3.2, c.sd)


static func _trees(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var n := 2 + (v % 2)
	for i in n:
		var x := Kit.rr(c.sd, 100 + i, 7.0, 25.0)
		var y := Kit.rr(c.sd, 110 + i, 7.0, 25.0)
		Kit.tree(c, st, x, y, Kit.rr(c.sd, 120 + i, 26.0, 38.0), c.sd + i * 5, (i + v) % 3 == 0)
	if v % 2 == 0:
		Kit.bush(c, st, Kit.rr(c.sd, 130, 6.0, 26.0), Kit.rr(c.sd, 131, 6.0, 26.0), 3.6, c.sd)


static func _bamboo(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.bamboo(c, st, 11.0, 12.0, 34.0, c.sd)
	Kit.bamboo(c, st, 22.0, 21.0, 30.0, c.sd + 3)


static func _mount(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var hgt := [34.0, 46.0, 58.0, 40.0, 66.0, 50.0][v % 6] as float
	Kit.peak(c, st, 16.0, 16.0, 23.0, hgt, c.sd)
	if v % 2 == 1:
		Kit.peak(c, st, 24.0, 9.0, 13.0, hgt * 0.6, c.sd + 9)
	if v % 3 != 0:
		Kit.pine(c, st, Kit.rr(c.sd, 3, 20.0, 28.0), Kit.rr(c.sd, 4, 22.0, 28.0), 20.0, c.sd)


static func _rocks(c: IsoCanvas, st: Dictionary, v: int) -> void:
	for i in 2 + v:
		Kit.boulder(c, st, Kit.rr(c.sd, i, 8.0, 24.0), Kit.rr(c.sd, i + 10, 8.0, 24.0), Kit.rr(c.sd, i + 20, 3.5, 7.0), c.sd + i)


# ---------------------------------------------------------------------------------------
# Housing (tier 1-3 are single-tile plots)
# ---------------------------------------------------------------------------------------

static func _lot(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 4, 4, 28, 28, st["dirt"], 3.0)
	for i in 4:
		var x := 6.0 if i % 2 == 0 else 26.0
		var y := 6.0 if i < 2 else 26.0
		c.post(x, y, 0.0, 5.0, st["wood_light"])
	c.line3(Vector3(6, 26, 4), Vector3(26, 26, 4), (st["sack"] as Mat).ramp[4])
	c.line3(Vector3(26, 6, 4), Vector3(26, 26, 4), (st["sack"] as Mat).ramp[3])
	if v == 1:
		Kit.logs(c, st, 10, 12, 3, 12.0)
	else:
		Kit.stone_blocks(c, st, 11, 12, 3, c.sd)


static func _house1(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 3, 3, 29, 29, st["dirt"], 3.0)
	match v:
		0:
			Kit.hall(c, st, 8, 8, 23, 22, {"base": 1.0, "wall": 7.0, "rise": 11.0, "eave": 3.0, "p": 2.3, "door_l": [[5, 9]], "door_mat": "door"})
			Kit.jar(c, st, 26, 25)
			Kit.jar(c, st, 26.5, 21, 0.8)
		1:
			Kit.hall(c, st, 9, 7, 23, 22, {"base": 1.0, "wall": 7.0, "rise": 10.0, "eave": 3.0, "p": 2.3, "door_r": [[5, 9]], "door_mat": "door", "old": true})
			Kit.logs(c, st, 3, 24, 3, 7.0)
		_:
			Kit.hall(c, st, 7, 9, 22, 22, {"base": 1.0, "wall": 6.5, "rise": 10.0, "eave": 3.0, "p": 2.2, "door_l": [[4, 8]], "door_mat": "door"})
			Kit.hall(c, st, 22, 17, 28, 24, {"base": 0.0, "wall": 5.0, "rise": 5.0, "eave": 1.5, "p": 2.2, "old": true})
			Kit.bush(c, st, 5, 26, 2.6, c.sd)


static func _house2(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.4)
	match v:
		0:
			Kit.hall(c, st, 5, 6, 27, 19, {"base": 2.0, "wall": 10.0, "door_l": [[3, 7], [13, 18]], "win_r": [[4, 8]]})
			Kit.stone_wall(c, st, 2, 2, 30, 30, [2], 4.0, [2, 10.0, 17.0])
			Kit.jars(c, st, 22, 24, 3, c.sd)
		1:
			Kit.hall(c, st, 7, 4, 20, 27, {"base": 2.0, "wall": 10.0, "door_r": [[4, 8], [14, 19]], "win_l": [[4, 8]], "old": true})
			Kit.fence(c, st, 30, 3, 30, 29)
			Kit.jars(c, st, 23, 6, 2, c.sd)
			Kit.sack(c, st, 25, 22)
		_:
			Kit.hall(c, st, 4, 5, 22, 17, {"base": 2.0, "wall": 10.0, "door_l": [[3, 7], [11, 15]]})
			Kit.hall(c, st, 21, 15, 28, 27, {"base": 1.0, "wall": 7.0, "rise": 8.0, "eave": 2.2, "axis": 1, "door_l": [[2, 5]], "door_mat": "door", "old": true})
			Kit.stone_wall(c, st, 2, 2, 30, 30, [3], 4.0)
			Kit.jars(c, st, 6, 23, 4, c.sd)


static func _house3(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.0)
	match v:
		0:
			Kit.hall(c, st, 5, 6, 27, 20, {"roof": "tile", "walls": "plaster", "base": 3.0, "wall": 11.0, "door_l": [[3, 7], [13, 18]], "win_r": [[4, 9]]})
			Kit.stone_wall(c, st, 1, 1, 31, 31, [2, 1], 5.0, [2, 11.0, 18.0])
			Kit.jars(c, st, 23, 24, 2, c.sd)
		1:
			Kit.hall(c, st, 7, 4, 21, 27, {"roof": "tile", "walls": "plaster", "base": 3.0, "wall": 11.0, "door_r": [[4, 9], [15, 20]], "win_l": [[4, 9]]})
			Kit.stone_wall(c, st, 1, 1, 31, 31, [2, 1], 5.0, [1, 10.0, 17.0])
			Kit.bush(c, st, 26, 7, 2.8, c.sd)
		_:
			Kit.hall(c, st, 4, 5, 24, 17, {"roof": "tile", "walls": "plaster", "base": 3.0, "wall": 11.0, "door_l": [[3, 7], [12, 17]]})
			Kit.hall(c, st, 20, 16, 28, 28, {"roof": "tile", "walls": "plaster", "base": 2.0, "wall": 9.0, "rise": 9.0, "eave": 3.0, "axis": 1, "door_l": [[2, 6]]})
			Kit.stone_wall(c, st, 1, 1, 31, 31, [3], 5.0)
			Kit.jars(c, st, 6, 23, 3, c.sd)


# ---------------------------------------------------------------------------------------
# Public and commerce
# ---------------------------------------------------------------------------------------

static func _well(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 4, 4, 28, 28, st["dirt"], 3.0)
	c.cyl(16, 16, 6.0, 0.0, 4.6, st["stone"], st["stone"], true)
	c.cyl(16, 16, 4.0, 0.0, 4.8, st["water_still"], st["water_still"])
	for p in [Vector2(9, 9), Vector2(23, 9), Vector2(9, 23), Vector2(23, 23)]:
		c.post(p.x, p.y, 0.0, 15.0, st["wood_dark"], true)
	var rp: Dictionary = (st["roof_thatch"] as Dictionary).duplicate()
	rp.merge({"mat": st["thatch"], "eave": st["thatch_edge"], "p": 2.4}, true)
	c.roof(6, 6, 26, 26, 14.0, 22.0, rp)
	c.line3(Vector3(16, 16, 14), Vector3(16, 16, 6), (st["sack"] as Mat).ramp[3])
	c.cyl(25, 26, 1.6, 0.0, 2.6, st["wood"], st["wood_dark"])


static func _market(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	Kit.hall(c, st, 16, 8, 48, 28, {"walls": "open", "roof": "tile", "base": 1.6, "wall": 12.0, "rise": 13.0})
	Kit.sacks(c, st, 22, 14, 6)
	Kit.crate(c, st, 38, 13, 5.0)
	Kit.crate(c, st, 39, 20, 4.0)
	Kit.stall(c, st, 5, 38, 21, 50, st["cloth_a"])
	Kit.goods(c, st, 7, 41, 20, 48, c.sd)
	Kit.stall(c, st, 25, 42, 41, 54, st["cloth_b"])
	Kit.goods(c, st, 27, 45, 40, 52, c.sd + 1)
	Kit.stall(c, st, 45, 38, 59, 50, st["cloth_d"])
	Kit.goods(c, st, 47, 41, 58, 48, c.sd + 2)
	Kit.jars(c, st, 52, 12, 5, c.sd)
	Kit.barrel(c, st, 8, 30)
	Kit.barrel(c, st, 12, 31)
	Kit.banner(c, st, 9, 9, 24.0, st["cloth_a"])


static func _office(c: IsoCanvas, st: Dictionary, v: int) -> void:
	# Walled government compound: main hall on a stone terrace, two wings, a roofed gate.
	Kit.yard(c, 3, 3, 93, 93, st["dirt"], 1.5)
	c.box(4, 4, 0, 92, 6, 7.0, st["plaster"], st["tile"], false)
	c.box(4, 4, 0, 6, 92, 7.0, st["plaster"], st["tile"], false)
	Kit.hall(c, st, 22, 12, 74, 34, {"roof": "tile", "walls": "plaster", "paint": true, "base": 5.0, "wall": 14.0, "rise": 16.0, "eave": 5.5, "door_l": [[8, 15], [21, 31], [37, 44]], "win_r": [[5, 10], [13, 18]]})
	c.box(40, 35.5, 0, 56, 41, 2.5, st["stone"], null, false)
	Kit.hall(c, st, 10, 46, 28, 76, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 3.0, "wall": 11.0, "rise": 11.0, "door_r": [[5, 10], [18, 24]]})
	Kit.hall(c, st, 68, 46, 86, 76, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 3.0, "wall": 11.0, "rise": 11.0, "door_r": [[5, 10], [18, 24]], "win_l": [[5, 12]]})
	# Near walls, lower so the courtyard stays visible.
	c.box(90, 4, 0, 92, 92, 6.0, st["plaster"], st["tile"], false)
	c.box(4, 90, 0, 38, 92, 6.0, st["plaster"], st["tile"], false)
	c.box(58, 90, 0, 92, 92, 6.0, st["plaster"], st["tile"], false)
	Kit.hall(c, st, 39, 84, 57, 92, {"roof": "tile", "walls": "wood", "paint": true, "base": 1.5, "wall": 11.0, "rise": 9.0, "eave": 3.5, "door_l": [[5, 13]], "door_mat": "door"})
	Kit.banner(c, st, 36, 62, 34.0, st["flag"])
	Kit.banner(c, st, 60, 62, 34.0, st["cloth_a"])
	Kit.pine(c, st, 80, 82, 26.0, c.sd)
	Kit.stone_blocks(c, st, 44, 56, 1, c.sd)


static func _granary(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	# Raised-floor storehouses keep grain dry.
	for p in [Vector2(10, 10), Vector2(40, 10), Vector2(10, 32), Vector2(40, 32), Vector2(25, 10), Vector2(25, 32)]:
		c.cyl(p.x, p.y, 1.4, 0.0, 4.0, st["stone"])
	c.box(8, 8, 4.0, 42, 34, 5.5, st["wood_dark"], null, true)
	Kit.hall(c, st, 9, 9, 41, 33, {"walls": "wood_h", "base": 0.0, "wall": 12.0, "rise": 13.0, "door_l": [[13, 19]], "door_mat": "door"})
	Kit.hall(c, st, 44, 36, 58, 56, {"walls": "wood_h", "base": 2.0, "wall": 9.0, "rise": 9.0, "axis": 1, "door_l": [[4, 9]], "door_mat": "door", "old": true})
	Kit.sacks(c, st, 12, 42, 8)
	Kit.sacks(c, st, 28, 46, 5)
	Kit.jars(c, st, 46, 12, 4, c.sd)
	c.line3(Vector3(22, 34, 0), Vector3(22, 34, 5.5), (st["wood_light"] as Mat).ramp[4])
	c.line3(Vector3(26, 34, 0), Vector3(26, 34, 5.5), (st["wood_light"] as Mat).ramp[4])


static func _warehouse(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 3.0)
	Kit.hall(c, st, 8, 8, 46, 30, {"roof": "tile", "walls": "wood", "base": 2.5, "wall": 13.0, "rise": 13.0, "door_l": [[8, 16], [24, 32]], "door_mat": "door"})
	Kit.crate(c, st, 10, 40, 6.0)
	Kit.crate(c, st, 17, 41, 5.0)
	Kit.crate(c, st, 12, 48, 5.0)
	Kit.crate(c, st, 12, 41, 4.0, 5.0)
	Kit.barrel(c, st, 26, 42)
	Kit.barrel(c, st, 31, 43)
	Kit.barrel(c, st, 28, 48)
	Kit.sacks(c, st, 38, 42, 7)
	Kit.logs(c, st, 50, 10, 4, 16.0, false)
	Kit.jars(c, st, 50, 34, 3, c.sd)


static func _garden(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["moss"], 2.5)
	if v == 0:
		# Small pond with a stone edge.
		var x := 7.0
		while x <= 20.0:
			var y := 12.0
			while y <= 26.0:
				var dx := (x - 13.5) / 6.5
				var dy := (y - 19.0) / 7.0
				var r := dx * dx + dy * dy
				if r < 1.0:
					c.plot_mat(x, y, 0.2, st["water_still"] if r < 0.72 else st["stone"], c.lit(IsoCanvas.NZ) - 0.05)
				y += 0.5
			x += 0.5
		Kit.pine(c, st, 23, 9, 24.0, c.sd)
		Kit.boulder(c, st, 22, 22, 3.2, c.sd)
		Kit.bush(c, st, 8, 7, 2.6, c.sd)
	else:
		Kit.tree(c, st, 10, 11, 26.0, c.sd, true)
		Kit.bush(c, st, 22, 9, 3.0, c.sd)
		Kit.bush(c, st, 9, 24, 2.6, c.sd + 1)
		c.cyl(22, 22, 1.6, 0.0, 6.0, st["stone"])
		c.box(20, 20, 6.0, 24, 24, 8.5, st["stone"], null, false)
		c.cyl(22, 22, 2.6, 8.5, 10.0, st["stone"])


# ---------------------------------------------------------------------------------------
# Food and industry
# ---------------------------------------------------------------------------------------

static func _crop_rows(c: IsoCanvas, x0: float, y0: float, x1: float, y1: float, m: Mat, hgt: float, gap_x: float, gap_y: float, fill: float) -> void:
	var x := x0
	var k := 0
	while x <= x1:
		var y := y0
		while y <= y1:
			k += 1
			if Mat.hash2(int(x * 2.0), int(y * 2.0), c.sd) < fill:
				var hh := hgt * (0.7 + Mat.hash2(k, 3, c.sd) * 0.5)
				var z := 0.6
				while z <= hh:
					c.plot_mat(x, y, z, m, c.lit(IsoCanvas.NZ) - 0.2 + z / maxf(1.0, hh) * 0.2)
					z += 0.7
			y += gap_y
		x += gap_x


## Rice paddy. Variant = growth stage: 0 flooded, 1 seedlings, 2 green, 3 ripe.
static func _paddy(c: IsoCanvas, st: Dictionary, v: int) -> void:
	c.ground(0.5, 0.5, 95.5, 95.5, st["dirt_dark"], 0.1)
	for qx in 2:
		for qy in 2:
			var x0 := 3.0 + qx * 47.0
			var y0 := 3.0 + qy * 47.0
			c.ground(x0, y0, x0 + 43.0, y0 + 43.0, st["paddy_water"], 0.3, 0.0)
			match v:
				1:
					_crop_rows(c, x0 + 2, y0 + 2, x0 + 41, y0 + 41, st["crop_young"], 1.6, 4.0, 3.0, 0.9)
				2:
					_crop_rows(c, x0 + 2, y0 + 2, x0 + 41, y0 + 41, st["crop_green"], 3.4, 3.0, 2.0, 0.95)
				3:
					_crop_rows(c, x0 + 2, y0 + 2, x0 + 41, y0 + 41, st["crop_gold"], 4.2, 3.0, 2.0, 0.97)


## Dry field with furrows. Variant = growth stage.
static func _field(c: IsoCanvas, st: Dictionary, v: int) -> void:
	c.ground(1.0, 1.0, 95.0, 95.0, st["soil"], 0.2)
	match v:
		1:
			_crop_rows(c, 4, 4, 92, 92, st["crop_young"], 1.8, 4.0, 4.0, 0.85)
		2:
			_crop_rows(c, 4, 4, 92, 92, st["crop_green"], 3.6, 4.0, 3.0, 0.92)
		3:
			_crop_rows(c, 4, 4, 92, 92, st["crop_gold"], 4.6, 4.0, 3.0, 0.95)


static func _farmhut(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 3, 3, 29, 29, st["dirt"], 3.0)
	Kit.hall(c, st, 6, 7, 22, 20, {"base": 1.0, "wall": 8.0, "rise": 10.0, "door_l": [[5, 10]], "door_mat": "door"})
	Kit.sacks(c, st, 22, 22, 4)
	c.line3(Vector3(26, 8, 0), Vector3(26, 8, 9), (st["wood_light"] as Mat).ramp[4])
	c.line3(Vector3(25, 8, 9), Vector3(28, 8, 9), (st["iron"] as Mat).ramp[4])


static func _fishery(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.5)
	Kit.hall(c, st, 8, 8, 30, 24, {"base": 1.5, "wall": 9.0, "door_l": [[6, 11]], "door_mat": "door", "win_r": [[4, 9]]})
	# Drying racks hung with fish.
	for k in 2:
		var ry := 34.0 + k * 10.0
		c.post(8, ry, 0.0, 9.0, st["wood_dark"])
		c.post(30, ry, 0.0, 9.0, st["wood_dark"])
		c.line3(Vector3(8, ry, 9), Vector3(30, ry, 9), (st["wood_light"] as Mat).ramp[4])
		var fx := 10.0
		while fx < 30.0:
			c.ellipsoid(Vector3(fx, ry, 6.6), Vector3(0.9, 0.9, 2.2), st["fish"])
			fx += 2.6
	Kit.boat(c, st, 46, 40, 24.0, 4.5, false, false)
	Kit.barrel(c, st, 36, 12)
	Kit.barrel(c, st, 41, 13)
	Kit.crate(c, st, 46, 10, 5.0)
	# Net spread to dry.
	c.quad(Vector3(34, 22, 0.3), Vector3(16, 0, 0), Vector3(0, 8, 0), Mat.hex("#8a7a5a", Mat.LATTICE, 2.0, 0.3, 0.0), IsoCanvas.NZ, 0.0, -0.1)


static func _lumber(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 3.5)
	Kit.hall(c, st, 8, 8, 34, 26, {"walls": "open", "base": 0.0, "wall": 12.0, "rise": 11.0})
	Kit.logs(c, st, 11, 12, 5, 18.0)
	Kit.logs(c, st, 40, 10, 6, 18.0, false)
	Kit.logs(c, st, 10, 40, 4, 20.0)
	for p in [Vector2(40, 40), Vector2(50, 46), Vector2(44, 52)]:
		c.cyl(p.x, p.y, 2.4, 0.0, 2.4, st["trunk"], st["wood_light"], true)
	c.line3(Vector3(47, 39, 2.4), Vector3(52, 38, 7.0), (st["wood_dark"] as Mat).ramp[4])
	c.line3(Vector3(51, 38, 7.0), Vector3(53.5, 38, 7.0), (st["iron"] as Mat).ramp[5])
	Kit.pine(c, st, 56, 56, 30.0, c.sd)


static func _quarry(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 1, 1, 63, 63, st["rock"], 3.0)
	Kit.peak(c, st, 20, 20, 19.0, 26.0, c.sd)
	Kit.peak(c, st, 40, 14, 11.0, 15.0, c.sd + 4)
	Kit.stone_blocks(c, st, 34, 34, 4, c.sd)
	Kit.stone_blocks(c, st, 48, 44, 2, c.sd + 1)
	# Lifting tripod.
	var top := Vector3(22, 48, 20)
	for p in [Vector3(14, 44, 0), Vector3(30, 44, 0), Vector3(22, 56, 0)]:
		c.line3(p, top, (st["wood_dark"] as Mat).ramp[4])
	c.line3(top, Vector3(22, 48, 6), (st["sack"] as Mat).ramp[3])
	c.box(19.5, 46, 2.5, 24.5, 50, 6.0, st["stone"], null, true)
	Kit.hall(c, st, 46, 22, 58, 32, {"base": 0.0, "wall": 7.0, "rise": 8.0, "eave": 2.5, "old": true, "door_l": [[3, 7]], "door_mat": "door"})


# ---------------------------------------------------------------------------------------
# Port
# ---------------------------------------------------------------------------------------

## Timber pier standing in shallow water.
static func _dock(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var x := 6.0
	while x <= 58.0:
		c.cyl(x, 62.0, 1.3, -3.0, 3.0, st["wood_dark"])
		c.cyl(62.0, x, 1.3, -3.0, 3.0, st["wood_dark"])
		x += 13.0
	c.box(1, 1, 2.0, 63, 63, 4.0, st["wood_dark"], st["deck"], false)
	Kit.hall(c, st, 6, 6, 30, 22, {"walls": "wood", "base": 4.0, "wall": 9.0, "rise": 10.0, "door_l": [[7, 13]], "door_mat": "door"})
	Kit.crate(c, st, 38, 8, 5.5, 4.0)
	Kit.crate(c, st, 45, 9, 4.5, 4.0)
	Kit.crate(c, st, 40, 15, 4.5, 4.0)
	c.cyl(12, 36, 2.3, 4.0, 9.0, st["wood"], st["wood_dark"])
	c.cyl(17, 38, 2.3, 4.0, 9.0, st["wood"], st["wood_dark"])
	Kit.sacks(c, st, 26, 34, 5)
	for p in [Vector2(60, 12), Vector2(60, 36), Vector2(60, 58), Vector2(36, 60), Vector2(12, 60)]:
		c.cyl(p.x, p.y, 1.5, 4.0, 9.0, st["wood_dark"], st["wood_light"])
	Kit.banner(c, st, 52, 52, 30.0, st["flag"])
	c.occluders.clear()


## Wooden bridge segment. Variant 0 runs along x, 1 along y.
static func _bridge(c: IsoCanvas, st: Dictionary, v: int) -> void:
	if v == 0:
		c.box(0, 8, 2.0, 32, 24, 4.0, st["wood_dark"], st["deck"], false)
		for x in [4.0, 16.0, 28.0]:
			c.cyl(x, 24.0, 1.2, -3.0, 2.0, st["wood_dark"])
			c.post(x, 24.0, 4.0, 8.0, st["wood_dark"])
			c.post(x, 8.0, 4.0, 8.0, st["wood_dark"])
		c.line3(Vector3(0, 24, 7.5), Vector3(32, 24, 7.5), (st["wood"] as Mat).ramp[4])
		c.line3(Vector3(0, 8, 7.5), Vector3(32, 8, 7.5), (st["wood"] as Mat).ramp[3])
	else:
		c.box(8, 0, 2.0, 24, 32, 4.0, st["wood_dark"], st["deck"], false)
		for y in [4.0, 16.0, 28.0]:
			c.cyl(24.0, y, 1.2, -3.0, 2.0, st["wood_dark"])
			c.post(24.0, y, 4.0, 8.0, st["wood_dark"])
			c.post(8.0, y, 4.0, 8.0, st["wood_dark"])
		c.line3(Vector3(24, 0, 7.5), Vector3(24, 32, 7.5), (st["wood"] as Mat).ramp[4])
		c.line3(Vector3(8, 0, 7.5), Vector3(8, 32, 7.5), (st["wood"] as Mat).ramp[3])


static func _boat(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.boat(c, st, 16, 16, 20.0, 4.0, v == 0, false)
	c.occluders.clear()


static func _ship(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.boat(c, st, 16, 16, 40.0, 7.5, v == 0, true)
	Kit.crate(c, st, 14 + (6 if v == 0 else 0), 14 + (0 if v == 0 else 6), 3.5, 1.2)
	c.occluders.clear()
