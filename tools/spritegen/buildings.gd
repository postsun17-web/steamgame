class_name SpriteCatalog
extends RefCounted
## What gets drawn: every object sprite of the game, as a list of entries
##   { name, n (footprint in tiles), head (pixels of headroom), fn (Callable(canvas, style, variant)),
##     variants, flat (drawn on the ground layer, no outline/shadow) }.
## Sprite names are `<name>_<variant>`.

const T := 32.0
const PeriodHomes := preload("res://tools/spritegen/period_homes.gd")


## Korean residences grow around an open yard. The last tier has a raised
## timber pavilion at the pond and a separate, lower residential wing.
static func _house6(c: IsoCanvas, st: Dictionary, v: int) -> void:
	if _regional_home(c, st, v, 6):
		return
	Kit.yard(c, 2, 2, 62, 62, st["moss"], 1.5)
	Kit.yard(c, 6, 26, 34, 57, st["dirt"], 2.0)
	Kit.stone_wall(c, st, 1, 1, 63, 63, [0,1,2,3], 6, [2,17,29])
	Kit.hall(c, st, 7, 9, 22, 46, {"axis":1,"roof":"tile","walls":"plaster","base":4,"wall":13,"rise":14,"door_r":[[3,9],[13,20],[25,33]]})
	Kit.hall(c, st, 14, 54, 31, 61, {"roof":"tile","walls":"open","rise":8,"wall":10,"eave":3})
	Kit.jars(c, st, 8, 52, 4, c.sd)
	Kit.yard(c, 32, 27, 59, 54, st["stone"], 2, 0.2)
	Kit.yard(c, 33, 28, 58, 53, st["water_still"], 1.6, 0.4)
	for x in [28,42,56]:
		for y in [8,19,30]:
			c.cyl(x,y,1.7,0,4,st["stone"])
			c.post(x,y,4,16,st["wood_dark"],true)
	c.box(26,6,15,58,32,17,st["wood_dark"],st["deck"],false)
	for x in range(27,58,5):
		c.post(x,32,17,22,st["red"])
	for z in [19,22]:
		c.box(26,31,z,58,32,z+1,st["red"],null,false)
		c.box(57,6,z,58,32,z+1,st["red"],null,false)
	for x in [28,37,47,56]:
		for y in [8,29]:
			c.post(x,y,17,33,st["red"],true)
	c.box(27,7,31,57,30,34,st["green"],null,false)
	_tile_roof(c,st,21,1,63,36,33,51+int(st.era),0,false,true)
	for i in 6:
		c.box(24+i,32,0,25+i,40,2+i*2,st["stone"])
	Kit.pine(c,st,54-v*14,53,31+v*4,c.sd)
	_stone_lantern(c,st,35+v*17,55)
	Kit.boulder(c,st,45,55,3,c.sd)


static func _regional_home(c: IsoCanvas, st: Dictionary, v: int, t: int) -> bool:
	if PeriodHomes.draw(c, st, v, t):
		return true
	if st.nation == "korea":
		return false
	var edge := 62 if t >= 4 else 30
	Kit.yard(c,2,2,edge,edge,st["dirt"],2)
	if st.nation == "china":
		_courtyard(c,st,v,t)
	else:
		_shop_house(c,st,v,t)
	return true


## From a single earth-walled bay to paired wings, a gatehouse and a
## double-eaved reception hall. Keep the axial path clear of the side bays.
static func _courtyard(c: IsoCanvas, st: Dictionary, v: int, t: int) -> void:
	var era := int(st.era)
	if t == 1:
		Kit.hall(c,st,5,7+v,25,16+v,{"roof":"tile","walls":"mud","eave":1.6,"rise":5,"base":1,"wall":7,"door_l":[[8,12]],"door_mat":"door"})
		Kit.jars(c,st,6,21,2+v,c.sd)
		Kit.fence(c,st,28,6,28,26)
		return
	if t <= 3:
		Kit.hall(c,st,5,4,25,15,{"roof":"tile_hip" if t==3 else "tile","walls":"plaster","wall":10 if t==2 else 15+era,"rise":9 if t==2 else 13,"paint":t==3,"eave":3,"door_l":[[7,13]],"win_r":[[3,8]]})
		Kit.stone_wall(c,st,1,1,30,30,[0,1,2,3],4+era,[2,12,19])
		if t == 3:
			for x in [4,21]:
				Kit.hall(c,st,x,17,x+6,26,{"axis":1,"roof":"tile","eave":1.6,"wall":8,"rise":6,"paint":true,"walls":"plaster"})
			Kit.hall(c,st,11,26,20,30,{"roof":"tile","eave":2,"rise":5,"wall":8,"walls":"open","paint":true})
		else:
			Kit.bush(c,st,24,23,3.5,c.sd)
		Kit.jar(c,st,9+v,20+v)
		return
	Kit.stone_wall(c,st,1,1,63,63,[0,1,2,3],5+era,[2,26,38])
	c.box(27,20,0,37,61,0.5,st["stone"])
	var height := 13 if t == 4 else (22 if t == 5 else 34)
	Kit.hall(c,st,8,7,56,23,{"roof":"tile_hip","base":3+2*(t-4),"wall":height+era,"rise":11+3*(t-4),"paint":true,"walls":"plaster","door_l":[[5,11],[19,29],[37,43]],"win_r":[[4,12]]})
	if t == 6:
		_tile_roof(c,st,1,1,63,31,21,31,0,true,true)
	for x in [6,45]:
		Kit.hall(c,st,x,28,x+13,51,{"roof":"tile","axis":1,"walls":"plaster","wall":9+3*(t-4),"rise":8+2*(t-4),"eave":3,"paint":true,"win_r":[[4,9],[14,19]]})
		if t == 5:
			Kit.hall(c,st,x,27,x+13,40,{"roof":"tile_hip","walls":"plaster","wall":19,"rise":13,"eave":4,"paint":true,"win_l":[[3,10]]})
		if t == 6:
			Kit.hall(c,st,x,46,x+13,58,{"roof":"tile_hip","walls":"plaster","wall":24,"rise":12,"eave":4,"paint":true,"win_l":[[3,10]]})
		Kit.bush(c,st,x+7,55,3+v,c.sd)
	if t >= 5:
		Kit.hall(c,st,21,51,43,60,{"roof":"tile","walls":"open","paint":true,"wall":15+era,"rise":11,"eave":4})
		for x in [21,43]:
			c.cyl(x,61,1.8,9,13,st["red"])
			c.cyl(x,61,1,8,9,st["tile_ridge"])
	else:
		Kit.hall(c,st,26,56,38,61,{"roof":"tile","walls":"open","paint":true,"wall":7,"rise":5,"eave":2})
	Kit.tree(c,st,22+v*20,35,15+era,c.sd,true)


## Deep timber shops have a projecting first-floor canopy, vertical
## shutters and a split curtain. White storehouses sit behind the street.
static func _machiya(c: IsoCanvas, st: Dictionary, x: int, y: int, w: int, end: int, h: int, cloth: Mat) -> void:
	Kit.hall(c,st,x,y,x+w,end,{"axis":1,"roof":"tile","walls":"wood","base":2,"wall":h,"rise":w*0.65,"eave":2.5,"door_l":[[3,w-3]],"win_r":[[3,8],[11,16]]})
	c.box(x-1,end,0,x+w+1,end+5,2,st["wood_dark"],st["deck"],false)
	for a in range(1,w,3):
		c.box(x+a,end,2,x+a+1,end+1,h,st["wood_dark"],null,false)
	if h >= 17:
		c.box(x-1,y,10,x+w+3,end+1,12,st["wood_dark"],null,false)
		c.box(x+w,y,12,x+w+1,end,h-1,st["plaster"],null,false)
		for b in range(y+1,end,4):
			c.box(x+w,b,12,x+w+2,b+1,h,st["wood_dark"],null,false)
	Kit.stall(c,st,x-1,end,x+w+1,end+5,cloth,10)
	for a in range(1,w-1,4):
		c.box(x+a,end+4,6,x+a+3,end+5,10,cloth,null,false)


static func _shop_house(c: IsoCanvas, st: Dictionary, v: int, t: int) -> void:
	var era := int(st.era)
	if t == 1:
		Kit.hall(c,st,9+v,5,20+v,23,{"roof":"thatch","axis":1,"walls":"wood","base":1,"wall":5,"rise":11,"eave":2,"door_l":[[3,8]]})
		Kit.logs(c,st,24,10,3,9,false)
		return
	if t <= 3:
		_machiya(c,st,5+v,5,14 if t==2 else 18,24,10+era if t==2 else 21+era,st["cloth_b"])
		Kit.barrel(c,st,26,26)
		if t == 3:
			Kit.banner(c,st,3,26,19,st["cloth_a"])
		return
	Kit.fence(c,st,2,3,2,57)
	if t == 4:
		_machiya(c,st,6,8,18,55,14+era,st["cloth_b"])
		_machiya(c,st,28,22,16,55,11+era,st["cloth_d"])
		Kit.pine(c,st,53,16+v*9,22,c.sd)
		Kit.logs(c,st,49,42,5,10)
	else:
		# Fireproof storehouse with continuous white plaster and a dark skirt.
		var h := 28 + (t-5)*8
		c.box(6,6,0,29,31,h,st["plaster"])
		c.box(5,5,0,30,32,7,st["wood_dark"])
		for y in [10,20]:
			c.box(29,y,h-10,30,y+6,h-4,st["wood_dark"],null,false)
		c.box(13,31,4,22,32,15,st["door"],null,false)
		for x in [10,20]:
			c.box(x,31,h-9,x+5,32,h-4,st["wood_dark"],null,false)
		c.box(5,31,15,30,34,17,st["tile"],null,false)
		_tile_roof(c,st,2,2,33,35,h,h+13,1)
		_machiya(c,st,36,6+v*3,20,54,19+era if t==5 else 27+era,st["cloth_b"])
		if t == 5:
			Kit.pine(c,st,11,43,26,c.sd)
			Kit.boulder(c,st,18,47,4,c.sd)
			Kit.fence(c,st,3,56,25,56)
		else:
			_machiya(c,st,7,37,22,56,18+era,st["cloth_a"])
			_tile_roof(c,st,32,2,60,57,16,24,1)
			Kit.banner(c,st,32,57,26,st["cloth_d"])
	Kit.barrel(c,st,59,52)
	Kit.crate(c,st,58,42+v*3)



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
	e.append({"name": "warship", "n": 1, "head": 64, "fn": _warship, "variants": 2, "ship": true})
	# Later housing tiers (2x2 manors)
	e.append({"name": "house4", "n": 2, "head": 50, "fn": _house4, "variants": 2})
	e.append({"name": "house5", "n": 2, "head": 58, "fn": _house5, "variants": 2})
	e.append({"name": "house6", "n": 2, "head": 66, "fn": _house6, "variants": 2})
	# City management buildings
	e.append({"name": "orchard", "n": 2, "head": 44, "fn": _orchard, "variants": 3})
	e.append({"name": "ranch", "n": 3, "head": 40, "fn": _ranch, "variants": 1})
	e.append({"name": "fishmarket", "n": 2, "head": 40, "fn": _fishmarket, "variants": 1})
	e.append({"name": "foodstore", "n": 2, "head": 48, "fn": _foodstore, "variants": 1})
	e.append({"name": "ironmine", "n": 2, "head": 48, "fn": _ironmine, "variants": 1})
	e.append({"name": "smithy", "n": 2, "head": 52, "fn": _smithy, "variants": 1})
	e.append({"name": "carpentry", "n": 2, "head": 46, "fn": _carpentry, "variants": 1})
	e.append({"name": "pottery", "n": 2, "head": 46, "fn": _pottery, "variants": 1})
	e.append({"name": "weaver", "n": 2, "head": 46, "fn": _weaver, "variants": 1})
	e.append({"name": "papermill", "n": 2, "head": 44, "fn": _papermill, "variants": 1})
	e.append({"name": "shop", "n": 1, "head": 40, "fn": _shop, "variants": 1})
	e.append({"name": "tavern", "n": 2, "head": 46, "fn": _tavern, "variants": 1})
	e.append({"name": "depot", "n": 3, "head": 56, "fn": _depot, "variants": 1})
	e.append({"name": "reservoir", "n": 3, "head": 26, "fn": _reservoir, "variants": 1})
	e.append({"name": "canal", "n": 1, "head": 8, "fn": _canal, "variants": 3, "flat": true})
	e.append({"name": "clinic", "n": 2, "head": 46, "fn": _clinic, "variants": 1})
	e.append({"name": "firehouse", "n": 1, "head": 52, "fn": _firehouse, "variants": 1})
	e.append({"name": "guardpost", "n": 1, "head": 46, "fn": _guardpost, "variants": 1})
	e.append({"name": "taxoffice", "n": 2, "head": 50, "fn": _taxoffice, "variants": 1})
	e.append({"name": "roadoffice", "n": 1, "head": 38, "fn": _roadoffice, "variants": 1})
	e.append({"name": "school", "n": 2, "head": 48, "fn": _school, "variants": 1})
	e.append({"name": "library", "n": 2, "head": 60, "fn": _library, "variants": 1})
	e.append({"name": "temple", "n": 3, "head": 68, "fn": _temple, "variants": 1})
	e.append({"name": "pagoda", "n": 1, "head": 66, "fn": _pagoda, "variants": 1})
	e.append({"name": "park", "n": 2, "head": 48, "fn": _park, "variants": 1})
	e.append({"name": "theatre", "n": 2, "head": 52, "fn": _theatre, "variants": 1})
	e.append({"name": "plaza", "n": 3, "head": 50, "fn": _plaza, "variants": 1})
	# Defence
	e.append({"name": "wall", "n": 1, "head": 28, "fn": _wall, "variants": 3})
	e.append({"name": "gate", "n": 1, "head": 48, "fn": _gate, "variants": 2})
	e.append({"name": "tower", "n": 1, "head": 62, "fn": _tower, "variants": 1})
	e.append({"name": "beacon", "n": 1, "head": 46, "fn": _beacon, "variants": 1})
	e.append({"name": "barracks", "n": 3, "head": 58, "fn": _barracks, "variants": 1})
	e.append({"name": "armory", "n": 2, "head": 52, "fn": _armory, "variants": 1})
	e.append({"name": "camp", "n": 2, "head": 44, "fn": _camp, "variants": 1})
	# Sea trade
	e.append({"name": "shipyard", "n": 3, "head": 56, "fn": _shipyard, "variants": 1})
	e.append({"name": "tradepost", "n": 2, "head": 54, "fn": _tradepost, "variants": 1})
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
	var e := int(st.era)
	match st.nation:
		"korea":
			Kit.stone_wall(c,st,4,4,28,28,[3],2+e)
			Kit.jars(c,st,10,21,1+e,c.sd)
		"china":
			Kit.stone_wall(c,st,4,4,28,28,[1,2,3],3+e,[2,11,19])
		"japan":
			for i in 2+e:
				c.box(7+i*4,8,0,9+i*4,24,1.6,st.wood_dark,st.deck,false)
			Kit.fence(c,st,4,5,4,26,4+e)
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
	if _regional_home(c, st, v, 1):
		return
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
	if _regional_home(c, st, v, 2):
		return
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
	if _regional_home(c, st, v, 3):
		return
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
	var era := int(st.era)
	var h := 12 + era * 2
	Kit.yard(c, 4, 4, 28, 28, st["dirt"], 3.0)
	if st.nation == "japan":
		c.box(9, 9, 0, 23, 23, 5, st["wood"], st["deck"], false)
		c.box(11, 11, 5, 21, 21, 5.3, st["water_still"], null, false)
		for x: int in [8, 24]:
			c.post(x, 16, 0, h + 4, st["wood_dark"], true)
		c.box(5, 15, h + 2, 27, 17, h + 4, st["wood"], null, false)
		c.line3(Vector3(16, 16, h + 2), Vector3(16, 16, 6), (st["sack"] as Mat).ramp[4])
		if era >= 2:
			_tile_roof(c, st, 3, 10, 29, 22, h + 3, h + 10)
		Kit.barrel(c, st, 24, 26)
		return
	c.cyl(16, 16, 6.0, 0.0, 4.6, st["stone"], st["stone"], true)
	c.cyl(16, 16, 4.0, 0.0, 4.8, st["water_still"], st["water_still"])
	for p in [Vector2(9, 9), Vector2(23, 9), Vector2(9, 23), Vector2(23, 23)]:
		c.post(p.x, p.y, 0.0, h + 1, st["red" if st.nation == "china" else "wood_dark"], true)
	var rp: Dictionary = (st["roof_thatch"] as Dictionary).duplicate()
	rp.merge({"mat": st["thatch"], "eave": st["thatch_edge"], "p": 2.4}, true)
	if st.nation == "china":
		_tile_roof(c, st, 4, 4, 28, 28, h, h + 11, 0, true, true)
		c.post(16, 16, h + 10, h + 14, st["gold"])
	else:
		if era == 1 or era == 3:
			_tile_roof(c,st,3,5,29,27,h,h+10,int(era==3),era==1,true)
		else:
			c.roof(6 - era, 6, 26 + era, 26, h, h + 8, rp)
		if era >= 2:
			Kit.stone_wall(c,st,2,2,30,30,[0,1],5)
	c.line3(Vector3(16, 16, h), Vector3(16, 16, 6), (st["sack"] as Mat).ramp[3])
	c.cyl(25, 26, 1.6, 0.0, 2.6, st["wood"], st["wood_dark"])


# Low open timber arcades leave merchandise and the people beneath them visible.
static func _arcade(c: IsoCanvas, st: Dictionary, x: int, y: int, x1: int, y1: int, h: int, base: int = 0) -> void:
	var depth := mini(x1 - x, y1 - y)
	Kit.hall(c, st, x, y, x1, y1, {"roof":"tile", "walls":"open", "axis":int(y1-y > x1-x),
		"wall":h, "rise":depth * 0.6, "base":base, "eave":2, "paint":st.nation != "japan"})


static func _market(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	if st.nation == "china":
		# A covered exchange with a high centre and two long colonnades.
		Kit.hall(c, st, 8, 7, 56, 23, {"walls":"open", "roof":"tile_hip", "paint":true, "wall":15 + era, "rise":13.0})
		for x: int in [7, 45]:
			if era == 0 or (era == 1 and x == 45):
				Kit.stall(c, st, x, 30, x + 12, 50, st["cloth_b"] if x == 7 else st["cloth_d"], 10)
				Kit.goods(c, st, x + 1, 36, x + 11, 49, c.sd + x)
				continue
			Kit.hall(c, st, x, 26, x + 12, 51, {"walls":"open", "axis":1, "roof":"tile", "paint":true, "wall":10.0, "rise":7.0, "eave":2.5})
			Kit.goods(c, st, x + 2, 42, x + 11, 50, c.sd + x)
			Kit.jars(c, st, x, 54, 3, c.sd + x)
		Kit.stall(c, st, 24, 30, 40, 41, st["cloth_a"], 11.0)
		Kit.goods(c, st, 25, 33, 39, 40, c.sd)
		for x: int in [22, 42]:
			c.post(x, 53, 0, 18 + era, st["red"])
			c.ellipsoid(Vector3(x, 53, 17 + era), Vector3(2.5, 2.5, 3.5), st["cloth_a"])
			c.cyl(x, 53, 1.2, 13 + era, 14 + era, st["gold"])
		if era == 3:
			_arcade(c, st, 23, 46, 41, 56, 15)
		if era >= 2:
			_tile_roof(c, st, 19, 4, 45, 26, 25 + era, 34 + era, 0, true, true)
		return
	elif st.nation == "japan":
		# Three deep shop plots open onto a stepped street of split curtains.
		for i in 3:
			var x := 5 + 19 * i
			var y := 34 + (5 if i == 1 else 0)
			if era == 3:
				_machiya(c, st, x, 6, 14, 37 + i * 3, 17 + 4 * (i % 2), st["cloth_b"] if i != 1 else st["cloth_d"])
				continue
			if (era == 0 and i != 1) or (era == 1 and i == 2):
				for row: int in [10, 30]:
					Kit.stall(c, st, x, row, x+14, row+12, st["cloth_a"] if row == 10 else st["cloth_b"])
					Kit.goods(c, st, x+1, row+4, x+13, row+11, c.sd + row + i)
				continue
			var cloth: Mat = st[["cloth_b", "cloth_d", "cloth_a"][i]]
			Kit.hall(c, st, x, 6, x + 14, y, {"axis":1, "walls":"wood", "roof":"tile" if era >= 2 or i == 1 else "thatch", "wall":12 + era + (4 if i == 1 else 0), "rise":11.0, "eave":2.0, "door_l":[[2,6],[8,12]], "win_r":[[6,12],[17,23]]})
			Kit.stall(c, st, x, y, x + 14, y + 8, cloth, 11.0)
			for j in 3:
				c.rect_l(x, y + 8, 0, j * 5, j * 5 + 4, 7, 11, cloth, 0.5)
			Kit.goods(c, st, x + 2, y + 4, x + 13, y + 8, c.sd + i)
			Kit.barrel(c, st, x + 3, y + 13)
		Kit.banner(c, st, 54, 49, 27 + era, st["cloth_b"])
		Kit.jars(c, st, 16, 52, 4, c.sd)
		return
	if era == 1:
		_arcade(c, st, 9, 8, 24, 30, 14)
		_arcade(c, st, 29, 8, 44, 30, 14)
	elif era == 3:
		_arcade(c, st, 6, 7, 45, 27, 18)
		_arcade(c, st, 5, 35, 60, 54, 14)
	else:
		Kit.hall(c, st, 16, 8, 48, 28, {"walls": "open", "roof": "tile", "base": 1.6, "wall": 12.0, "rise": 13.0})
	Kit.sacks(c, st, 22, 14, 6)
	Kit.crate(c, st, 38, 13, 5.0)
	Kit.crate(c, st, 39, 20, 4.0)
	if era != 3:
		Kit.stall(c, st, 5, 38, 21, 50, st["cloth_a"])
	Kit.goods(c, st, 7, 41, 20, 48, c.sd)
	if era != 3:
		Kit.stall(c, st, 25, 42, 41, 54, st["cloth_b"])
	Kit.goods(c, st, 27, 45, 40, 52, c.sd + 1)
	if era != 3:
		Kit.stall(c, st, 45, 38, 59, 50, st["cloth_d"])
	Kit.goods(c, st, 47, 41, 58, 48, c.sd + 2)
	Kit.jars(c, st, 52, 12, 5, c.sd)
	Kit.barrel(c, st, 8, 30)
	Kit.barrel(c, st, 12, 31)
	Kit.banner(c, st, 9, 9, 24.0, st["cloth_a"])
	if era > 0:
		Kit.fence(c, st, 4, 4, 4, 26)
		Kit.banner(c, st, 50, 31, 18 + 2 * era, st["cloth_b"])
	if era >= 2:
		Kit.stall(c, st, 49, 8, 60, 22, st["cloth_b"])


static func _office(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 3, 3, 93, 93, st["dirt"], 1.5)
	if st.nation == "china":
		# The central stone walk links a double-eaved audience hall to the outer gate.
		Kit.stone_wall(c, st, 3, 3, 93, 93, [0, 1, 2, 3], 7.0, [2, 38, 58])
		c.box(40, 34, 0, 56, 91, 0.6, st["stone"], null, false)
		Kit.hall(c, st, 18, 10, 78, 35, {"roof":"tile_hip", "walls":"plaster", "paint":true, "base":7.0, "wall":19 + era, "rise":19.0, "eave":6.0, "door_l":[[9,17],[25,35],[43,51]], "win_r":[[6,12],[15,21]]})
		if era != 1:
			_tile_roof(c, st, 10, 3, 86, 43, 19 + era, 32 + era, 0, true, true)
		for i in 3:
			c.box(37 + i, 36 + i * 2, 0, 59 - i, 38 + i * 2, 5.5 - i * 1.7, st["stone"], null, false)
		for x: int in [9, 71]:
			Kit.hall(c, st, x, 43, x + 16, 72, {"axis":1, "roof":"tile", "walls":"open", "paint":true, "wall":12.0, "rise":10.0})
			if era == 0:
				Kit.pine(c, st, x + 7, 82, 23, c.sd + x)
				continue
			Kit.hall(c, st, x, 75, x + 16, 88, {"roof":"tile_hip", "walls":"plaster", "paint":true, "wall":15 + era * 2, "rise":12.0, "win_l":[[4,12]]})
		if era == 3:
			_merchant_loft(c, st, 30, 76, 66, 89, 15)
		else:
			Kit.hall(c, st, 30, 76, 66, 89, {"roof":"tile_hip", "walls":"open", "paint":true, "wall":15.0, "rise":12.0, "posts":12.0})
		for x: int in [34, 62]:
			Kit.banner(c, st, x, 60, 31 + era, st["flag"])
			c.cyl(x, 60, 3, 0, 4, st["stone"])
		return
	elif st.nation == "japan":
		# An offset residence and projecting reception wing overlook a moss court.
		Kit.stone_wall(c, st, 3, 3, 93, 93, [0, 1, 2, 3], 5.0, [2, 29, 49])
		Kit.yard(c, 45, 44, 88, 87, st["moss"], 5.0)
		c.box(8, 9, 0, 84, 41, 4, st["wood_dark"], st["deck"], false)
		Kit.hall(c, st, 13, 12, 79, 35, {"roof":"tile", "walls":"wood", "base":4.0, "wall":14 + era, "rise":15.0, "eave":5.0, "door_l":[[3,12],[14,23],[25,34],[36,45],[47,56]], "win_r":[[4,18]]})
		Kit.hall(c, st, 12, 35, 34, 68, {"roof":"tile", "axis":1, "walls":"wood", "base":4.0, "wall":12.0, "rise":13.0, "door_r":[[3,10],[12,19],[21,28]], "door_l":[[4,18]]})
		if era == 0:
			_arcade(c, st, 65, 38, 81, 56, 12, 4)
		elif era >= 2:
			Kit.hall(c, st, 65, 10, 84, 32, {"roof":"tile", "axis":1, "walls":"plaster", "base":6.0, "wall":19 + era * 4, "rise":13.0, "win_l":[[4,9],[11,16]], "win_r":[[4,9],[12,17]]})
		if era == 3:
			_arcade(c, st, 7, 75, 24, 88, 15)
			_arcade(c, st, 55, 81, 87, 89, 12)
		Kit.hall(c, st, 25, 83, 53, 90, {"roof":"tile", "walls":"open", "wall":11.0, "rise":7.0})
		Kit.pine(c, st, 74, 60, 33, c.sd)
		Kit.pine(c, st, 58, 74, 21, c.sd + 1)
		for i in 5:
			c.cyl(38 + i % 2 * 3, 48 + 7 * i, 3.0, 0, 0.8, st["stone"])
		_stone_lantern(c, st, 51, 56)
		_stone_lantern(c, st, 78, 78)
		Kit.banner(c, st, 23, 79, 25, st["flag"])
		return
	c.box(4, 4, 0, 92, 6, 7.0, st["plaster"], st["tile"], false)
	c.box(4, 4, 0, 6, 92, 7.0, st["plaster"], st["tile"], false)
	Kit.hall(c, st, 22, 12, 74, 34, {"roof": "tile", "walls": "plaster", "paint": true, "base": 5.0, "wall": 14.0, "rise": 16.0, "eave": 5.5, "door_l": [[8, 15], [21, 31], [37, 44]], "win_r": [[5, 10], [13, 18]]})
	c.box(40, 35.5, 0, 56, 41, 2.5, st["stone"], null, false)
	Kit.hall(c, st, 10, 46, 28, 76, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 3.0, "wall": 11.0, "rise": 11.0, "door_r": [[5, 10], [18, 24]]})
	if era == 1:
		_arcade(c, st, 66, 46, 86, 61, 18, 3)
		Kit.pine(c, st, 74, 70, 21, c.sd + 4)
	else:
		Kit.hall(c, st, 68, 46, 86, 76, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 3.0, "wall": 11.0, "rise": 11.0, "door_r": [[5, 10], [18, 24]], "win_l": [[5, 12]]})
	# Near walls, lower so the courtyard stays visible.
	c.box(90, 4, 0, 92, 92, 6.0, st["plaster"], st["tile"], false)
	c.box(4, 90, 0, 38, 92, 6.0, st["plaster"], st["tile"], false)
	c.box(58, 90, 0, 92, 92, 6.0, st["plaster"], st["tile"], false)
	if era == 3:
		_arcade(c, st, 28, 79, 68, 90, 19, 2)
	else:
		Kit.hall(c, st, 39, 84, 57, 92, {"roof": "tile", "walls": "wood", "paint": true, "base": 1.5, "wall": 11.0, "rise": 9.0, "eave": 3.5, "door_l": [[5, 13]], "door_mat": "door"})
	Kit.banner(c, st, 36, 62, 34.0, st["flag"])
	Kit.banner(c, st, 60, 62, 34.0, st["cloth_a"])
	Kit.pine(c, st, 80, 82, 26.0, c.sd)
	Kit.stone_blocks(c, st, 44, 56, 1, c.sd)
	if era >= 1:
		Kit.pine(c, st, 11, 28, 22 + 2 * era, c.sd + 1)
	if era >= 2:
		Kit.hall(c, st, 34, 44, 62, 51, {"roof":"tile", "walls":"open", "paint":true, "wall":8.0, "rise":6.0, "eave":2.0})


## Work yards keep their equipment and footprint. A wide Korean workroom
## gains a porch, a return and finally a covered loading bay. Chinese yards
## develop around a recessed centre. Japanese sheds run back from the street.
static func _workshop(c: IsoCanvas, st: Dictionary, x: float, y: float, right: float, front: float, plan: Dictionary) -> void:
	var era := int(st.era)
	var width := right - x
	var depth := front - y
	var small := width < 18 or depth < 12
	var is_open: bool = plan.get("walls", "") == "open"
	var high := float(plan.get("wall", 10))
	var base := float(plan.get("base", 2))
	var edge := 1.8 if small else 2.7
	var o := plan.duplicate(true)
	if st.nation == "korea":
		if era == 0:
			Kit.hall(c, st, x, y, right, front, o)
			return
		o.eave = edge + 0.8
		o.wall = high + (1 if era == 1 else 2)
		if era == 1:
			Kit.hall(c, st, x, y, right, front - 2, o)
			c.box(x - 1, front - 2, 0, right + 1, front + 2, base + 1.2, st["wood_dark"], st["deck"], false)
			for a: float in [x, right]:
				c.post(a, front + 1, base + 1, base + high + 1, st["wood_dark"], true)
			return
		o.roof = "tile" if era == 3 or plan.has("roof") else "thatch"
		var wing := minf(12, width * 0.4)
		Kit.hall(c, st, x, y, right, front - depth * 0.28, o)
		var x0 := x if era == 2 else right - wing
		Kit.hall(c, st, x0, front - depth * 0.35, x0 + wing, front + 2, {"axis":1, "roof":"thatch" if era == 2 else "tile", "walls":"open", "eave":edge, "base":base, "wall":high * 0.8, "rise":wing * 0.56})
		if era == 3:
			c.box(x, front - 2, 0, x0, front + 1, base + 0.6, st["stone"], st["deck"], false)
		return
	if st.nation == "china":
		o.roof = "tile_hip" if era == 0 or era == 3 else "tile"
		o.walls = "open" if is_open else "plaster"
		o.paint = era != 1
		o.wall = high + (3 if era == 0 else 1)
		o.eave = edge
		o.posts = 6.0
		if era == 0:
			Kit.hall(c, st, x, y, right, front, o)
			return
		var bay := minf(width * 0.25, 11)
		var cut := minf(8, depth * 0.4)
		Kit.hall(c, st, x, y, right, front - cut, o)
		if era == 1:
			Kit.hall(c, st, x, front - cut + 1, right, front + 1, {"walls":"open", "roof":"tile", "base":base, "wall":high * 0.66, "eave":edge, "rise":4.5})
			return
		for a: float in [x, right - bay]:
			Kit.hall(c, st, a, front - cut, a + bay, front + 1, {"walls":"open" if is_open else "plaster", "axis":1, "roof":"tile", "base":base, "eave":1.6, "wall":high * 0.8, "rise":bay * 0.65, "paint":true})
		if era == 3:
			var z := high + base + 4
			var mid := (right + x) / 2
			var half := minf(width * 0.22, 9)
			c.box(mid - half, y + 1, z, mid + half, front - cut, z + 7, st["red"], null, false)
			c.rect_l(mid - half, front - cut, z, 1, half * 2 - 1, 1, 6, st["paper"], 0.6)
			_tile_roof(c, st, mid - half - 2, y - 1, mid + half + 2, front - cut + 2, z + 7, z + 13, 0, true, true)
		return
	# Parallel bays are divided by narrow light wells. Smaller plots use a
	# single deep gable with the same raised sill and loading platform.
	var bays := 1 if width < 21 or era == 0 else (3 if width >= 32 and era == 3 else 2)
	var pitch := width / bays
	for i in bays:
		var left := x + pitch * i
		var w := pitch - (2.5 if bays > 1 else 0.0)
		var step := (3 if i % 2 == 0 else 0) if era == 1 else (2 if era == 2 else 0)
		var h := high + era * 2.0
		var wall := "open" if is_open else ("plaster" if era >= 2 and i % 2 == 0 else "wood")
		Kit.hall(c, st, left, y + (2 if era == 2 else 0), left + w, front - step, {"axis":1, "walls":wall, "base":base + 1, "roof":"thatch" if era == 0 else "tile", "eave":edge, "wall":h + 2 * (i % 2), "rise":minf(14, w * 0.78), "door_l":[[w * 0.22,w * 0.78]], "door_mat":"door", "win_r":[[2,depth * 0.57]]})
		c.box(left - 1, front - step, 0, left + w + 1, front + 2, base + 1, st["wood_dark"], st["deck"], false)
		if era == 3 and not is_open:
			_shop_curtain(c, st, left, front + 1, maxi(1, int(w / 4)), base + high)


static func _granary(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	# Raised-floor storehouses keep grain dry.
	for p in [Vector2(10, 10), Vector2(40, 10), Vector2(10, 32), Vector2(40, 32), Vector2(25, 10), Vector2(25, 32)]:
		c.cyl(p.x, p.y, 1.4, 0.0, 4.0, st["stone"])
	c.box(8, 8, 4.0, 42, 34, 5.5, st["wood_dark"], null, true)
	_workshop(c, st, 9, 9, 41, 33, {"walls": "wood_h", "base": 0.0, "wall": 12.0, "rise": 13.0, "door_l": [[13, 19]], "door_mat": "door"})
	_workshop(c, st, 44, 36, 58, 56, {"walls": "wood_h", "base": 2.0, "wall": 9.0, "rise": 9.0, "axis": 1, "door_l": [[4, 9]], "door_mat": "door", "old": true})
	Kit.sacks(c, st, 12, 42, 8)
	Kit.sacks(c, st, 28, 46, 5)
	Kit.jars(c, st, 46, 12, 4, c.sd)
	c.line3(Vector3(22, 34, 0), Vector3(22, 34, 5.5), (st["wood_light"] as Mat).ramp[4])
	c.line3(Vector3(26, 34, 0), Vector3(26, 34, 5.5), (st["wood_light"] as Mat).ramp[4])


static func _warehouse(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 3.0)
	_workshop(c, st, 8, 8, 46, 30, {"roof": "tile", "walls": "wood", "base": 2.5, "wall": 13.0, "rise": 13.0, "door_l": [[8, 16], [24, 32]], "door_mat": "door"})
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
	var era := int(st.era)
	if st.nation == "china":
		Kit.stone_wall(c, st, 2, 2, 30, 30, [0, 3], 5 + era * 2)
		Kit.bamboo(c, st, 9, 9, 15 + era * 4, c.sd)
		for i in era + 1:
			Kit.boulder(c, st, 25 - i * 5, 25 - v * 8, 3.8 - i * 0.4, c.sd + i)
	elif st.nation == "japan":
		Kit.fence(c, st, 3, 3, 29, 3, 6 + era)
		for i in era + 2:
			c.cyl(4 + i * 5, 27 - (i % 2) * 2, 2.2, 0, 0.8, st["stone"])
		_stone_lantern(c, st, 26, 14)
	else:
		for i in era:
			Kit.bush(c, st, 5, 11 + 5 * i, 3.0, c.sd + i)
		Kit.pine(c, st, 24, 6, 12 + era * 4, c.sd + 3)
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


## Rice and dry land use the same parcel boundaries in every growth frame.
## Terrace belts run across the Korean slope, Chinese plots flank a long
## irrigation course and Japanese strips face their common headland.
static func _parcels(c: IsoCanvas, st: Dictionary, v: int, wet: bool) -> void:
	var era := int(st.era)
	var nx := 2
	var ny := 2
	var channel := 3.0
	var soil: Mat = st["paddy_water"] if wet else st["soil"]
	match st.nation:
		"korea":
			nx = 1 if era == 1 or era == 3 else 2
			ny = 2 + era
		"china":
			nx = 2 + era % 2
			ny = 1 + int(era / 2)
			channel = 5.0
		"japan":
			nx = 3 + era
			ny = 1 if era < 2 else 2
			channel = 2.2
	var sx := 92.0 / nx
	var sy := 92.0 / ny
	c.ground(0.5, 0.5, 95.5, 95.5, st["dirt_dark"], 0.1)
	for ix in nx:
		for iy in ny:
			var x := 2 + ix * sx + channel * 0.5
			var y := 2 + iy * sy + channel * 0.5
			var right := x + sx - channel
			var front := y + sy - channel
			c.ground(x, y, right, front, soil, 0.3)
			if st.nation == "korea":
				c.box(x, front, 0, right, front + 1.4, 0.8 + 0.2 * iy, st["stone_wall"], st["moss"], false)
			elif st.nation == "china":
				c.ground(x - 2.8, y - 1, x - 0.8, front + 1, st["water_still"], 0.4)
			else:
				c.box(x - 0.9, y, 0, x, front, 0.9, st["dirt"], st["moss"], false)
			if v == 0:
				continue
			var mat: Mat = st[["crop_young","crop_green","crop_gold"][v - 1]]
			var h := float([1.6,3.4,4.2][v - 1]) + (0.0 if wet else 0.3)
			var row := 4.0 if v == 1 or not wet else 3.0
			var gap := row - (1.0 if wet or v > 1 else 0.0)
			_crop_rows(c, x + 1, y + 1, right - 1, front - 1, mat, h, gap if st.nation == "korea" else row, row if st.nation == "korea" else gap, 0.85 + v * 0.04)
	if st.nation == "china":
		c.ground(1, 1, 95, 3, st["water_still"], 0.5)
		for i in nx:
			c.box(1 + i * sx, 2, 0, 5 + i * sx, 4, 2.2, st["wood"], st["deck"], false)
	elif st.nation == "japan":
		Kit.fence(c, st, 3, 2, 32 + 12 * era, 2)
	else:
		Kit.stone_blocks(c, st, 3, 2, 1 + era, c.sd)


static func _paddy(c: IsoCanvas, st: Dictionary, v: int) -> void:
	_parcels(c, st, v, true)


static func _field(c: IsoCanvas, st: Dictionary, v: int) -> void:
	_parcels(c, st, v, false)


static func _farmhut(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 3, 3, 29, 29, st["dirt"], 3.0)
	_workshop(c, st, 6, 7, 22, 20, {"base": 1.0, "wall": 8.0, "rise": 10.0, "door_l": [[5, 10]], "door_mat": "door"})
	Kit.sacks(c, st, 22, 22, 4)
	c.line3(Vector3(26, 8, 0), Vector3(26, 8, 9), (st["wood_light"] as Mat).ramp[4])
	c.line3(Vector3(25, 8, 9), Vector3(28, 8, 9), (st["iron"] as Mat).ramp[4])


static func _fishery(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.5)
	_workshop(c, st, 8, 8, 30, 24, {"base": 1.5, "wall": 9.0, "door_l": [[6, 11]], "door_mat": "door", "win_r": [[4, 9]]})
	# Drying racks hung with fish.
	for k in (3 if st.nation == "japan" else 2):
		var ry := 34.0 + k * (8.0 + int(st.era))
		c.post(8, ry, 0.0, 9.0, st["wood_dark"])
		c.post(30, ry, 0.0, 9.0, st["wood_dark"])
		c.line3(Vector3(8, ry, 9), Vector3(30, ry, 9), (st["wood_light"] as Mat).ramp[4])
		var fx := 10.0
		while fx < 30.0:
			c.ellipsoid(Vector3(fx, ry, 6.6), Vector3(0.9, 0.9, 2.2), st["fish"])
			fx += 2.6
	Kit.boat(c, st, 46, 42, 22.0 + int(st.era), 4.5, st.nation == "china", false)
	Kit.barrel(c, st, 36, 12)
	Kit.barrel(c, st, 41, 13)
	Kit.crate(c, st, 46, 10, 5.0)
	# Net spread to dry.
	c.quad(Vector3(34, 22, 0.3), Vector3(16, 0, 0), Vector3(0, 8, 0), Mat.hex("#8a7a5a", Mat.LATTICE, 2.0, 0.3, 0.0), IsoCanvas.NZ, 0.0, -0.1)


static func _lumber(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 3.5)
	_workshop(c, st, 8, 8, 34, 26, {"walls": "open", "base": 0.0, "wall": 12.0, "rise": 11.0})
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
	var era := int(st.era)
	if st.nation == "china":
		for i in 3 + era:
			c.box(5, 5, 0, 43 - 4 * i, 35 - 4 * i, 5 + 5 * i, st["stone_wall"], st["rock"], true)
	elif st.nation == "japan":
		for i in 3:
			Kit.peak(c, st, 11 + 13 * i, 17 + 4 * (i % 2), 11, 16 + 7 * (i % 2) + era * 2, c.sd + i)
	else:
		Kit.peak(c, st, 20, 20, 19.0, 26.0 + era, c.sd)
		Kit.peak(c, st, 40, 14, 11.0, 15.0 + era * 3, c.sd + 4)
	Kit.stone_blocks(c, st, 34, 34, 4, c.sd)
	Kit.stone_blocks(c, st, 48, 44, 2, c.sd + 1)
	# Lifting tripod.
	var top := Vector3(22, 48, 18 + 3 * era)
	for p in [Vector3(14, 44, 0), Vector3(30, 44, 0), Vector3(22, 56, 0)]:
		c.line3(p, top, (st["wood_dark"] as Mat).ramp[4])
	c.line3(top, Vector3(22, 48, 6), (st["sack"] as Mat).ramp[3])
	c.box(19.5, 46, 2.5, 24.5, 50, 6.0, st["stone"], null, true)
	_workshop(c, st, 46, 22, 58, 32, {"base": 0.0, "wall": 7.0, "rise": 8.0, "eave": 2.5, "old": true, "door_l": [[3, 7]], "door_mat": "door"})


# ---------------------------------------------------------------------------------------
# Port
# ---------------------------------------------------------------------------------------

## Timber pier standing in shallow water.
static func _dock(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	if st.nation == "china":
		# A stone customs quay and broad stair descend to a moored lighter.
		c.box(1, 1, -2, 63, 42, 5, st["stone_wall"], st["stone"], false)
		for i in 3:
			c.box(5, 42 + i * 3, -1, 39, 45 + i * 3, 4.0 - i * 1.5, st["stone"], null, false)
		if era == 0:
			_arcade(c, st, 8, 8, 34, 25, 11, 5)
			Kit.stall(c, st, 40, 9, 56, 24, st["cloth_d"], 14)
		elif era == 1:
			for bay: int in [7, 34]:
				_arcade(c, st, bay, 7, bay + 21, 25, 14, 5)
		else:
			Kit.hall(c, st, 8, 8, 54, 25, {"base":5.0, "wall":14 + era, "rise":14.0, "walls":"open", "roof":"tile_hip", "paint":true, "posts":11.5})
		Kit.boat(c, st, 24, 57, 35, 5, true, era == 3)
		for x: int in [9, 34]:
			c.cyl(x, 40, 1.7, 5, 10, st["wood_dark"])
			c.line3(Vector3(x, 40, 9), Vector3(x, 56, 3), (st["wood_light"] as Mat).ramp[4])
		for i in 3:
			Kit.crate(c, st, 42 + 6 * i, 30, 5, 5)
		Kit.banner(c, st, 55, 38, 29 + era, st["flag"])
		c.occluders.clear()
		return
	elif st.nation == "japan":
		# Long parallel landing stages flank a narrow berth.
		c.box(1, 1, 1, 63, 26, 4, st["wood_dark"], st["deck"], false)
		for x: int in [5, 43]:
			var end := 48 if (era == 0 and x == 43) or (era == 1 and x == 5) else 63
			c.box(x, 26, 2, x + 16, end, 4, st["wood_dark"], st["deck"], false)
			for y: int in [28, 44, 60]:
				if y > end:
					continue
				for offset: int in [1, 15]:
					c.cyl(x + offset, y, 1.3, -3, 7, st["wood_dark"], st["wood_light"])
		Kit.hall(c, st, 6, 6, 24, 23, {"base":4.0, "wall":12 + era, "axis":1, "rise":12.0, "walls":"wood", "roof":"tile" if era >= 2 else "thatch", "door_l":[[3,8],[10,15]]})
		if era == 3:
			_arcade(c, st, 31, 6, 57, 21, 15, 4)
			_arcade(c, st, 44, 27, 58, 43, 10, 4)
		else:
			Kit.stall(c, st, 32, 6, 56, 21, st["cloth_b"], 16.0)
		Kit.boat(c, st, 32, 46, 31, 5, false, era != 0)
		Kit.crate(c, st, 10, 32, 6.0, 4.0)
		Kit.crate(c, st, 11, 39, 5.0, 4.0)
		Kit.banner(c, st, 51, 48, 25 + era, st["cloth_d"])
		c.occluders.clear()
		return
	var x := 6.0
	while x <= 58.0:
		c.cyl(x, 62.0, 1.3, -3.0, 3.0, st["wood_dark"])
		c.cyl(62.0, x, 1.3, -3.0, 3.0, st["wood_dark"])
		x += 13.0
	c.box(1, 1, 2.0, 63, 63, 4.0, st["wood_dark"], st["deck"], false)
	if era == 1:
		_arcade(c, st, 6, 6, 55, 23, 14, 4)
	elif era == 2:
		_arcade(c, st, 6, 6, 26, 24, 11, 4)
		_arcade(c, st, 35, 6, 55, 24, 11, 4)
	else:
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
	# A timber derrick, its block and a suspended cargo chest.
	if era == 3:
		_arcade(c, st, 38, 5, 56, 38, 16, 4)
	var top := 29 + era * 2
	c.post(15, 48, 4, top, st["wood_dark"])
	c.box(11, 47, top - 2, 37, 49, top, st["wood"], null, false)
	var rope := (st["wood_light"] as Mat).ramp[5]
	c.line3(Vector3(15, 48, top - 12), Vector3(29, 48, top - 2), rope)
	c.line3(Vector3(34, 48, top), Vector3(34, 48, 15), rope)
	Kit.crate(c, st, 31, 45, 6, 9)
	c.occluders.clear()


## Wooden bridge segment. Variant 0 runs along x, 1 along y.
static func _bridge(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	# Posts sit inside the tile. Both ends retain the same deck width and elevation.
	for i in era + 2:
		var u := 3.0 + 26.0 * i / (era + 1)
		for edge: float in [8.0, 24.0]:
			var x := u if v == 0 else edge
			var y := edge if v == 0 else u
			if st.nation == "china":
				c.cyl(x, y, 1.7, -3, 10, st["stone"])
				c.ellipsoid(Vector3(x, y, 11), Vector3(1.6, 1.6, 1.6), st["stone"])
			elif st.nation == "japan":
				c.post(x, y, 3, 11, st["red"], true)
				c.cyl(x, y, 1.1, 11, 12, st["gold"])
			else:
				c.post(x, y, -3, 9 + era, st["wood_light"], true)
	for edge: float in [8.0, 24.0]:
		if st.nation == "japan":
			var a := Vector3(0, edge, 8) if v == 0 else Vector3(edge, 0, 8)
			var span := Vector3(32, 0, 0) if v == 0 else Vector3(0, 32, 0)
			var high := a + span * 0.5 + Vector3(0, 0, 2 + era)
			c.line3(a, high, (st["red"] as Mat).ramp[5])
			c.line3(high, a + span, (st["red"] as Mat).ramp[5])
		elif st.nation == "china":
			if v == 0:
				c.box(0, edge - 0.7, 7, 32, edge + 0.7, 9, st["stone"], null, false)
			else:
				c.box(edge - 0.7, 0, 7, edge + 0.7, 32, 9, st["stone"], null, false)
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
	var era := int(st.era)
	var widths := [3.8, 4.0, 4.5, 4.8]
	if st.nation == "china":
		widths = [4.7, 5.0, 5.5, 5.1]
	elif st.nation == "japan":
		widths = [3.1, 2.8, 3.3, 3.7]
	Kit.boat(c, st, 16, 16, 19.0 + era * 2, widths[era], v == 0, false, 0, true)
	c.occluders.clear()


static func _ship(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	var length := 36.0 + era * 3
	var beam := 7.5
	if st.nation == "japan":
		beam = 5.4 + 0.55 * era
	elif st.nation == "china":
		beam = 7.0 + 0.45 * era
	Kit.boat(c, st, 16, 16, length, beam, v == 0, true, 0, true)
	var stern := 16.0 - length * 0.37
	var rail := beam * 0.74
	if st.nation == "china":
		# High aft cabin with a projecting canopy and timber window frames.
		var top := 8 + era * 2
		var front := stern + 8 + era
		_strip(c, v, stern, 16-rail, 4, front, 16+rail, top, st.red, st.deck)
		for i in 3:
			var x := stern + 1 + i * 2.5
			_strip(c, v, x, 16+rail, top-3, x+1.6, 16+rail+0.4, top-1, st.wood_dark, st.wood_light)
		_strip(c, v, stern-1, 15-rail, top, front+1, 17+rail, top+1.5, st.wood_dark, st.tile)
		if era == 2:
			_strip(c, v, stern+1, 17-rail, top+1.5, front-1, 15+rail, top+3.5, st.red, st.tile)
	elif st.nation == "japan":
		# Raised planked stern, low cargo hatch and a long swept bow.
		_strip(c, v, stern, 16-rail, 4, stern+8, 16+rail, 6+era, st.wood_dark, st.deck)
		for k in 2 + era:
			_strip(c, v, 18+k*1.6, 16-rail, 4, 19+k*1.6, 16+rail, 5.8, st.wood_dark, st.wood_light)
		if era >= 2:
			_strip(c, v, stern-1, 15-rail, 6+era, stern+9, 17+rail, 7+era, st.wood, st.cloth_b)
	else:
		# Cargo platforms and bundled wares on the broad ferry deck.
		_strip(c, v, stern, 16-rail, 3, stern+9, 16+rail, 6, st.wood, st.deck)
		for i in era + 1:
			var a := stern + 2 + (i % 2) * 4
			var b := 14.0 + (i / 2) * 4
			c.ellipsoid(Vector3(a, b, 7.3) if v == 0 else Vector3(b, a, 7.3), Vector3(2.2,2.2,1.8), st.sack)
		if era == 3:
			_strip(c, v, 23, 12, 4, 31, 20, 7.6, st.wood_dark, st.deck)
	Kit.crate(c, st, 14 + (6 if v == 0 else 0), 14 + (0 if v == 0 else 6), 3.5, 3.5)
	c.occluders.clear()


## A floating festival pavilion marks the fleet on the map. Both headings share
## the boat anchor. Each setting has its own embroidered silk skyline.
static func _warship(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var e := int(st.era)
	var f := IsoCanvas.NX if v == 0 else IsoCanvas.NY
	var b := IsoCanvas.NY if v == 0 else IsoCanvas.NX
	var o := Vector3(16, 16, 0)
	var length := 42.0 + e * 2
	var silk: Mat = st.cloth_b
	var edge: Mat = st.cloth_c
	var awning: Mat = st.green
	var panels: Array = [
		[[5, 40, 25]],
		[[-9, 32, 16], [8, 45, 21]],
		[[1, 47, 29]],
		[[-9, 45, 20], [10, 37, 16]]
	]
	var roofs: Array = [[-15, -3, 14], [-5, 6, 12], [-17, -2, 18], [-6, 7, 19]]
	if st.nation == "china":
		silk = st.cloth_a if e != 3 else st.cloth_d
		edge = st.cloth_c if e < 2 else st.cloth_b
		awning = st.red
		panels = [
			[[-5, 43, 22], [11, 30, 13]],
			[[5, 48, 29]],
			[[-14, 33, 13], [-1, 53, 21], [14, 38, 15]],
			[[-8, 50, 23], [12, 41, 19]]
		]
		roofs = [[-16, -5, 15], [-16, 0, 19], [-8, 6, 14], [-5, 8, 20]]
	elif st.nation == "japan":
		silk = st.cloth_c if e % 2 == 0 else st.cloth_b
		edge = st.cloth_a if e % 2 == 0 else st.cloth_c
		awning = st.wood_dark
		panels = [
			[[6, 38, 18]],
			[[-6, 41, 16], [10, 32, 14]],
			[[4, 51, 22]],
			[[-11, 36, 15], [7, 50, 25]]
		]
		roofs = [[-14, -1, 12], [-5, 5, 16], [-16, 1, 15], [-6, 6, 21]]
	var painted := st.duplicate()
	painted["wood_h"] = awning
	painted["flag"] = edge
	Kit.boat(c, painted, 16, 16, length, 9, v == 0, false)
	_strip(c, v, 0, 9, 2, 32, 23, 5, awning, st.deck)
	for side: int in [8, 23]:
		_strip(c, v, 1, side, 4, 31, side+1, 6, awning, st.gold)
		for x in range(3, 31, 5):
			_strip(c, v, x, side, 5, x+2, side+1, 7, edge, st.gold)
	var roof: Array = roofs[e]
	var left := 16 + int(roof[0])
	var right := 16 + int(roof[1])
	var top := int(roof[2])
	_strip(c, v, left, 10, 5, right, 22, top, awning, st.deck)
	for x in range(left+1, right-1, 3):
		_strip(c, v, x, 22, 7, x+1.7, 22.4, top-1, st.cloth_c, st.gold)
	_strip(c, v, left-1, 9, top-1, right+1, 23, top, awning, st.gold)
	var a := Vector2(left-2, 8) if v == 0 else Vector2(8, left-2)
	var end := Vector2(right+2, 24) if v == 0 else Vector2(24, right+2)
	_tile_roof(c, st, a.x, a.y, end.x, end.y, top, top+6, v, true, true)
	if (st.nation == "china" and e == 3) or (st.nation == "japan" and e == 2):
		_strip(c, v, left+2, 12, top+3, right-2, 20, top+8, st.plaster, awning)
		_tile_roof(c, st, a.x+2, a.y+2, end.x-2, end.y-2, top+8, top+12, v, true, true)
	for item: Array in panels[e]:
		Kit.silk_panel(c, st, o + f * int(item[0]), f, b, item[1], item[2], silk, edge)
	var strand := o + f * (length * 0.38)
	c.post(strand.x, strand.y, 4, 17 + e, st.wood_dark)
	Kit.silk_streamer(c, strand + IsoCanvas.NZ * (17 + e), f, 9, st.flag, st.gold)
	c.occluders.clear()


# ---------------------------------------------------------------------------------------
# Helpers for the city-management set
# ---------------------------------------------------------------------------------------

## Tiled roof on its own (upper storeys, pavilions).
static func _tile_roof(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, ze: float, zr: float, axis: int = 0, hip: bool = false, paint: bool = false) -> void:
	var rp: Dictionary = (st["roof_tile_hip" if hip else "roof_tile"] as Dictionary).duplicate()
	rp.merge({"mat": st["tile"], "ridge": st["tile_ridge"], "gable": st["plaster"],
		"eave": st["green"] if paint else st["wood_dark"], "axis": axis}, true)
	c.roof(x0, y0, x1, y1, ze, zr, rp)


static func _cow(c: IsoCanvas, st: Dictionary, x: float, y: float, along_x: bool, dark: bool) -> void:
	var m: Mat = st["trunk"] if dark else st["thatch_old"]
	var r := Vector3(3.6, 1.9, 2.0) if along_x else Vector3(1.9, 3.6, 2.0)
	c.ellipsoid(Vector3(x, y, 3.6), r, m, 0.0, true)
	var hx := x + (3.4 if along_x else 0.0)
	var hy := y + (0.0 if along_x else 3.4)
	c.ellipsoid(Vector3(hx, hy, 4.6), Vector3(1.5, 1.5, 1.5), m)
	for k: float in [-1.0, 1.0]:
		var lx: float = x + (k * 2.2 if along_x else 0.8)
		var ly: float = y + (0.8 if along_x else k * 2.2)
		c.line3(Vector3(lx, ly, 0), Vector3(lx, ly, 2.4), m.ramp[2])


## Rack hung with strips of cloth or paper.
static func _rack(c: IsoCanvas, st: Dictionary, x0: float, y: float, x1: float, hgt: float, mats: Array) -> void:
	c.post(x0, y, 0.0, hgt, st["wood_dark"])
	c.post(x1, y, 0.0, hgt, st["wood_dark"])
	c.line3(Vector3(x0, y, hgt), Vector3(x1, y, hgt), (st["wood_light"] as Mat).ramp[4])
	var x := x0 + 1.0
	var k := 0
	while x + 3.0 < x1:
		c.quad(Vector3(x, y, hgt - 7.0), Vector3(3.2, 0, 0), Vector3(0, 0, 6.6), mats[k % mats.size()], IsoCanvas.NY, 0.4, 0.06)
		x += 4.2
		k += 1


static func _stone_lantern(c: IsoCanvas, st: Dictionary, x: float, y: float) -> void:
	c.cyl(x, y, 1.3, 0.0, 5.0, st["stone"], null, true)
	c.box(x - 1.8, y - 1.8, 5.0, x + 1.8, y + 1.8, 7.6, st["stone"], null, false)
	c.plot(x + 1.8, y, 6.2, (st["ember"] as Mat).ramp[5], 0.6)
	c.cyl(x, y, 2.5, 7.6, 8.8, st["stone_wall"])


## Small stone pagoda made of stacked storeys.
static func _stupa(c: IsoCanvas, st: Dictionary, x: float, y: float, storeys: int, s: float) -> void:
	var kind: String = st.get("pagoda", "stone")
	c.box(x - 5.0 * s, y - 5.0 * s, 0.0, x + 5.0 * s, y + 5.0 * s, 2.5 * s, st["stone"], null, true)
	var z := 2.5 * s
	if kind == "wood":
		# Timber pagoda: red posts and white panels under tiled roofs, one per storey.
		for i in storeys:
			var r := (4.2 - i * 0.5) * s
			var hh := (4.6 - i * 0.3) * s
			c.box(x - r, y - r, z, x + r, y + r, z + hh, st["plaster"], null, false)
			for k: float in [-1.0, 0.0, 1.0]:
				c.rect_l(x - r, y + r, z, r + k * (r - 0.6) - 0.5, r + k * (r - 0.6) + 0.5, 0.0, hh, st["red"], 0.7)
				c.rect_r(x + r, y - r, z, r + k * (r - 0.6) - 0.5, r + k * (r - 0.6) + 0.5, 0.0, hh, st["red"], 0.7)
			z += hh
			var e := r + 3.4 * s
			_tile_roof(c, st, x - e, y - e, x + e, y + e, z - 0.6, z + 2.6 * s, 0, true, false)
			z += 2.0 * s
		c.post(x, y, z, z + 7.0 * s, st["gold"])
		return
	var body: Mat = st["stone"]
	var ledge: Mat = st["stone_wall"]
	var cap: Mat = st["stone"]
	if kind == "brick":
		# Brick pagoda: taller, slimmer tiers with tiled ledges.
		body = st["dirt_dark"]
		ledge = st["tile"]
		cap = st["tile"]
	for i in storeys:
		var r := (3.6 - i * 0.55) * s
		var hh := (6.0 - i * 0.7) * s
		if kind == "brick":
			r = (3.9 - i * 0.45) * s
			hh = (6.4 - i * 0.5) * s
		c.box(x - r, y - r, z, x + r, y + r, z + hh, body, null, false)
		if kind == "brick":
			c.rect_l(x - r, y + r, z, r - 0.8, r + 0.8, 0.8, hh - 1.4, st["jar_dark"], 0.6)
		z += hh
		var out := (1.6 if kind == "brick" else 2.2) * s
		c.box(x - r - out, y - r - out, z, x + r + out, y + r + out, z + 1.6 * s, ledge, cap, false)
		z += 1.6 * s
	c.post(x, y, z, z + 5.0 * s, st["gold"])


## Shrine gate: two posts and two crossbeams.
static func _torii(c: IsoCanvas, st: Dictionary, x0: float, x1: float, y: float, hgt: float) -> void:
	c.post(x0, y, 0.0, hgt, st["red"], true)
	c.post(x1, y, 0.0, hgt, st["red"], true)
	c.box(x0 - 3.5, y - 0.9, hgt, x1 + 3.5, y + 0.9, hgt + 2.0, st["red"], st["wood_dark"], false)
	c.box(x0 - 1.2, y - 0.6, hgt - 5.0, x1 + 1.2, y + 0.6, hgt - 3.6, st["red"], null, false)


# ---------------------------------------------------------------------------------------
# Manors
# ---------------------------------------------------------------------------------------

## Merchant's house: tiled halls around a working courtyard.
static func _house4(c: IsoCanvas, st: Dictionary, v: int) -> void:
	if _regional_home(c, st, v, 4):
		return
	# First merged plot: low work wing and long, single-storey tiled home.
	Kit.yard(c,2,2,62,62,st["dirt"],2)
	Kit.hall(c,st,7,8,52,23,{"roof":"tile","walls":"plaster","base":3,"wall":11,"rise":11,"door_l":[[3,9],[17,25],[32,39]],"win_r":[[4,10]]})
	c.box(7,23,0,53,29,3,st["wood"],st["deck"],false)
	var x := 7 if v == 0 else 40
	Kit.hall(c,st,x,33,x+15,52,{"roof":"thatch","axis":1,"wall":8,"rise":10,"door_l":[[4,10]],"old":true})
	Kit.stone_wall(c,st,1,1,63,63,[1,2],4,[2,26,38])
	Kit.jars(c,st,28,36,5,c.sd)
	Kit.bush(c,st,54 if v==0 else 8,45,5,c.sd)
	Kit.logs(c,st,28,51,4,9)
	if int(st.era) >= 2:
		Kit.hall(c,st,25,55,39,61,{"roof":"thatch","walls":"open","wall":7,"rise":6,"eave":2})



## Mansion: a raised main hall, wings, a garden corner and a roofed gate.
static func _house5(c: IsoCanvas, st: Dictionary, v: int) -> void:
	if _regional_home(c, st, v, 5):
		return
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 1.6)
	c.box(3, 3, 0, 61, 5, 7.0, st["plaster"], st["tile"], false)
	c.box(3, 3, 0, 5, 61, 7.0, st["plaster"], st["tile"], false)
	if v == 0:
		Kit.hall(c, st, 10, 9, 54, 25, {"roof": "tile", "walls": "plaster", "base": 6.0, "wall": 17.0, "rise": 17.0, "eave": 5.0, "door_l": [[5, 11], [18, 27], [34, 40]], "win_r": [[4, 10]]})
		Kit.hall(c, st, 9, 30, 23, 54, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 3.0, "wall": 11.0, "rise": 11.0, "door_r": [[4, 9], [14, 20]]})
		Kit.pine(c, st, 50, 38, 24.0, c.sd)
		Kit.boulder(c, st, 44, 44, 3.0, c.sd)
		Kit.bush(c, st, 52, 48, 2.8, c.sd)
	else:
		Kit.hall(c, st, 9, 10, 25, 54, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 6.0, "wall": 17.0, "rise": 17.0, "eave": 5.0, "door_r": [[6, 12], [19, 28], [35, 41]], "win_l": [[4, 10]]})
		Kit.hall(c, st, 30, 9, 54, 23, {"roof": "tile", "walls": "plaster", "base": 3.0, "wall": 11.0, "rise": 11.0, "door_l": [[4, 9], [14, 20]]})
		Kit.tree(c, st, 46, 40, 26.0, c.sd, true)
		_stone_lantern(c, st, 38, 46)
		Kit.bush(c, st, 52, 50, 2.8, c.sd)
	c.box(59, 3, 0, 61, 61, 6.0, st["plaster"], st["tile"], false)
	c.box(3, 59, 0, 24, 61, 6.0, st["plaster"], st["tile"], false)
	c.box(40, 59, 0, 61, 61, 6.0, st["plaster"], st["tile"], false)
	Kit.hall(c, st, 25, 55, 39, 61, {"roof": "tile", "walls": "wood", "base": 1.5, "wall": 10.0, "rise": 8.0, "eave": 3.0, "door_l": [[4, 10]], "door_mat": "door"})


# ---------------------------------------------------------------------------------------
# Food
# ---------------------------------------------------------------------------------------

## Fruit trees in rows. Variant 0 bare, 1 in leaf, 2 heavy with fruit.
static func _orchard(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 1, 1, 63, 63, st["moss"], 3.0)
	var era := int(st.era)
	var rows := 3
	var columns := 3
	match st.nation:
		"korea":
			rows = 2 + era % 2
			columns = 3 + int(era / 2)
			for i in rows:
				var bank := 60.0 - i * 56.0 / rows
				c.box(3, bank, 0, 61, bank + 1.5, 2, st["stone_wall"], st["moss"], false)
		"china":
			columns = 2 + era % 2
			rows = 3 + int(era / 2)
			Kit.stone_wall(c, st, 2, 2, 62, 62, [1,2,3], 3 + era, [2,26,38])
			c.ground(4, 28, 60, 33, st["dirt"], 0.4)
		"japan":
			columns = 3 + era % 2
			rows = 2 + int(era / 2)
			for i in columns:
				var pole := 5.0 + i * 55.0 / columns
				c.post(pole, 5, 0, 11, st["wood"])
				c.post(pole, 58, 0, 11, st["wood"])
				c.line3(Vector3(pole, 5, 11), Vector3(pole, 58, 11), (st["wood_light"] as Mat).ramp[4])
	var k := 0
	for iy in rows:
		for ix in columns:
			var tx := 4 + 56.0 * (ix + 0.5) / columns
			var ty := 4 + 56.0 * (iy + 0.5) / rows
			if st.nation == "korea" and iy % 2:
				tx += 3.0
			k += 1
			var x: float = tx + Kit.rr(c.sd, k, -2.0, 2.0)
			var y: float = ty + Kit.rr(c.sd, k + 20, -2.0, 2.0)
			if v == 0:
				var tm: Mat = st["trunk"]
				c.line3(Vector3(x, y, 0), Vector3(x, y, 11), tm.ramp[3])
				for a in 4:
					var ang := a * 1.57 + k
					c.line3(Vector3(x, y, 8), Vector3(x + cos(ang) * 5.0, y + sin(ang) * 5.0, 15), tm.ramp[3])
				c.occluders.append(PackedFloat32Array([x - 2, y - 2, x + 2, y + 2, 8.0]))
			else:
				Kit.tree(c, st, x, y, 20.0, c.sd + k, k % 2 == 0)
				if v == 2:
					for f in 7:
						var ang2 := Kit.rnd(c.sd + k, f) * TAU
						var d := Kit.rr(c.sd + k, f + 9, 1.0, 5.0)
						var col := Color("#d9632a") if f % 3 != 0 else Color("#e8b83a")
						c.plot(x + cos(ang2) * d + 1.5, y + sin(ang2) * d + 1.5, 13.0 + Kit.rr(c.sd, f + k, -3.0, 4.0), col, 1.2)
	Kit.crate(c, st, 2, 56, 4.0)


static func _ranch(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 94, 94, st["moss"], 3.0)
	Kit.yard(c, 30, 30, 70, 70, st["dirt"], 6.0)
	_workshop(c, st, 8, 8, 40, 24, {"walls": "wood_h", "base": 1.0, "wall": 9.0, "rise": 11.0, "door_l": [[6, 14], [20, 27]], "door_mat": "door"})
	_workshop(c, st, 52, 8, 72, 20, {"walls": "open", "base": 0.0, "wall": 8.0, "rise": 8.0, "old": true})
	Kit.sacks(c, st, 56, 12, 5)
	Kit.fence(c, st, 6, 30, 6, 90)
	Kit.fence(c, st, 6, 90, 90, 90)
	Kit.fence(c, st, 90, 26, 90, 90)
	Kit.fence(c, st, 46, 28, 90, 26)
	_cow(c, st, 22, 44, true, false)
	_cow(c, st, 40, 58, false, true)
	_cow(c, st, 62, 46, true, true)
	_cow(c, st, 70, 70, false, false)
	_cow(c, st, 26, 74, true, false)
	c.box(74, 80, 0, 86, 84, 2.6, st["wood"], st["water_still"], true)
	Kit.tree(c, st, 82, 36, 24.0, c.sd)


static func _fishmarket(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	_workshop(c, st, 8, 6, 30, 20, {"base": 1.0, "wall": 8.0, "rise": 10.0, "door_l": [[6, 12]], "door_mat": "door"})
	Kit.stall(c, st, 6, 30, 24, 42, st["cloth_d"])
	Kit.stall(c, st, 28, 34, 46, 46, st["cloth_c"])
	for sx: float in [8.0, 30.0]:
		var fx: float = sx
		var fy := 36.0 if sx < 20.0 else 40.0
		while fx < sx + 15.0:
			c.ellipsoid(Vector3(fx, fy, 4.3), Vector3(1.9, 0.9, 0.8), st["fish"])
			c.ellipsoid(Vector3(fx + 1.0, fy + 3.0, 4.3), Vector3(1.9, 0.9, 0.8), st["fish"])
			fx += 3.4
	_rack(c, st, 38, 12, 58, 9.0, [st["fish"]])
	_rack(c, st, 38, 20, 58, 9.0, [st["fish"]])
	Kit.barrel(c, st, 52, 34)
	Kit.barrel(c, st, 56, 38)
	Kit.barrel(c, st, 51, 41)
	Kit.crate(c, st, 10, 50, 5.0)
	Kit.crate(c, st, 17, 51, 4.0)
	Kit.banner(c, st, 58, 56, 22.0, st["cloth_d"])


## Thick-walled larder with a jar terrace for pickles and sauces.
static func _foodstore(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	_workshop(c, st, 8, 8, 44, 30, {"roof": "tile", "walls": "plaster", "base": 3.0, "wall": 13.0, "rise": 13.0, "door_l": [[8, 15], [22, 29]], "door_mat": "door", "posts": 12.0})
	c.box(8, 38, 0, 34, 58, 2.0, st["stone"], null, true)
	for j in 4:
		for i in 6:
			Kit.jar(c, st, 11.0 + i * 4.0, 41.0 + j * 4.4, 0.9 + ((i + j) % 3) * 0.12)
	Kit.sacks(c, st, 40, 40, 8)
	Kit.barrel(c, st, 52, 12)
	Kit.barrel(c, st, 56, 16)
	Kit.crate(c, st, 50, 24, 5.0)
	Kit.crate(c, st, 42, 52, 5.0)


# ---------------------------------------------------------------------------------------
# Industry
# ---------------------------------------------------------------------------------------

static func _ironmine(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 1, 1, 63, 63, st["rock"], 3.0)
	var era := int(st.era)
	Kit.peak(c, st, 22, 20, 21.0, 29.0 + 2 * era, c.sd)
	if st.nation == "china":
		Kit.peak(c, st, 11, 34, 10, 14 + 3 * era, c.sd + 6)
		_tile_roof(c, st, 17, 31, 39, 44, 11, 18 + era, 0, true)
	elif st.nation == "japan":
		for i in 2 + era:
			var x := 21 + i * 6
			for y in [39,47]:
				c.post(x, y, 0, 13, st["wood"], true)
			c.box(x - 1, 37, 12, x + 1, 49, 14, st["wood_dark"], st["deck"], false)
	# Timbered adit in the rock face.
	c.box(22, 36, 0, 34, 40, 11.0, st["wood_dark"], null, false)
	c.rect_l(22, 40, 0.0, 2.0, 10.0, 0.0, 9.0, Mat.hex("#17120f"), 0.6)
	c.line3(Vector3(20, 41, 0), Vector3(54, 50, 0.4), (st["wood_dark"] as Mat).ramp[3])
	c.line3(Vector3(20, 44, 0), Vector3(54, 53, 0.4), (st["wood_dark"] as Mat).ramp[3])
	c.box(40, 46, 1.0, 48, 52, 5.0, st["wood"], st["rock_dark"], true)
	for i in 5:
		var om: Mat = st["iron"] if i % 2 == 0 else st["rock_dark"]
		c.ellipsoid(Vector3(46.0 + (i % 3) * 4.0, 28.0 + (i / 3) * 4.0, 1.8), Vector3(2.6, 2.2, 1.9), om, 0.0, true)
	_workshop(c, st, 44, 8, 58, 20, {"base": 0.0, "wall": 7.0, "rise": 8.0, "eave": 2.5, "old": true, "door_l": [[4, 9]], "door_mat": "door"})
	Kit.logs(c, st, 6, 50, 3, 12.0)


static func _smithy(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 3.0)
	_workshop(c, st, 8, 8, 38, 28, {"roof": "tile", "walls": "stone_wall", "base": 1.5, "wall": 12.0, "rise": 12.0, "door_l": [[9, 19]], "door_mat": "door", "posts": 15.0})
	# Bloomery furnace with a glowing mouth and a tall flue.
	c.cyl(48, 16, 6.0, 0.0, 12.0, st["stone_wall"], st["stone"], true)
	var flue := 20.0 + 3 * int(st.era)
	if st.nation == "china":
		c.box(44, 12, 9, 52, 20, flue, st["stone_wall"], st["ember"], false)
		c.box(43, 11, flue - 3, 53, 21, flue - 1, st["stone"], null, false)
	elif st.nation == "japan":
		for x: int in [45, 51]:
			c.cyl(x, 16, 2.1, 10, flue - (4 if x == 51 else 0), st["mud"], st["ember"])
	else:
		c.cyl(48, 16, 3.2, 12.0, flue, st["stone_wall"], st["ember"])
	c.rect_l(42, 22, 0.0, 4.0, 8.0, 1.0, 5.0, st["ember"], 0.8, 0.25)
	c.box(16, 38, 0, 22, 42, 3.4, st["trunk"], null, true)
	c.box(15, 37.5, 3.4, 23, 42.5, 5.4, st["iron"], null, false)
	c.box(30, 38, 0, 40, 46, 3.0, st["wood"], st["water_still"], true)
	var coal := Mat.hex("#26221f")
	for i in 6:
		c.ellipsoid(Vector3(46.0 + (i % 3) * 3.6, 36.0 + (i / 3) * 3.6, 1.6), Vector3(2.4, 2.0, 1.7), coal, 0.0, true)
	for i in 4:
		c.box(8.0 + i * 3.0, 50, 0, 10.0 + i * 3.0, 58, 1.4 + (i % 2), st["iron"], null, false)
	Kit.crate(c, st, 50, 50, 5.0)


static func _carpentry(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	_workshop(c, st, 8, 8, 40, 28, {"walls": "open", "roof": "thatch", "base": 0.0, "wall": 12.0, "rise": 11.0})
	c.box(14, 14, 0, 34, 18, 4.0, st["wood_light"], null, false)
	c.box(16, 20, 0, 30, 23, 3.0, st["wood"], null, false)
	for i in 5:
		c.box(46, 8.0, i * 1.5, 58, 22, i * 1.5 + 1.3, st["wood_light"], null, i == 0)
	for i in 4:
		c.box(8, 38.0, i * 1.5, 30, 44, i * 1.5 + 1.3, st["wood_light"] if i % 2 == 0 else st["wood"], null, i == 0)
	Kit.logs(c, st, 36, 38, 4, 18.0)
	# Sawhorse with a beam being worked.
	for sx: float in [12.0, 26.0]:
		c.line3(Vector3(sx - 2, 52, 0), Vector3(sx, 52, 5), (st["wood_dark"] as Mat).ramp[4])
		c.line3(Vector3(sx + 2, 52, 0), Vector3(sx, 52, 5), (st["wood_dark"] as Mat).ramp[4])
	c.box(8, 51, 5.0, 30, 53.4, 7.2, st["trunk"], st["wood_light"], false)
	Kit.crate(c, st, 50, 48, 6.0)


## Climbing kiln on a slope, wares set out to dry.
static func _pottery(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	var era := int(st.era)
	var count := 4 + era if st.nation != "china" else 3 + era
	for i in count:
		var t := float(i) / (count - 1)
		var x := 12 + t * 32
		var h := 3.5 + t * (4.0 + era)
		if st.nation == "china":
			c.cyl(x, 14, 7, 0, h + 5, st["stone_wall"], st["mud"], true)
			c.cyl(x, 14, 4.5, h + 5, h + 7, st["mud"], st["jar_dark"])
		else:
			c.ellipsoid(Vector3(x, 14, h), Vector3(6, 7.5, 5 + t * 1.5), st["mud"], 0.0, true)
			if st.nation == "japan":
				c.box(x - 1, 7, 0, x + 1, 21, h + 3, st["stone_wall"], st["stone"], true)
	c.rect_l(6, 21.5, 0.0, 2.0, 7.0, 0.5, 4.5, st["ember"], 0.8, 0.2)
	c.cyl(50, 14, 2.2, 8.0, 17.0, st["stone_wall"], st["jar_dark"])
	_workshop(c, st, 36, 30, 58, 46, {"walls": "open", "base": 0.0, "wall": 10.0, "rise": 9.0})
	c.cyl(44, 38, 3.0, 0.0, 3.0, st["wood"], st["jar"])
	for j in 3:
		for i in 6:
			Kit.jar(c, st, 8.0 + i * 4.2, 34.0 + j * 4.6, 0.8 + ((i * 3 + j) % 4) * 0.1)
	Kit.logs(c, st, 8, 52, 4, 14.0)
	Kit.crate(c, st, 40, 52, 5.0)
	Kit.jars(c, st, 50, 52, 3, c.sd)


static func _weaver(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	_workshop(c, st, 8, 8, 44, 26, {"walls": "plaster", "base": 2.0, "wall": 11.0, "rise": 12.0, "door_l": [[6, 12], [20, 28]], "win_r": [[5, 12]]})
	_rack(c, st, 8, 36, 34, 11.0, [st["cloth_a"], st["cloth_b"], st["paper"], st["cloth_d"]])
	_rack(c, st, 8, 46, 34, 11.0, [st["cloth_c"], st["paper"], st["cloth_a"]])
	_rack(c, st, 8, 56, 34, 11.0, [st["cloth_d"], st["cloth_b"], st["paper"]])
	var dyes: Array = [st["cloth_a"], st["cloth_d"], st["cloth_c"]]
	for i in 3:
		c.cyl(44.0 + i * 6.0, 38.0, 2.6, 0.0, 3.4, st["wood"], dyes[i], true)
	Kit.sacks(c, st, 42, 48, 5)
	Kit.crate(c, st, 52, 12, 5.0)
	Kit.crate(c, st, 52, 20, 4.0)


static func _papermill(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	_workshop(c, st, 8, 8, 36, 24, {"walls": "wood_h", "base": 1.5, "wall": 10.0, "rise": 11.0, "door_l": [[8, 16]], "door_mat": "door"})
	for i in 3:
		c.box(42.0, 8.0 + i * 9.0, 0, 56.0, 15.0 + i * 9.0, 3.6, st["wood"], st["water_still"], true)
	# Boards with sheets drying in the sun.
	var tilt := Vector3(0, -0.8, 0.6).normalized()
	for i in 5:
		var bx := 8.0 + i * 7.0
		c.quad(Vector3(bx, 40.0, 0.2), Vector3(5.0, 0, 0), Vector3(0, 6.0, 9.0), st["wood_light"], tilt, 0.0, 0.0)
		c.quad(Vector3(bx + 0.6, 40.6, 0.9), Vector3(3.8, 0, 0), Vector3(0, 5.0, 7.6), st["paper"], tilt, 0.5, 0.12)
	Kit.logs(c, st, 44, 44, 4, 14.0)
	c.box(8, 52, 0, 30, 58, 1.2, st["wood_light"], st["paper"], false)
	Kit.barrel(c, st, 40, 54)


# ---------------------------------------------------------------------------------------
# Commerce
# ---------------------------------------------------------------------------------------

## A recessed upper room above a continuous tiled skirt. Paper lights hang
## below the outer corners so the frontage reads at the smallest zoom.
static func _merchant_loft(c: IsoCanvas, st: Dictionary, x: float, y: float, end: float, front: float, h: float) -> void:
	Kit.hall(c, st, x, y, end, front, {"roof":"tile_hip", "walls":"open", "paint":true, "wall":h, "rise":5.0, "eave":3.5})
	var z := h + 5.0
	var top := z + 7.0 + int(st.era)
	c.box(x + 2, y + 2, z, end - 2, front - 2, top, st["plaster"], null, false)
	var bays := maxi(2, int((end - x) / 7))
	var span := (end - x - 4) / bays
	for i in bays:
		c.rect_l(x + 2, front - 2, z, i * span + 0.8, (i + 1) * span - 0.8, 1, top - z - 1, st["door"], 0.7)
		c.rect_l(x + 2, front - 2, z, i * span, i * span + 0.8, 0, top - z, st["red"], 0.8)
	_tile_roof(c, st, x - 1, y - 1, end + 1, front + 1, top, top + 8, 0, true, true)
	for a: float in [x + 1, end - 1]:
		c.ellipsoid(Vector3(a, front + 2, h - 1), Vector3(2.1, 2.1, 2.8), st["red"])
		c.cyl(a, front + 2, 1.1, h - 4.5, h - 3.5, st["gold"])


## A split curtain beneath a shop beam, with a pale woven stripe.
static func _shop_curtain(c: IsoCanvas, st: Dictionary, x: float, front: float, n: int, z: float) -> void:
	c.box(x - 1, front - 0.5, z, x + 4 * n + 1, front + 0.6, z + 1, st["wood_dark"], null, false)
	for i in n:
		var a := x + i * 4
		c.box(a, front, z - 5, a + 3.4, front + 0.6, z, st["cloth_b"], null, false)
		c.rect_l(a, front + 0.6, z - 5, 0.3, 3.1, 0.8, 1.6, st["paper"], 0.6)


static func _shop(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.4)
	if st.nation == "china":
		if era == 0:
			_arcade(c, st, 5, 5, 26, 20, 14)
		elif era == 2:
			_merchant_loft(c, st, 5, 5, 19, 20, 11)
			Kit.stall(c, st, 21, 6, 29, 18, st["cloth_a"], 10)
		else:
			_merchant_loft(c, st, 5, 5, 26, 20, 10)
			if era == 3:
				_arcade(c, st, 5, 20, 25, 27, 11)
		c.box(6, 19, 0, 25, 25, 3.4, st["wood"], st["deck"], true)
		Kit.goods(c, st, 7, 20, 24, 24, c.sd)
		Kit.jar(c, st, 27, 26)
		return
	if st.nation == "japan":
		if era == 3:
			_machiya(c, st, 5, 5, 18, 22, 21, st["cloth_b"])
		elif era == 1:
			_arcade(c, st, 5, 5, 25, 20, 13)
			Kit.stall(c, st, 5, 20, 22, 28, st["cloth_b"], 11)
		else:
			Kit.hall(c, st, 5, 5, 21, 22, {"axis":1, "roof":"tile" if int(st.era) >= 2 else "thatch", "walls":"wood", "wall":12 + int(st.era), "rise":11, "eave":2.5, "door_l":[[2,14]], "win_r":[[3,7],[9,14]]})
		c.box(4, 22, 0, 22, 29, 2.4, st["wood"], st["deck"], false)
		_shop_curtain(c, st, 5, 23, 4, 12)
		Kit.goods(c, st, 7, 26, 20, 28, c.sd)
		Kit.barrel(c, st, 26, 19)
		Kit.banner(c, st, 26, 27, 21, st["cloth_a"])
		return
	if era == 1:
		_arcade(c, st, 5, 5, 19, 19, 15, 2)
		Kit.stall(c, st, 21, 6, 29, 18, st["cloth_d"], 8)
	elif era == 3:
		_arcade(c, st, 5, 5, 26, 17, 17, 2)
		_arcade(c, st, 5, 19, 24, 28, 9)
	else:
		Kit.hall(c, st, 5, 5, 26, 17, {"roof": "tile", "walls": "wood", "base": 1.5, "wall": 10.0, "rise": 9.0, "eave": 3.0, "door_l": [[3, 9]], "door_mat": "door", "win_r": [[3, 8]]})
	if era == 2:
		_arcade(c, st, 6, 20, 22, 28, 10)
	elif era != 3:
		Kit.stall(c, st, 6, 20, 22, 28, st["cloth_b"], 7.0)
	Kit.goods(c, st, 8, 22, 21, 27, c.sd)
	Kit.jar(c, st, 26, 24)
	Kit.jar(c, st, 27, 28, 0.8)
	Kit.banner(c, st, 28, 19, 18.0, st["cloth_a"])


static func _tavern(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	if st.nation == "china":
		if era == 0:
			_arcade(c, st, 8, 8, 44, 26, 17, 2)
		else:
			_merchant_loft(c, st, 8, 8, 44, 26, 13)
		if era == 3:
			_merchant_loft(c, st, 8, 35, 23, 49, 10)
		else:
			Kit.hall(c, st, 9, 38, 23, 51, {"roof":"tile_hip", "walls":"open", "paint":true, "wall":10, "rise":10})
		c.cyl(16, 44, 3, 2, 5, st["wood"], st["deck"])
	elif st.nation == "japan":
		for i in 2:
			var x := 7 + i * 21
			var front := 42 if i == 0 else 24
			if i == 1 and era == 0:
				Kit.stall(c, st, x, 9, x+16, front, st["cloth_d"], 11)
				continue
			if i == 0 and era == 3:
				_machiya(c, st, x, 7, 16, front, 23, st["cloth_d"])
				continue
			Kit.hall(c, st, x, 7, x + 16, front, {"roof":"tile" if int(st.era) >= 1 else "thatch", "walls":"wood", "axis":1, "wall":14 + i * 3, "rise":12, "eave":2.8, "door_l":[[2,14]], "win_r":[[3,7],[9,14]]})
			c.box(x - 1, front, 0, x + 17, front + 5, 2.4, st["wood_dark"], st["deck"], false)
			_shop_curtain(c, st, x, front + 1, 4, 12)
		for j in 3:
			Kit.barrel(c, st, 8 + j * 6, 54)
	else:
		if era == 1:
			_arcade(c, st, 8, 8, 44, 24, 16, 3)
		else:
			Kit.hall(c, st, 8, 8, 44, 24, {"base": 2.0, "wall": 10.0, "rise": 12.0, "door_l": [[5, 10], [20, 28]], "win_r": [[4, 10]]})
		if era == 3:
			_arcade(c, st, 8, 29, 22, 50, 17, 2)
		else:
			Kit.hall(c, st, 8, 28, 22, 50, {"base": 1.5, "wall": 9.0, "rise": 10.0, "axis": 1, "door_r": [[6, 12]], "door_mat": "door", "old": true})
	if era == 2:
		Kit.stall(c, st, 29, 32, 47, 43, st["cloth_b"], 13)
	elif era == 3:
		_arcade(c, st, 31, 46, 52, 58, 12, 2)
	# Low wooden platforms where guests sit.
	c.box(30, 32, 0, 46, 42, 2.6, st["wood_dark"], st["wood_light"], true)
	c.box(34, 48, 0, 50, 58, 2.6, st["wood_dark"], st["wood_light"], true)
	c.cyl(38, 37, 2.2, 2.6, 4.0, st["wood"], st["jar"])
	c.cyl(42, 53, 2.2, 2.6, 4.0, st["wood"], st["jar"])
	for i in 5:
		Kit.jar(c, st, 50.0 + (i % 2) * 4.4, 10.0 + (i / 2) * 4.6, 1.2)
	Kit.barrel(c, st, 26, 54)
	c.post(52, 34, 0.0, 20.0, st["wood_dark"])
	c.box(51.0, 33.4, 14.0, 55.0, 34.6, 20.0, st["cloth_a"], null, false)
	Kit.fence(c, st, 58, 26, 58, 60)


static func _depot(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 94, 94, st["dirt_dark"], 3.0)
	_workshop(c, st, 8, 8, 74, 30, {"roof": "tile", "walls": "wood", "base": 3.0, "wall": 14.0, "rise": 14.0, "door_l": [[8, 18], [28, 38], [48, 58]], "door_mat": "door"})
	_workshop(c, st, 8, 40, 30, 86, {"roof": "tile", "walls": "wood", "axis": 1, "base": 3.0, "wall": 13.0, "rise": 13.0, "door_r": [[8, 18], [28, 38]], "door_mat": "door"})
	for i in 6:
		Kit.crate(c, st, 42.0 + (i % 3) * 7.0, 44.0 + (i / 3) * 7.0, 6.0)
	Kit.crate(c, st, 45, 46, 5.0, 5.2)
	for i in 6:
		Kit.barrel(c, st, 70.0 + (i % 2) * 5.5, 44.0 + (i / 2) * 5.5)
	Kit.sacks(c, st, 42, 66, 9)
	Kit.logs(c, st, 60, 66, 5, 20.0)
	Kit.stone_blocks(c, st, 44, 80, 4, c.sd)
	Kit.jars(c, st, 82, 12, 6, c.sd)
	Kit.banner(c, st, 86, 86, 28.0, st["flag"])


# ---------------------------------------------------------------------------------------
# Public
# ---------------------------------------------------------------------------------------

static func _reservoir(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 1, 1, 95, 95, st["moss"], 2.5)
	c.ground(9, 9, 87, 87, st["water_still"], 1.0, 0.02)
	c.box(5, 5, 0, 91, 9, 3.0, st["stone_wall"], st["stone"], false)
	c.box(5, 9, 0, 9, 87, 3.0, st["stone_wall"], st["stone"], false)
	c.box(87, 9, 0, 91, 87, 3.0, st["stone_wall"], st["stone"], false)
	c.box(5, 87, 0, 91, 91, 3.0, st["stone_wall"], st["stone"], false)
	# Lotus leaves and a sluice gate.
	for i in 14:
		var lx := Kit.rr(c.sd, i, 14.0, 82.0)
		var ly := Kit.rr(c.sd, i + 30, 14.0, 82.0)
		c.ellipsoid(Vector3(lx, ly, 1.2), Vector3(2.2, 2.2, 0.4), st["crop_green"])
		if i % 4 == 0:
			c.plot(lx, ly, 2.4, Color("#e9a7b8"), 0.6)
	c.post(40, 91, 0.0, 12.0, st["wood_dark"], true)
	c.post(54, 91, 0.0, 12.0, st["wood_dark"], true)
	c.box(40, 90.4, 10.0, 54, 91.6, 12.0, st["wood_dark"], null, false)
	c.box(43, 90.6, 0.0, 51, 91.4, 8.0, st["wood"], null, false)
	Kit.tree(c, st, 8, 90, 20.0, c.sd, true)
	var era := int(st.era)
	if st.nation == "china":
		# A dividing causeway with inspection pavilions.
		c.box(6, 26 + era * 9, 0, 90, 32 + era * 9, 3, st["stone_wall"], st["stone"], false)
		for x: int in [15, 68]:
			Kit.hall(c, st, x, 23 + era * 9, x + 12, 35 + era * 9, {"roof":"tile_hip", "walls":"open", "paint":true, "base":3.0, "wall":8.0, "rise":8.0})
	elif st.nation == "japan":
		# A timber inspection walk turns twice over the pond.
		var bend := 27 + era * 11
		c.box(20, 6, 2, 26, bend, 3.5, st["wood_dark"], st["deck"], false)
		c.box(20, bend, 2, 66, bend + 6, 3.5, st["wood_dark"], st["deck"], false)
		c.box(60, bend + 6, 2, 66, 89, 3.5, st["wood_dark"], st["deck"], false)
		for x: int in [20, 40, 66]:
			c.cyl(x, bend, 1.3, 0, 7, st["wood"])
	else:
		for i in era + 1:
			Kit.pine(c, st, 14 + i * 21, 7, 16 + era * 3, c.sd + i)
		c.box(38, 64 - era * 8, 1, 56, 87, 3, st["wood_dark"], st["deck"], false)


## Stone-lined channel. Variant 0 runs along x, 1 along y, 2 joins both.
static func _canal(c: IsoCanvas, st: Dictionary, v: int) -> void:
	# Leave the middle of every connecting edge clear, even at a four-way junction.
	var era := int(st.era)
	for i in era + 1:
		var u := 1.0 + i * 2.15
		for side: float in [9.0, 23.0]:
			var r := 1.0 if st.nation == "korea" else 1.5
			var mat: Mat = st["wood" if st.nation == "japan" else "stone_wall"]
			for t: float in [u, 32.0 - u]:
				if v != 1:
					c.box(t - 0.9, side - r, 0, t + 0.9, side + r, 2.8 if st.nation == "china" else 1.3, mat, null, false)
				if v != 0:
					c.box(side - r, t - 0.9, 0, side + r, t + 0.9, 2.8 if st.nation == "china" else 1.3, mat, null, false)
	if v == 0 or v == 2:
		c.ground(0, 9, 32, 23, st["stone"], 0.2, -0.02)
	if v == 1 or v == 2:
		c.ground(9, 0, 23, 32, st["stone"], 0.2, -0.02)
	if v == 0 or v == 2:
		c.ground(0, 11.5, 32, 20.5, st["water_still"], 0.3, 0.0)
	if v == 1 or v == 2:
		c.ground(11.5, 0, 20.5, 32, st["water_still"], 0.3, 0.0)


static func _clinic(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	var era := int(st.era)
	if st.nation == "japan":
		for x: int in [7, 29]:
			Kit.hall(c, st, x, 6, x + 16, 26, {"axis":1, "roof":"tile", "walls":"wood", "wall":10 + era * 2 + (3 if x == 7 else 0), "door_l":[[2,7],[9,14]]})
		Kit.stall(c, st, 8, 26, 44, 32, st["cloth_c"])
	else:
		var court: bool = st.nation == "china"
		Kit.hall(c, st, 8, 8, 46, 26, {"roof":"tile_hip" if court else "tile", "walls":"plaster", "paint":court, "base":2.5, "wall":11 + 2 * era, "rise":12.0, "door_l":[[6,12],[22,30]], "win_r":[[5,12]]})
		if court:
			Kit.hall(c, st, 49, 7, 59, 30, {"roof":"tile", "walls":"open", "axis":1, "wall":9 + era, "eave":2.0})
		else:
			Kit.fence(c, st, 4, 32, 4, 44 + era * 5)
	if era == 1:
		_arcade(c,st,6,27,40,34,9)
	elif era == 2:
		Kit.stone_wall(c,st,2,2,62,62,[1,2,3],6,[2,25,39])
		_arcade(c,st,24,54,40,61,10)
	elif era == 3:
		_arcade(c,st,32,33,59,46,12)
	# Herb beds and drying trays.
	c.ground(8, 36, 30, 58, st["soil"], 0.2)
	_crop_rows(c, 10, 38, 28, 56, st["crop_green"], 3.0, 4.0, 3.0, 0.9)
	var herbs: Array = [st["crop_green"], st["crop_gold"], st["cloth_a"]]
	for i in 3:
		c.box(36.0 + i * 8.0, 36.0, 3.0, 42.0 + i * 8.0, 44.0, 3.8, st["wood_light"], herbs[i], false)
		c.post(36.5 + i * 8.0, 36.5, 0.0, 3.0, st["wood_dark"])
		c.post(41.5 + i * 8.0, 43.5, 0.0, 3.0, st["wood_dark"])
	Kit.jars(c, st, 38, 50, 5, c.sd)
	c.cyl(54, 54, 2.4, 0.0, 3.4, st["stone"], st["jar_dark"], true)
	Kit.banner(c, st, 54, 33 if st.nation == "china" else 12, 22.0, st["cloth_c"])


## Watch tower with water tubs at its foot.
static func _firehouse(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.4)
	var era := int(st.era)
	var legs: Array = [Vector2(8, 8), Vector2(20, 8), Vector2(8, 20), Vector2(20, 20)]
	for p: Vector2 in legs:
		c.post(p.x, p.y, 0.0, 24.0, st["wood_dark"], true)
	c.line3(Vector3(8, 20, 0), Vector3(20, 20, 12), (st["wood"] as Mat).ramp[3])
	c.line3(Vector3(20, 20, 0), Vector3(8, 20, 12), (st["wood"] as Mat).ramp[3])
	c.box(6, 6, 22.0, 22, 22, 24.0, st["wood_dark"], st["deck"], false)
	c.box(6, 21.4, 24.0, 22, 22, 27.5, st["wood"], null, false)
	c.box(21.4, 6, 24.0, 22, 22, 27.5, st["wood"], null, false)
	for p: Vector2 in legs:
		c.post(p.x, p.y, 24.0, 33.0, st["wood_dark"])
	var rp: Dictionary = (st["roof_thatch"] as Dictionary).duplicate()
	rp.merge({"mat": st["thatch"], "eave": st["thatch_edge"], "p": 2.4}, true)
	if st.nation == "china":
		c.box(7, 7, 0, 21, 21, 7 + 4 * era, st["stone_wall"], st["stone"], false)
		_tile_roof(c, st, 2, 2, 26, 26, 32, 42 + 2 * era, 0, true, true)
	elif st.nation == "japan":
		c.box(6, 6, 32, 22, 22, 33, st["wood_dark"], st["deck"], false)
		c.post(14, 14, 32, 39 + era * 3, st["wood_dark"], true)
		c.box(10, 13, 38 + era * 3, 18, 15, 40 + era * 3, st["wood"], null, false)
		c.cyl(14, 14, 2.3, 35 + era * 3, 38 + era * 3, st["gold"])
	else:
		if era == 1 or era == 3:
			_tile_roof(c,st,1,1,27,27,32,43,0,era==1,true)
		else:
			c.roof(4 - era, 4, 24 + era, 24, 32.0, 38 + era * 3, rp)
	if era == 1:
		c.box(5,5,10,23,23,12,st.wood_dark,st.deck,false)
	elif era == 2:
		Kit.hall(c,st,5,18,23,27,{"walls":"open","roof":"tile","rise":5,"wall":8,"eave":2})
	elif era == 3:
		_tile_roof(c,st,1,1,27,27,16,21,0,true,st.nation=="china")
	c.cyl(26, 12, 2.4, 0.0, 4.6, st["wood"], st["water_still"], true)
	c.cyl(27, 18, 2.4, 0.0, 4.6, st["wood"], st["water_still"], true)
	c.cyl(26, 26, 1.5, 0.0, 2.6, st["wood_light"], st["water_still"])
	c.line3(Vector3(4, 26, 0), Vector3(16, 27, 14), (st["wood_light"] as Mat).ramp[4])
	Kit.banner(c, st, 14, 28, 16.0, st["red"])


static func _guardpost(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.4)
	var era := int(st.era)
	if st.nation == "china":
		Kit.hall(c, st, 6, 6, 24, 20, {"roof":"tile_hip", "walls":"open", "paint":true, "base":6 + era * 3, "wall":12.0, "rise":12.0})
		c.box(12, 20, 0, 18, 24, 3 + era, st["stone"], null, false)
	elif st.nation == "japan":
		Kit.hall(c, st, 5, 5, 19, 21, {"roof":"tile", "walls":"wood", "axis":1, "wall":11 + era * 3, "win_r":[[3,12]], "door_l":[[4,10]]})
		Kit.fence(c, st, 23, 4, 23, 20, 8.0)
	else:
		Kit.hall(c, st, 6, 6, 24, 18, {"roof":"tile", "walls":"plaster", "paint":true, "base":2.5, "wall":10 + 2 * era, "rise":10.0, "eave":3.5, "door_l":[[5,12]], "door_mat":"door"})
	if era == 1:
		c.box(4,18,0,24,23,4,st.wood_dark,st.deck,false)
		Kit.stall(c,st,5,18,23,23,st.cloth_b,9)
	elif era == 2:
		Kit.stone_wall(c,st,2,2,30,30,[1,2,3],7,[2,12,21])
	elif era == 3:
		_tile_roof(c,st,1,2,28,25,11,18,0,true,st.nation!="japan")
	# Spear rack and a signal drum.
	c.post(6, 26, 0.0, 6.0, st["wood_dark"])
	c.post(14, 26, 0.0, 6.0, st["wood_dark"])
	c.line3(Vector3(6, 26, 6), Vector3(14, 26, 6), (st["wood_dark"] as Mat).ramp[4])
	for i in 3:
		c.line3(Vector3(7.5 + i * 2.6, 26, 0), Vector3(7.5 + i * 2.6, 26, 15), (st["wood_light"] as Mat).ramp[4])
		c.plot(7.5 + i * 2.6, 26, 15.8, (st["iron"] as Mat).ramp[6], 0.5)
	c.cyl(24, 25, 2.6, 2.0, 6.0, st["red"], st["paper"], true)
	Kit.banner(c, st, 27, 8, 24.0, st["flag"])


static func _taxoffice(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 2.0)
	var era := int(st.era)
	if st.nation == "japan":
		Kit.hall(c, st, 7, 7, 28, 25, {"roof":"tile", "walls":"plaster", "axis":1, "wall":18 + 3 * era, "win_l":[[4,8],[13,17]]})
		Kit.hall(c, st, 33, 7, 56, 28, {"roof":"tile", "walls":"wood", "wall":12.0, "door_l":[[4,10],[12,19]]})
		Kit.stall(c, st, 32, 28, 55, 34, st["cloth_b"])
	else:
		var court: bool = st.nation == "china"
		Kit.hall(c, st, 10, 8, 52, 26, {"roof":"tile_hip" if court else "tile", "walls":"plaster", "paint":true, "base":4.0, "wall":12 + era * 2, "rise":13.0, "door_l":[[6,12],[18,26],[32,38]], "win_r":[[5,12]]})
		if court:
			Kit.hall(c, st, 47, 34, 58, 53, {"roof":"tile", "walls":"open", "paint":true, "axis":1, "wall":10 + era})
			Kit.hall(c, st, 21, 55, 37, 61, {"roof":"tile_hip", "walls":"open", "paint":true, "rise":6.0, "eave":2.0})
	Kit.hall(c, st, 8, 34, 22, 54, {"roof": "tile", "walls": "wood", "axis": 1, "base": 2.0, "wall": 9.0, "rise": 9.0, "door_r": [[6, 13]], "door_mat": "door"})
	if era == 1:
		_arcade(c,st,8,27,49,34,10)
	elif era == 2:
		_arcade(c,st,26,34,40,46,13)
	elif era == 3:
		_tile_roof(c,st,4,2,57,32,11,17,0,true,st.nation!="japan")
		_arcade(c,st,6,54,24,61,12)
	c.box(32, 38, 0, 46, 44, 3.6, st["wood_dark"], st["wood_light"], true)
	for i in 4:
		c.cyl(34.0 + i * 3.4, 41.0, 1.0, 3.6, 4.6 + (i % 2) * 0.8, st["gold"])
	Kit.crate(c, st, 34, 50, 5.0)
	Kit.crate(c, st, 41, 51, 5.0)
	Kit.sacks(c, st, 50, 40, 5)
	Kit.stone_wall(c, st, 1, 1, 63, 63, [2, 1], 5.0, [2, 24.0, 34.0])
	Kit.banner(c, st, 56, 54, 24.0, st["gold"])


static func _roadoffice(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 30, 30, st["dirt"], 2.4)
	var era := int(st.era)
	var court: bool = st.nation == "china"
	var shed: bool = st.nation == "japan"
	Kit.hall(c, st, 5, 5, 17 if shed else 21, 19 if shed else 16, {"base":1.0, "wall":8 + 2 * era, "roof":"tile_hip" if court else ("tile" if shed else "thatch"), "walls":"open" if court else ("wood" if shed else "mud"), "paint":court, "rise":9.0, "eave":3.0, "door_l":[[5,10]], "door_mat":"door"})
	Kit.stone_blocks(c, st, 6, 21, 4, c.sd)
	if era == 1:
		Kit.stall(c,st,4,16,19,21,st.cloth_b,8)
	elif era == 2:
		Kit.hall(c,st,20,5,28,16,{"walls":"open","roof":"tile","wall":8,"rise":6,"eave":1.5})
	elif era == 3:
		_tile_roof(c,st,2,2,23,21,9,14,0,court,court)
	# Handcart and a signpost.
	c.box(17, 22, 2.0, 27, 27, 4.4, st["wood"], st["rock"], true)
	c.cyl(19, 27.4, 2.0, 0.0, 0.8, st["wood_dark"])
	c.cyl(25, 27.4, 2.0, 0.0, 0.8, st["wood_dark"])
	c.post(26, 8, 0.0, 14.0, st["wood_dark"])
	c.box(23.0, 7.6, 10.0, 29.5, 8.4, 13.0, st["wood_light"], null, false)


# ---------------------------------------------------------------------------------------
# Education and culture
# ---------------------------------------------------------------------------------------

static func _school(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	if st.nation == "china":
		# An axial academy, with paired reading galleries around a paved walk.
		c.ground(28, 23, 36, 60, st["stone"], 0.2)
		Kit.hall(c, st, 10, 7, 54, 22, {"roof":"tile_hip", "paint":true, "walls":"plaster", "wall":13 + int(st.era), "rise":13, "door_l":[[5,12],[17,27],[32,39]]})
		for x: int in [8, 44]:
			if era == 0 or (era == 1 and x == 44):
				Kit.pine(c, st, x + 6, 38, 24, c.sd + x)
				continue
			Kit.hall(c, st, x, 30, x + 12, 50, {"roof":"tile", "axis":1, "walls":"open", "wall":9, "rise":7, "eave":3})
			for i in 3:
				c.box(x + 3, 32 + i * 6, 2, x + 9, 35 + i * 6, 4, st["wood"], st["paper"], false)
		Kit.stone_wall(c, st, 3, 3, 61, 60, [1,2,3], 4, [2,26,38])
		if era == 3:
			_arcade(c, st, 15, 52, 49, 60, 15)
		else:
			Kit.hall(c, st, 24, 54, 40, 60, {"roof":"tile", "walls":"open", "paint":true, "rise":6, "wall":9, "eave":2})
		return
	if st.nation == "japan":
		# A timber classroom opens onto a long raised writing verandah.
		Kit.hall(c, st, 8, 7, 30, 43, {"roof":"tile" if int(st.era) >= 2 else "thatch", "walls":"wood", "axis":1, "base":4, "wall":13, "rise":15, "door_l":[[3,18]], "door_r":[[4,12],[14,22],[24,32]]})
		c.box(30, 6, 0, 39, 45, 4, st["wood_dark"], st["deck"], true)
		for i in 4:
			c.box(32, 10 + 8 * i, 4, 37, 15 + 8 * i, 5.8, st["wood_light"], st["paper"], false)
		c.box(11, 45, 0, 27, 50, 2, st["wood"], st["deck"], false)
		if era == 3:
			_machiya(c, st, 42, 7, 12, 30, 17, st["cloth_d"])
		else:
			Kit.pine(c, st, 51, 17, 31, c.sd)
		if era == 1:
			_arcade(c, st, 10, 45, 35, 54, 10, 2)
		Kit.boulder(c, st, 50, 33, 4, c.sd)
		_stone_lantern(c, st, 44, 48)
		Kit.fence(c, st, 57, 7, 57, 57)
		Kit.fence(c, st, 28, 57, 57, 57)
		return
	Kit.hall(c, st, 8, 8, 34, 24, {"walls": "plaster", "base": 2.5, "wall": 11.0, "rise": 12.0, "door_l": [[5, 11], [16, 22]], "win_r": [[5, 11]]})
	Kit.hall(c, st, 34, 8, 54, 24, {"walls": "open", "base": 2.5, "wall": 11.0, "rise": 12.0})
	for i in 3:
		c.box(37.0 + i * 5.5, 13.0, 2.6, 40.5 + i * 5.5, 16.0, 4.4, st["wood_light"], st["paper"], false)
	if era == 1:
		_arcade(c, st, 37, 31, 55, 46, 14, 2)
	else:
		Kit.tree(c, st, 46, 44, 32.0, c.sd)
	if era >= 2:
		_arcade(c, st, 9, 29, 24, 43, 11, 2)
	if era == 3:
		_arcade(c, st, 21, 49, 37, 57, 13)
	c.box(38, 50, 0, 54, 53, 1.6, st["stone"], null, false)
	Kit.fence(c, st, 6, 60, 60, 60)
	Kit.fence(c, st, 60, 30, 60, 60)
	Kit.jars(c, st, 10, 34, 3, c.sd)
	Kit.banner(c, st, 12, 50, 20.0, st["cloth_d"])


## Two-storey book pavilion on a stone terrace.
static func _library(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 2.0)
	var era := int(st.era)
	if st.nation == "japan":
		# Two raised archives connected by a covered wooden passage.
		for x: int in [8, 36]:
			Kit.hall(c, st, x, 8, x + 18, 40, {"axis":1, "roof":"tile", "walls":"plaster", "base":5.0, "wall":15 + era * 3 + (5 if x == 8 else 0), "rise":13.0, "win_r":[[5,10],[18,23]], "door_l":[[5,13]], "door_mat":"door"})
		Kit.hall(c, st, 11, 43, 51, 50, {"roof":"tile", "walls":"open", "rise":5.0, "wall":8.0, "eave":2.0})
		Kit.pine(c, st, 55, 52, 23, c.sd)
		return
	if st.nation == "china":
		for x: int in [7, 44]:
			Kit.hall(c, st, x, 37, x + 10, 54, {"roof":"tile_hip", "walls":"open", "paint":true, "axis":1, "wall":11 + era * 2, "rise":8.0})
		Kit.stone_wall(c, st, 2, 2, 62, 62, [0, 1, 2, 3], 5.0, [2, 24, 36])
	c.box(8, 8, 0, 50, 36, 4.0, st["stone"], null, true)
	c.box(12, 12, 4.0, 46, 32, 15.0, st["plaster"], null, false)
	for i in 5:
		c.rect_l(12, 32, 4.0, i * 8.0, i * 8.0 + 1.4, 0.0, 11.0, st["red"], 0.7)
	for i in 3:
		c.rect_r(46, 12, 4.0, i * 9.0, i * 9.0 + 1.4, 0.0, 11.0, st["red"], 0.7)
	c.rect_l(12, 32, 4.0, 13.0, 21.0, 0.0, 8.5, st["door"], 0.6)
	_tile_roof(c, st, 7, 7, 51, 37, 14.0, 20.0, 0, true, true)
	c.box(16, 15, 20.0, 42, 29, 29.0, st["wood"], null, false)
	c.rect_l(16, 29, 20.0, 4.0, 22.0, 2.0, 7.0, st["paper"], 0.6)
	c.rect_r(42, 15, 20.0, 3.0, 11.0, 2.0, 7.0, st["paper"], 0.6, 0.08)
	_tile_roof(c, st, 11 - era, 10, 47 + era, 34, 28.0, 38 + era * 3, 0, st.nation == "china", true)
	_stone_lantern(c, st, 14, 46)
	_stone_lantern(c, st, 40, 46)
	Kit.pine(c, st, 56, 30 if st.nation == "china" else 50, 26.0, c.sd)
	Kit.bush(c, st, 8, 56, 2.8, c.sd)


static func _temple(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 3, 3, 93, 93, st["dirt"], 1.5)
	if st.nation == "japan":
		# An off-axis timber pagoda, raised worship hall and approach through pines.
		c.ground(47, 45, 62, 93, st["stone"], 0.2)
		c.box(32, 10, 0, 83, 50, 5, st["wood_dark"], st["deck"], true)
		Kit.hall(c, st, 38, 14, 77, 43, {"roof":"tile_hip", "walls":"wood", "paint":true, "base":5, "wall":17, "rise":21, "eave":7, "door_l":[[3,11],[14,25],[28,36]], "win_r":[[4,11],[16,23]]})
		for i in 3:
			c.box(47, 50 + 2 * i, 0, 62, 52 + 2 * i, 4.5 - i * 1.5, st["wood"], st["deck"], false)
		if era == 0:
			_stupa(c, st, 18, 26, 3, 1.42)
			_stupa(c, st, 18, 54, 3, 1.42)
		elif era == 1:
			_stupa(c, st, 18, 39, 3, 1.65)
			_arcade(c, st, 9, 9, 26, 21, 13, 3)
		else:
			_stupa(c, st, 18, 37, 5, 1.55)
			if era == 3:
				_arcade(c, st, 32, 81, 79, 90, 18, 2)
		for y: int in [61, 76]:
			_stone_lantern(c, st, 43, y)
			_stone_lantern(c, st, 66, y)
		Kit.pine(c, st, 18, 72, 33, c.sd)
		Kit.pine(c, st, 82, 62, 31, c.sd + 3)
		if era != 3:
			_torii(c, st, 43, 66, 88, 24)
		return
	if st.nation == "china":
		# Paired side halls and an enclosed forecourt frame a tall brick pagoda.
		Kit.stone_wall(c, st, 4, 4, 92, 92, [0,1,2,3], 6, [2,38,58])
		Kit.hall(c, st, 20, 11, 76, 33, {"roof":"tile_hip", "walls":"plaster", "paint":true, "base":5, "wall":17 + int(st.era), "rise":17, "eave":6, "door_l":[[6,16],[21,35],[40,50]]})
		c.ground(42, 35, 54, 91, st["stone"], 0.2)
		for x: int in [11, 70]:
			Kit.hall(c, st, x, 44, x + 15, 74, {"roof":"tile", "axis":1, "paint":true, "walls":"plaster", "wall":12, "rise":10, "door_l":[[4,11]], "win_r":[[5,11],[18,24]]})
		if era == 1:
			for x: int in [37, 59]:
				_stupa(c, st, x, 54, 4, 1.05)
		elif era == 3:
			_stupa(c, st, 48, 54, 3, 1.40)
			_tile_roof(c, st, 11, 4, 85, 41, 18, 30, 0, true, true)
		else:
			_stupa(c, st, 48, 53, 5, 1.25)
		if era < 2:
			_arcade(c, st, 33, 79, 63, 89, 13, 2)
		else:
			_merchant_loft(c, st, 33, 77, 63, 89, 11)
		return
	c.box(14, 8, 0, 80, 40, 5.0, st["stone"], null, true)
	Kit.hall(c, st, 20, 12, 74, 36, {"roof": "tile", "walls": "plaster", "paint": true, "base": 5.0, "wall": 15.0, "rise": 18.0, "eave": 6.0, "door_l": [[7, 14], [20, 34], [40, 47]], "win_r": [[5, 10], [14, 19]]})
	c.box(40, 40, 0, 54, 46, 2.5, st["stone"], null, false)
	if int(st.era) == 0:
		_stupa(c, st, 36, 66, 3, 1.0)
		_stupa(c, st, 58, 66, 3, 1.0)
	else:
		_stupa(c, st, 47, 62, 5 if era == 1 else 3, 1.1)
	_stone_lantern(c, st, 30, 54)
	_stone_lantern(c, st, 64, 54)
	Kit.hall(c, st, 8, 52, 22, 78, {"roof": "tile", "walls": "plaster", "axis": 1, "base": 2.5, "wall": 10.0, "rise": 10.0, "door_r": [[5, 11], [16, 22]]})
	# Bell pavilion.
	Kit.hall(c, st, 72, 56, 86, 70, {"roof": "tile_hip", "walls": "open", "paint": true, "base": 2.0, "wall": 11.0, "rise": 9.0, "eave": 3.5})
	c.cyl(79, 63, 2.8, 5.0, 10.5, st["jar_dark"], st["jar_dark"])
	Kit.pine(c, st, 84, 84, 30.0, c.sd)
	Kit.pine(c, st, 10, 88, 26.0, c.sd + 3)
	if era == 3:
		_arcade(c, st, 26, 82, 69, 91, 16, 2)
	elif st.get("gate", "hall") == "torii":
		_torii(c, st, 40, 54, 90, 20.0)
	else:
		Kit.hall(c, st, 39, 86, 55, 93, {"roof": "tile", "walls": "wood", "paint": true, "base": 1.5, "wall": 10.0, "rise": 8.0, "eave": 3.0, "door_l": [[4, 12]], "door_mat": "door"})


static func _pagoda(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 3, 3, 29, 29, st["dirt"], 2.4)
	var era := int(st.era)
	var tiers := 3 if era < 2 else 5
	var scale := 1.2 + (era % 2) * 0.23
	if st.nation == "china":
		tiers += 2
		scale -= 0.2
		Kit.stone_wall(c, st, 3, 3, 29, 29, [0, 1, 2, 3], 4.0, [2, 12, 20])
	elif st.nation == "japan":
		_stone_lantern(c, st, 26, 25)
	else:
		c.box(6, 6, 0, 26, 26, 2.0, st["stone_wall"], st["stone"], false)
	_stupa(c, st, 16, 16, tiers, scale)
	Kit.bush(c, st, 5, 26, 2.2, c.sd)


static func _park(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 1, 1, 63, 63, st["moss"], 3.0)
	var era := int(st.era)
	c.ground(40, 27, 46, 62, st["dirt"], 0.1)
	# Pond with a stone edge.
	var x := 8.0
	while x <= 36.0:
		var y := 30.0
		while y <= 56.0:
			var dx := (x - 22.0) / 14.0
			var dy := (y - 43.0) / 13.0
			var r := dx * dx + dy * dy
			if r < 1.0:
				c.plot_mat(x, y, 0.2, st["water_still"] if r < 0.74 else st["stone"], c.lit(IsoCanvas.NZ) - 0.05)
			y += 0.5
		x += 0.5
	if st.nation == "japan":
		Kit.hall(c, st, 37, 8, 56, 24, {"roof":"thatch", "walls":"wood", "door_l":[[2,8],[10,16]], "wall":9 + 2 * era})
		for i in 5 + era:
			c.cyl(11 + i * 3, 42 + i % 2 * 3, 1.8, 0, 1.1, st["stone"])
	elif st.nation == "china":
		Kit.hall(c, st, 36, 8, 57, 26, {"roof":"tile_hip", "walls":"open", "paint":true, "wall":11 + 2 * era, "rise":13.0})
		c.box(9, 34 + 4 * era, 0, 37, 39 + 4 * era, 2.5, st["red"], st["deck"], false)
		Kit.fence(c, st, 9, 34 + 4 * era, 37, 34 + 4 * era, 6)
	else:
		Kit.hall(c, st, 38 - era * 3, 10, 54, 26, {"roof":"tile_hip", "walls":"open", "paint":true, "base":2.5, "wall":10 + era, "rise":9.0, "eave":4.0})
	Kit.pine(c, st, 12, 12, 30.0, c.sd)
	Kit.tree(c, st, 52, 46, 26.0, c.sd, true)
	Kit.tree(c, st, 26, 14, 22.0, c.sd + 2)
	Kit.boulder(c, st, 38, 40, 3.4, c.sd)
	Kit.boulder(c, st, 8, 28, 2.6, c.sd + 1)
	Kit.bush(c, st, 44, 56, 3.0, c.sd)
	_stone_lantern(c, st, 40, 32)


## Open stage with curtains and a yard for the audience.
static func _theatre(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 3.0)
	var era := int(st.era)
	c.box(8, 6, 0, 54, 26, 5.0, st["wood_dark"], st["deck"], true)
	if st.nation == "japan":
		c.box(9, 25, 0, 17, 57, 5, st["wood_dark"], st["deck"], false)
		Kit.hall(c, st, 19, 7, 47, 27, {"roof":"tile", "walls":"open", "base":5.0, "wall":13 + era * 2, "rise":14.0, "posts":14.0})
	elif st.nation == "china":
		Kit.hall(c, st, 10, 8, 52, 24, {"roof":"tile_hip", "walls":"open", "paint":true, "base":5.0, "wall":18 + era * 2, "rise":15.0, "posts":14.0})
		_tile_roof(c, st, 3, 2, 59, 31, 16 + era * 2, 27 + era * 2, 0, true, true)
	else:
		Kit.hall(c, st, 10, 8, 52, 24, {"roof":"tile", "walls":"open", "paint":true, "base":5.0, "wall":12 + era * 2, "rise":13.0, "eave":4.5, "posts":14.0})
	c.quad(Vector3(10, 8.4, 9.0), Vector3(42, 0, 0), Vector3(0, 0, 9.0), st["cloth_a"], IsoCanvas.NY, 0.2, -0.05)
	c.quad(Vector3(10, 8.6, 5.0), Vector3(42, 0, 0), Vector3(0, 0, 4.0), st["cloth_d"], IsoCanvas.NY, 0.25, -0.05)
	c.cyl(22, 18, 3.0, 5.0, 8.0, st["red"], st["paper"])
	c.cyl(40, 18, 2.2, 5.0, 9.0, st["wood"], st["paper"])
	for j in 2:
		for i in 4:
			c.ground(10.0 + i * 11.0, 34.0 + j * 10.0, 18.0 + i * 11.0, 40.0 + j * 10.0, st["thatch"], 0.15)
	Kit.banner(c, st, 6, 30, 26.0, st["cloth_a"])
	Kit.banner(c, st, 58, 30, 26.0, st["cloth_b"])
	Kit.banner(c, st, 32, 58, 22.0, st["cloth_d"])


## Paved square with a festival pole, lanterns and a small stage.
static func _plaza(c: IsoCanvas, st: Dictionary, v: int) -> void:
	c.ground(2, 2, 94, 94, st["stone"], 0.1, -0.04)
	var era := int(st.era)
	if st.nation == "china":
		# A broad ceremonial entrance and paired lantern standards.
		Kit.hall(c, st, 27 - era * 4, 9, 69 + era * 4, 20, {"walls":"open", "roof":"tile_hip", "paint":true, "wall":14 + 2 * era, "posts":14.0, "rise":12.0})
		for x: int in [17, 79]:
			c.post(x, 27, 0, 23, st["red"], true)
			c.ellipsoid(Vector3(x, 27, 22), Vector3(3, 3, 4), st["cloth_a"])
	elif st.nation == "japan":
		# Raised festival drum platform with striped cloth skirting.
		var h := 8 + 3 * era
		c.box(33, 33, 0, 63, 63, h, st["wood_dark"], st["deck"], false)
		for i in 6:
			var cloth: Mat = st["cloth_a" if i % 2 else "cloth_d"]
			c.rect_l(33, 63, 0, i * 5, i * 5 + 5, 2, h - 1, cloth)
			c.rect_r(63, 33, 0, i * 5, i * 5 + 5, 2, h - 1, cloth)
		c.cyl(55, 54, 4, h, h + 5, st["red"], st["paper"])
	else:
		for i in era + 1:
			var x := 17 + 17 * i
			Kit.stall(c, st, x, 12, x + 13, 22, st["cloth_b" if i % 2 else "cloth_d"])
			Kit.goods(c, st, x + 2, 15, x + 12, 21, c.sd + i)
	var k := 8.0
	while k < 94.0:
		c.line3(Vector3(k, 2, 0.15), Vector3(k, 94, 0.15), (st["stone_wall"] as Mat).ramp[3], 0.1)
		c.line3(Vector3(2, k, 0.15), Vector3(94, k, 0.15), (st["stone_wall"] as Mat).ramp[3], 0.1)
		k += 12.0
	c.ground(36, 36, 60, 60, st["dirt"], 0.2)
	c.post(48, 48, 0.0, 40.0, st["wood_dark"], true)
	c.plot(48, 48, 41.0, (st["gold"] as Mat).ramp[6], 0.6)
	var cloths: Array = [st["cloth_a"], st["cloth_b"], st["cloth_d"], st["cloth_c"]]
	var ends: Array = [Vector2(10, 10), Vector2(86, 10), Vector2(86, 86), Vector2(10, 86)]
	for i in 4:
		var e: Vector2 = ends[i]
		c.post(e.x, e.y, 0.0, 14.0, st["wood_dark"])
		c.line3(Vector3(48, 48, 38), Vector3(e.x, e.y, 14), (st["sack"] as Mat).ramp[4])
		for f in 6:
			var t := (f + 1) / 7.0
			var p := Vector3(lerpf(48, e.x, t), lerpf(48, e.y, t), lerpf(38, 14, t) - 2.6)
			c.quad(p, Vector3(1.6, 0, 0), Vector3(0, 0, 2.6), cloths[(f + i) % 4], IsoCanvas.NY, 0.6, 0.1)
	c.box(14, 40, 0, 30, 58, 3.0, st["wood_dark"], st["deck"], true)
	c.cyl(22, 49, 3.2, 3.0, 6.4, st["red"], st["paper"])
	_stone_lantern(c, st, 70, 30)
	_stone_lantern(c, st, 70, 66)
	Kit.stall(c, st, 40, 74, 58, 86, st["cloth_a"])
	Kit.goods(c, st, 42, 77, 57, 84, c.sd)


# ---------------------------------------------------------------------------------------
# Defence
# ---------------------------------------------------------------------------------------

## Keep the centreline at 16 on every side, including junctions.
static func _wall(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var e := int(st.era)
	var h := _wall_height(st)
	for axis in 2:
		if v != 2 and axis != v:
			continue
		var side := 9 if st.nation == "china" else 10
		_strip(c,axis,0,side,0,32,32-side,h,st.stone_wall,st.stone)
		match st.nation:
			"korea":
				var step := 8 if e < 2 else 6
				for y in [10,20]:
					for i in range(1,31,step):
						_strip(c,axis,i,y,h,mini(i+step-2,32),y+2,h+3,st.stone_wall,st.tile if e%2 else st.stone)
				if e >= 2:
					_strip(c,axis,0,9,3,32,23,5,st.stone,st.stone)
			"china":
				for y in [9,20]:
					_strip(c,axis,0,y,h,32,y+3,h+2,st.stone_wall,st.stone)
					for i in range(0,32,8):
						_strip(c,axis,i,y,h+2,i+4+e%2,y+3,h+5,st.stone_wall,st.tile if e>1 else st.stone)
				_strip(c,axis,0,8,h-4,32,24,h-2,st.stone,st.stone)
			"japan":
				var material: Mat = st.wood if e < 2 else st.plaster
				_strip(c,axis,0,13,h,32,19,h+7,material,st.wood_dark)
				for i in range(0,32,8):
					_strip(c,axis,i,12,h,i+1,20,h+7,st.wood_dark,st.wood)
				_strip(c,axis,0,11,h+7,32,21,h+9,st.tile,st.tile)
				if e >= 2:
					_strip(c,axis,0,8,0,32,24,4,st.stone_wall,st.stone)
	if v == 2:
		c.box(9,9,0,23,23,h+4,st.stone_wall,st.stone,false)
		if e == 3:
			_tile_roof(c,st,5,5,27,27,h+6,h+13,0,true)


static func _strip(c: IsoCanvas, axis: int, x: float, y: float, z: float, x1: float, y1: float, z1: float, side: Mat, top: Mat) -> void:
	if axis == 0:
		c.box(x,y,z,x1,y1,z1,side,top,false)
	else:
		c.box(y,x,z,y1,x1,z1,side,top,false)


static func _wall_height(st: Dictionary) -> int:
	var e := int(st.era)
	match st.nation:
		"china": return 15 + e*2
		"japan": return 6 + e*2
	return 12 + e*2


static func _gate(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var e := int(st.era)
	var axis := 1-v
	var h := maxi(16,_wall_height(st)+2)
	var jp: bool = st.nation == "japan"
	var cn: bool = st.nation == "china"
	var pier: Mat = st.wood_dark if jp and e < 2 else st.stone_wall
	for x in [0,23]:
		_strip(c,axis,x,9,0,x+9,23,h,pier,st.stone)
	_strip(c,axis,9,9,12,23,23,h,pier,st.stone)
	_strip(c,axis,9,14,0,23,16,12,st.door,st.wood)
	if cn:
		for x in [9,21]:
			_strip(c,axis,x,9,9,x+2,23,13,st.stone,st.stone)
		_strip(c,axis,2,9,h,30,23,h+10+e,st.plaster,st.red)
	elif jp:
		_strip(c,axis,2,10,h,30,22,h+7+e,st.plaster if e>=2 else st.wood,st.wood_dark)
	for x in [2,11,20,29]:
		for y in [9,22]:
			_strip(c,axis,x,y,h,x+1.5,y+1,h+10+e,st.wood_dark if jp else st.red,st.wood)
	var z := h+9+e
	var span := 6 if jp else 4
	if v == 0:
		_tile_roof(c,st,span,-2,32-span,34,z,z+9,1,cn,not jp)
	else:
		_tile_roof(c,st,-2,span,34,32-span,z,z+9,0,cn,not jp)
	if (cn and e != 0) or (not cn and e == 3):
		_strip(c,axis,7,11,z+3,25,21,z+12,st.plaster,st.wood_dark)
		_tile_roof(c,st,5,5,27,27,z+11,z+19,axis,cn,not jp)
	c.occluders.clear()


static func _tower(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var e := int(st.era)
	var z := _wall_height(st)+7
	if st.nation == "japan":
		c.box(4,4,0,28,28,z-6,st.stone_wall,st.stone)
		c.box(7,7,z-6,25,25,z+9,st.plaster if e>=2 else st.wood,st.wood_dark)
		_tile_roof(c,st,2,2,30,30,z+8,z+19)
		if e >= 2:
			c.box(10,10,z+14,22,22,z+24,st.plaster,st.wood_dark)
			_tile_roof(c,st,6,6,26,26,z+23,z+32,1)
	elif st.nation == "china":
		c.box(3,3,0,29,29,z,st.stone_wall,st.stone)
		c.box(7,7,z,25,25,z+11,st.plaster,st.red)
		for a in [7,15,24]:
			c.post(a,26,z,z+11,st.red,true)
			c.post(26,a,z,z+11,st.red,true)
		_tile_roof(c,st,1,1,31,31,z+10,z+22,0,true,true)
		if e%2:
			_tile_roof(c,st,0,0,32,32,z+2,z+10,0,true,true)
	else:
		c.box(6,6,0,26,26,z,st.stone_wall,st.stone)
		c.box(3,3,z,29,29,z+2,st.wood_dark,st.deck)
		for x in [6,16,26]:
			for y in [6,26]:
				c.post(x,y,z+2,z+14,st.red if e==1 else st.wood_dark,true)
		for y in [4,27]:
			c.box(3,y,z+5,29,y+1,z+6,st.red)
		_tile_roof(c,st,1,1,31,31,z+13,z+23,0,e==0,true)
	c.rect_l(12,29 if st.nation=="china" else (28 if st.nation=="japan" else 26),0,0,7,0,10,st.door,0.6)
	Kit.banner(c,st,28,5,z+22,st.flag)


static func _beacon(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var e := int(st.era)
	Kit.yard(c,1,1,31,31,st.dirt,2)
	var h := 6+e*2
	match st.nation:
		"korea":
			c.box(3,3,0,29,25,h,st.stone_wall,st.stone)
			for i in e+2:
				var x := 16.0+(i-(e+1)*0.5)*(22.0/(e+1))
				c.cyl(x,12,4.0-e*0.6,h,h+12,st.stone_wall,st.ember)
		"china":
			for i in 3:
				c.box(3+i*3,3+i*3,i*h,29-i*3,29-i*3,(i+1)*h,st.stone_wall,st.stone)
			c.cyl(16,16,5,h*3,h*3+3,st.iron,st.ember)
		"japan":
			for x in [7,25]:
				for y in [7,25]:
					c.post(x,y,0,h+12,st.wood_dark,true)
			for z in [5,h+10]:
				c.box(5,5,z,27,27,z+2,st.wood_dark,st.deck,false)
			c.cyl(16,16,6,h+12,h+17,st.iron,st.ember)
	Kit.logs(c,st,8,26,4,10)



static func _weapon_rack(c: IsoCanvas, st: Dictionary, x: float, y: float, n: int) -> void:
	c.post(x, y, 0.0, 6.0, st["wood_dark"])
	c.post(x + n * 2.6 + 1.0, y, 0.0, 6.0, st["wood_dark"])
	c.line3(Vector3(x, y, 6), Vector3(x + n * 2.6 + 1.0, y, 6), (st["wood_dark"] as Mat).ramp[4])
	for i in n:
		c.line3(Vector3(x + 1.5 + i * 2.6, y, 0), Vector3(x + 1.5 + i * 2.6, y, 15), (st["wood_light"] as Mat).ramp[4])
		c.plot(x + 1.5 + i * 2.6, y, 15.8, (st["iron"] as Mat).ramp[6], 0.5)


static func _dummy(c: IsoCanvas, st: Dictionary, x: float, y: float) -> void:
	c.post(x, y, 0.0, 9.0, st["wood_dark"])
	c.ellipsoid(Vector3(x, y, 7.5), Vector3(2.2, 2.2, 3.0), st["thatch"], 0.0, true)
	c.line3(Vector3(x - 3, y, 8), Vector3(x + 3, y, 8), (st["wood"] as Mat).ramp[4])


static func _barracks(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 94, 94, st["dirt"], 2.0)
	_workshop(c, st, 12, 8, 74, 30, {"roof": "tile", "walls": "plaster", "paint": true, "base": 3.5, "wall": 12.0, "rise": 13.0,
		"door_l": [[8, 15], [26, 36], [46, 53]], "win_r": [[6, 13]]})
	_workshop(c, st, 8, 38, 28, 84, {"roof": "tile", "walls": "wood", "axis": 1, "base": 2.0, "wall": 10.0, "rise": 10.0,
		"door_r": [[8, 15], [28, 35]], "door_mat": "door"})
	# Drill ground: straw dummies, an archery butt and weapon racks.
	_dummy(c, st, 44, 50)
	_dummy(c, st, 54, 56)
	_dummy(c, st, 44, 64)
	c.box(76, 44, 0, 79, 56, 9.0, st["thatch"], null, true)
	c.cyl(77.5, 50, 2.2, 3.0, 3.6, st["red"])
	_weapon_rack(c, st, 38, 80, 5)
	_weapon_rack(c, st, 58, 82, 4)
	c.cyl(84, 70, 3.2, 2.0, 7.0, st["red"], st["paper"], true)
	Kit.stone_wall(c, st, 1, 1, 95, 95, [2, 1], 6.0, [2, 34.0, 50.0])
	Kit.banner(c, st, 88, 12, 30.0, st["flag"])
	Kit.banner(c, st, 88, 88, 26.0, st["red"])


static func _armory(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt_dark"], 2.6)
	_workshop(c, st, 8, 8, 42, 28, {"roof": "tile", "walls": "wood", "base": 2.0, "wall": 11.0, "rise": 12.0,
		"door_l": [[9, 18]], "door_mat": "door", "posts": 14.0})
	# Small forge, a grindstone, finished spears and shields.
	c.cyl(50, 16, 5.0, 0.0, 10.0, st["stone_wall"], st["ember"], true)
	c.cyl(50, 16, 2.6, 10.0, 20.0, st["stone_wall"], st["stone"])
	c.cyl(12, 40, 3.0, 2.0, 4.0, st["stone"], st["stone"], true)
	c.post(12, 40, 0.0, 2.0, st["wood_dark"], true)
	_weapon_rack(c, st, 22, 40, 5)
	_weapon_rack(c, st, 22, 52, 5)
	for i in 3:
		c.cyl(46.0 + i * 5.0, 44.0, 2.6, 0.5, 5.5, st["wood"], st["red"] if i != 1 else st["flag"])
	Kit.crate(c, st, 46, 52, 5.0)
	Kit.crate(c, st, 53, 53, 4.5)
	for i in 3:
		c.box(8.0 + i * 3.0, 52, 0, 10.0 + i * 3.0, 59, 1.4 + (i % 2), st["iron"], null, false)
	Kit.banner(c, st, 58, 8, 24.0, st["red"])


static func _tent(c: IsoCanvas, st: Dictionary, x0: float, y0: float, x1: float, y1: float, hgt: float, cloth: Mat, axis: int) -> void:
	var rp: Dictionary = (st["roof_thatch"] as Dictionary).duplicate()
	rp.merge({"mat": cloth, "eave": st["wood_dark"], "ridge": st["wood_dark"], "gable": cloth, "type": IsoCanvas.GABLE, "axis": axis, "p": 1.0}, true)
	c.roof(x0, y0, x1, y1, 0.6, hgt, rp)


## Field camp where one company is quartered.
static func _camp(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 2.6)
	var e := int(st.era)
	match st.nation:
		"korea":
			_tent(c,st,6,6,30+e*3,24,12+e*2,st.sack,0)
			_tent(c,st,39,9,55,27,11,st.cloth_a,1)
			_tent(c,st,8,32,24,54,11+e,st.sack,1)
		"china":
			_tent(c,st,7,5,55,24,15+e*2,st.cloth_a,0)
			for x in [5,19]:
				_tent(c,st,x,29,x+12,53,9+e,st.sack,1)
			Kit.banner(c,st,6,24,24+e*3,st.flag)
		"japan":
			_tent(c,st,7,6,23,48,11+e*2,st.cloth_c,1)
			_tent(c,st,28,8,51,24,12+e,st.sack,0)
			c.box(4,52,0,30,53,10+e,st.cloth_c)
			c.box(52,5,0,53,27,10+e,st.cloth_c)
	# Fire, a cauldron, stacked spears.
	for i in 3:
		c.box(38.0 + i * 1.6, 40, 0, 39.2 + i * 1.6, 47, 1.2, st["trunk"], null, false)
	c.ellipsoid(Vector3(40.5, 43.5, 2.4), Vector3(2.2, 2.2, 2.6), st["ember"], 0.25, false)
	c.cyl(48, 44, 2.4, 0.0, 3.6, st["iron"], st["water_still"], true)
	_weapon_rack(c, st, 34, 54, 5)
	Kit.fence(c, st, 2, 2, 62, 2, 6.0)
	Kit.fence(c, st, 2, 2, 2, 62, 6.0)
	Kit.fence(c, st, 62, 2, 62, 26, 6.0)
	Kit.fence(c, st, 62, 40, 62, 62, 6.0)
	Kit.fence(c, st, 2, 62, 62, 62, 6.0)
	Kit.banner(c, st, 56, 32, 30.0, st["flag"])


# ---------------------------------------------------------------------------------------
# Sea trade
# ---------------------------------------------------------------------------------------

## Shipyard on the shore: a hull on the stocks, a timber shed and seasoning logs.
static func _shipyard(c: IsoCanvas, st: Dictionary, v: int) -> void:
	Kit.yard(c, 2, 2, 94, 94, st["dirt"], 2.4)
	_workshop(c, st, 8, 8, 44, 28, {"walls": "wood", "base": 2.0, "wall": 11.0, "rise": 11.0, "door_l": [[8, 18], [24, 31]], "door_mat": "door"})
	# Slipway of timbers with a hull under construction.
	var era := int(st.era)
	var beam := 19 + 3 * era
	if st.nation == "china":
		for x: int in [36, 82]:
			c.post(x, 48, 0, beam, st["red"], true)
			c.post(x, 80, 0, beam, st["red"], true)
			c.box(x - 1, 45, beam, x + 1, 83, beam + 2, st["wood_dark"], st["deck"], false)
			c.line3(Vector3(x, 64, beam), Vector3(x, 64, 9), (st["sack"] as Mat).ramp[4])
	elif st.nation == "japan":
		for i in 2 + era:
			var x := 36 + 46.0 * i / (1 + era)
			for y: int in [48,80]:
				c.line3(Vector3(x, y, 0), Vector3(x, 64, beam), (st["wood_light"] as Mat).ramp[5])
		c.box(34, 63, beam, 84, 65, beam + 1.5, st["wood_dark"], st["deck"], false)
	else:
		Kit.hall(c, st, 8, 54, 21, 72 + 3 * era, {"walls":"open", "axis":1, "base":0, "wall":9, "rise":7, "eave":2})
	for i in 6:
		c.box(30.0 + i * 10.0, 50, 0, 33.0 + i * 10.0, 78, 1.6, st["wood_dark"], null, false)
	Kit.boat(c, st, 60, 64, 54.0, 9.0, true, false, 3.0)
	for p: Vector2 in [Vector2(40, 52), Vector2(60, 51), Vector2(80, 52), Vector2(40, 77), Vector2(60, 78), Vector2(80, 77)]:
		c.post(p.x, p.y, 0.0, 15.0, st["wood_light"])
	c.line3(Vector3(40, 77, 14), Vector3(80, 77, 14), (st["wood_light"] as Mat).ramp[4])
	c.line3(Vector3(40, 52, 14), Vector3(80, 52, 14), (st["wood_light"] as Mat).ramp[3])
	c.post(60, 64, 3.0, 26.0, st["wood_dark"], true)
	Kit.logs(c, st, 52, 12, 6, 16.0)
	Kit.logs(c, st, 52, 26, 5, 16.0)
	Kit.crate(c, st, 76, 14, 5.0)
	Kit.barrel(c, st, 84, 16)
	Kit.barrel(c, st, 86, 24)
	c.box(10, 40, 0, 22, 46, 3.4, st["wood"], st["wood_light"], true)
	Kit.sacks(c, st, 12, 84, 5)
	Kit.banner(c, st, 88, 88, 26.0, st["flag"])
	c.occluders.clear()


## Trade office: where foreign cargoes are weighed, taxed and bargained over.
static func _tradepost(c: IsoCanvas, st: Dictionary, v: int) -> void:
	var era := int(st.era)
	Kit.yard(c, 2, 2, 62, 62, st["dirt"], 2.0)
	if st.nation == "china":
		if era == 0:
			_arcade(c, st, 7, 8, 53, 27, 18)
		elif era == 2:
			for x: int in [7, 34]:
				_merchant_loft(c, st, x, 8, x + 20, 27, 10)
		else:
			_merchant_loft(c, st, 8, 8, 50, 27, 13)
			if era == 3:
				_arcade(c, st, 43, 33, 55, 54, 13)
		Kit.stone_wall(c, st, 3, 3, 60, 61, [1,2,3], 4, [2,25,44])
	elif st.nation == "japan":
		# Parallel storehouses face the weighing yard, each with a curtained bay.
		for i in 3:
			var x := 6 + i * 17
			if era == 0 and i != 1:
				Kit.stall(c, st, x, 9, x+13, 26, st["cloth_d"])
				Kit.sacks(c, st, x+3, 18, 4)
				continue
			if era == 1 and i == 2:
				_arcade(c, st, x, 6, x+13, 26, 9)
				continue
			if era == 3:
				_machiya(c, st, x, 6, 13, 26, 17 if i == 0 else 22, st["cloth_b"])
				continue
			Kit.hall(c, st, x, 6, x + 13, 26, {"roof":"tile", "walls":"plaster" if i == 1 else "wood", "axis":1, "base":3, "wall":12 + int(st.era) + (4 if i == 1 else 0), "rise":10, "eave":2, "door_l":[[2,11]], "door_mat":"door", "win_r":[[4,9],[12,17]]})
			_shop_curtain(c, st, x + 1, 27, 3, 12)
		c.box(4, 27, 0, 55, 32, 2.5, st["wood_dark"], st["deck"], false)
	elif era == 1:
		for x: int in [7, 32]:
			_arcade(c, st, x, 8, x+20, 28, 16, 3)
	elif era == 3:
		_arcade(c, st, 8, 8, 50, 28, 17, 3)
		_arcade(c, st, 42, 32, 55, 51, 12)
	else:
		if era == 2:
			_arcade(c, st, 29, 34, 54, 45, 13)
		Kit.hall(c, st, 8, 8, 50, 28, {"roof": "tile", "walls": "plaster", "paint": true, "base": 4.0, "wall": 12.0, "rise": 13.0,
			"door_l": [[6, 13], [18, 26], [31, 37]], "win_r": [[5, 12]]})
	Kit.stall(c, st, 8, 36, 24, 46, st["cloth_b"], 9.0)
	Kit.goods(c, st, 9, 37, 23, 44, c.sd)
	# Scales, bales of silk, jars of spice and chests of coin.
	c.post(34, 40, 0.0, 10.0, st["wood_dark"], true)
	c.line3(Vector3(29, 40, 10), Vector3(39, 40, 10), (st["gold"] as Mat).ramp[5])
	c.cyl(29.5, 40, 2.0, 5.5, 6.2, st["gold"])
	c.cyl(38.5, 40, 2.0, 6.5, 7.2, st["gold"])
	Kit.crate(c, st, 44, 38, 5.5)
	Kit.crate(c, st, 51, 39, 5.0)
	Kit.crate(c, st, 46, 46, 4.5, 0.0)
	Kit.jars(c, st, 30, 52, 4, c.sd + 3)
	Kit.sacks(c, st, 46, 54, 5)
	for i in 3:
		c.box(10.0 + i * 5.0, 52, 0, 14.0 + i * 5.0, 57, 3.0, [st["cloth_a"], st["cloth_c"], st["cloth_d"]][i], null, false)
	Kit.banner(c, st, 57, 10, 30.0, st["gold"])
	Kit.banner(c, st, 57, 56, 24.0, st["flag"])
