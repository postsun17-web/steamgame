class_name UiGen
extends RefCounted
## Paints the interface art: nine-patch frames (dark teal lacquer, wood band, brass
## fittings) and the small resource / tool icons. Written to ui.png + icons.png, with
## their layout in ui.json.

static var OUTLINE := Color("#06161a")
static var TEAL := Color("#10343a")
static var TEAL_LINE := Color("#154047")
static var TEAL_DEEP := Color("#0a2327")
static var BTN := Color("#1a4950")
static var BTN_HOVER := Color("#236069")
static var BTN_DOWN := Color("#0e2d32")
static var BTN_OFF := Color("#17343a")
static var TIP := Color("#0c2a2f")
const WOOD_L := Color("#9a6c41")
const WOOD_M := Color("#7b5231")
const WOOD_D := Color("#573820")
const GOLD := Color("#d8b25a")
const GOLD_L := Color("#f3dc8f")
const GOLD_D := Color("#94753a")

const ICON := 16
const ICONS := {
	"coin": [
		"................",
		".....oooooo.....",
		"...ooYYYYYYoo...",
		"..oYYyyyyyyYYo..",
		"..oYyyYYYYyyYo..",
		".oYyyYooooYyyYo.",
		".oYyyYo..oYyyYo.",
		".oYyyYo..oYyyYo.",
		".oYyyYooooYyDYo.",
		"..oYyyYYYYyDYo..",
		"..oYYyyyyDDYYo..",
		"...ooYYYYYYoo...",
		".....oooooo.....",
		"................",
		"................",
		"................",
	],
	"pop": [
		"................",
		"......oooo......",
		".....ohhhho.....",
		".....ohssho.....",
		".....osssso.....",
		"......osso......",
		"....oowwwwoo....",
		"...owwwwwwwwo...",
		"..owwwwwwwwwwo..",
		"..owwowwwwowwo..",
		"..owwowwwwowwo..",
		"..ossoowwoosso..",
		"...oo.owwo.oo...",
		"......oooo......",
		"................",
		"................",
	],
	"food": [
		"................",
		"................",
		"......WWWW......",
		"....WWwwwwWW....",
		"...WwwwWWwwwW...",
		"..WwwWwwwwWwwW..",
		".oooooooooooooo.",
		".obBbbbbbbbbbbo.",
		"..obBbbbbbbbbo..",
		"..obbbbbbbbbbo..",
		"...obbbbbbbbo...",
		"....oobbbboo....",
		".....obbbbo.....",
		"....oooooooo....",
		"................",
		"................",
	],
	"mood": [
		"................",
		"................",
		"..ooo....ooo....",
		".orrro..orrro...",
		"orRRrroorrrrro..",
		"orRrrrrrrrrrro..",
		"orrrrrrrrrrrro..",
		"orrrrrrrrrrrro..",
		".orrrrrrrrrro...",
		"..orrrrrrrro....",
		"...orrrrrro.....",
		"....orrrro......",
		".....orro.......",
		"......oo........",
		"................",
		"................",
	],
	"wood": [
		"................",
		"................",
		".....ooooooooo..",
		"....oeeobBbbbbo.",
		"...oeEeobbbbBbo.",
		"...oeEeobbbbbbo.",
		"....oeeobbBbbbo.",
		"..oooooooooooo..",
		".oeeobbbbBbbo...",
		"oeEeobBbbbbbo...",
		"oeEeobbbbbBbo...",
		".oeeobbbbbbbo...",
		"..oooooooooo....",
		"................",
		"................",
		"................",
	],
	"stone": [
		"................",
		"................",
		"......ooooooo...",
		".....osSSsssso..",
		".....osSssssdo..",
		".....osssssddo..",
		"..oooooooooooo..",
		".osSSssoosSSsso.",
		".osSsssoosSsssdo",
		".osssssoossssddo",
		".ossssdoosssdddo",
		"..oooooooooooo..",
		"................",
		"................",
		"................",
		"................",
	],
	"undo": [
		"................",
		"................",
		".....o..........",
		"....opo.........",
		"...oppoooooo....",
		"..oppppppppPo...",
		"...oppooooppPo..",
		"....opo...oppo..",
		".....o....oppo..",
		"..........oppo..",
		".........oppPo..",
		"....oooooppPo...",
		"....opppppPo....",
		"....oooooooo....",
		"................",
		"................",
	],
	"demolish": [
		"................",
		"....ooooooo.....",
		"..oogggggggoo...",
		".ogGGoooooGGgo..",
		".ogo.....ooGgo..",
		".oo.....owwogo..",
		".......owwo.oo..",
		"......owwo......",
		".....owwo.......",
		"....owWo........",
		"...owWo.........",
		"..owWo..........",
		".owWo...........",
		".ooo............",
		"................",
		"................",
	],
}
const ICON_COLORS := {
	"o": Color("#1b1410"), "Y": Color("#e3bd52"), "y": Color("#f6e08f"), "D": Color("#b08a34"),
	"h": Color("#2b2320"), "s": Color("#e6b98c"), "w": Color("#ece4d0"),
	"W": Color("#ffffff"), "b": Color("#8a5a34"), "B": Color("#a97445"),
	"r": Color("#d9553f"), "R": Color("#f5a48e"),
	"e": Color("#dab57c"), "E": Color("#b58852"),
	"S": Color("#c9ced2"), "d": Color("#737a82"),
	"p": Color("#f1e8d2"), "P": Color("#c9bfa5"),
	"g": Color("#aeb5bc"), "G": Color("#dfe3e6"),
}
## Second meaning of a few letters depending on the icon.
const ICON_OVERRIDES := {
	"stone": {"s": Color("#9aa1a8")},
	"demolish": {"w": Color("#a8743f"), "W": Color("#c48f55")},
	"food": {"w": Color("#e9e2cf")},
}


static func _hash(x: int, y: int, s: int) -> float:
	return Mat.hash2(x, y, s)


## Generic framed box. `bands` lists the rings from the outside in; each is
## {"n": thickness, "c": Color, "lit": bool, "grain": bool}. The centre is `fill`,
## optionally with the lattice pattern. `fittings` adds brass corner plates.
static func _box(size: int, bands: Array, fill: Color, lattice: bool, fittings: int, alpha: float = 1.0) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var total := 0
	for b in bands:
		total += int(b["n"])
	for y in size:
		for x in size:
			var dx := mini(x, size - 1 - x)
			var dy := mini(y, size - 1 - y)
			var d := mini(dx, dy)
			var top_left := (y == d and y < size / 2) or (x == d and x < size / 2)
			if y == d and x == d:
				top_left = x < size / 2 and y < size / 2
			var c := fill
			if d >= total:
				if lattice and ((x + y) % 8 == 0 or (x - y + 64) % 8 == 0):
					c = TEAL_LINE
				elif lattice and _hash(x % 32, y % 32, 7) > 0.93:
					c = fill.darkened(0.08)
				# Soft shadow under the inner edge of the frame.
				if d == total and (y == d and y < size / 2):
					c = c.darkened(0.25)
			else:
				var acc := 0
				for b in bands:
					acc += int(b["n"])
					if d < acc:
						c = b["c"]
						if b.get("grain", false):
							var along := x if (dy <= dx) else y
							var g := _hash((along % 32) / 3, d, 11)
							if g > 0.72:
								c = c.lightened(0.1)
							elif g < 0.2:
								c = c.darkened(0.12)
						if b.get("lit", false):
							c = c.lightened(0.16) if top_left else c.darkened(0.18)
						break
			c.a *= alpha
			img.set_pixel(x, y, c)
	if fittings > 0:
		for corner in 4:
			var cx := 0 if corner % 2 == 0 else size - fittings
			var cy := 0 if corner < 2 else size - fittings
			for j in fittings:
				for i in fittings:
					var edge := i == 0 or j == 0 or i == fittings - 1 or j == fittings - 1
					var c := OUTLINE if edge else GOLD
					if not edge:
						if i == 1 or j == 1:
							c = GOLD_L
						elif i == fittings - 2 or j == fittings - 2:
							c = GOLD_D
						if i == fittings / 2 and j == fittings / 2:
							c = GOLD_D.darkened(0.3)
					img.set_pixel(cx + i, cy + j, c)
	return img


static func _button(border: Color, face: Color, pressed: bool) -> Image:
	var size := 24
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := mini(mini(x, size - 1 - x), mini(y, size - 1 - y))
			var c := face
			if d == 0:
				c = OUTLINE
			elif d == 1:
				c = border
				var tl := (y == 1) or (x == 1)
				c = c.lightened(0.12) if tl else c.darkened(0.15)
			elif d == 2:
				if pressed:
					c = face.darkened(0.3) if (y == 2 or x == 2) else face
				else:
					c = face.lightened(0.16) if y == 2 else (face.darkened(0.22) if y == size - 3 else face)
			# Round the corners by one pixel.
			if (x == 0 or x == size - 1) and (y == 0 or y == size - 1):
				c = Color(0, 0, 0, 0)
			img.set_pixel(x, y, c)
	return img


static func _icon(icon_name: String) -> Image:
	var rows: Array = ICONS[icon_name]
	var over: Dictionary = ICON_OVERRIDES.get(icon_name, {})
	var img := Image.create(ICON, ICON, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in mini(rows.size(), ICON):
		var row: String = rows[y]
		for x in mini(row.length(), ICON):
			var ch := row[x]
			if over.has(ch):
				img.set_pixel(x, y, over[ch])
			elif ICON_COLORS.has(ch):
				img.set_pixel(x, y, ICON_COLORS[ch])
	return img


## One interface skin per nation: lacquer colour of the panels and buttons. The frame
## (wood band, brass fittings) and the layout are the same, so one ui.json serves all.
const SKINS := {
	"korea": ["#06161a", "#10343a", "#154047", "#0a2327", "#1a4950", "#236069", "#0e2d32", "#17343a", "#0c2a2f"],
	"china": ["#1a0908", "#3a1617", "#471c1d", "#270e0f", "#55211f", "#6e2b27", "#321211", "#3a2524", "#2c1011"],
	"japan": ["#070b18", "#172340", "#1d2c4f", "#0e162b", "#243a66", "#2f4b82", "#111c38", "#222b40", "#101a33"],
}


static func write(out_dir: String) -> void:
	for skin: String in SKINS:
		var p: Array = SKINS[skin]
		OUTLINE = Color(p[0] as String)
		TEAL = Color(p[1] as String)
		TEAL_LINE = Color(p[2] as String)
		TEAL_DEEP = Color(p[3] as String)
		BTN = Color(p[4] as String)
		BTN_HOVER = Color(p[5] as String)
		BTN_DOWN = Color(p[6] as String)
		BTN_OFF = Color(p[7] as String)
		TIP = Color(p[8] as String)
		_write_skin(out_dir, skin)


static func _write_skin(out_dir: String, skin: String) -> void:
	var wood := [
		{"n": 1, "c": OUTLINE},
		{"n": 1, "c": WOOD_L, "grain": true},
		{"n": 2, "c": WOOD_M, "grain": true},
		{"n": 1, "c": WOOD_D, "grain": true},
		{"n": 1, "c": GOLD, "lit": true},
		{"n": 1, "c": OUTLINE},
	]
	var thick := [
		{"n": 1, "c": OUTLINE},
		{"n": 1, "c": WOOD_L, "grain": true},
		{"n": 3, "c": WOOD_M, "grain": true},
		{"n": 1, "c": WOOD_D, "grain": true},
		{"n": 1, "c": GOLD, "lit": true},
		{"n": 1, "c": OUTLINE},
	]
	var slim := [
		{"n": 1, "c": OUTLINE},
		{"n": 2, "c": WOOD_M, "grain": true},
		{"n": 1, "c": GOLD, "lit": true},
		{"n": 1, "c": OUTLINE},
	]
	var boxes := [
		{"name": "panel", "img": _box(48, wood, TEAL, true, 7), "m": 8},
		{"name": "window", "img": _box(50, thick, TEAL, true, 9), "m": 9},
		{"name": "bar", "img": _box(48, slim, TEAL, true, 0), "m": 8},
		{"name": "btn", "img": _button(GOLD_D, BTN, false), "m": 5},
		{"name": "btn_hover", "img": _button(GOLD_L, BTN_HOVER, false), "m": 5},
		{"name": "btn_down", "img": _button(GOLD, BTN_DOWN, true), "m": 5},
		{"name": "btn_off", "img": _button(Color("#4d5b58"), BTN_OFF, false), "m": 5},
		{"name": "inset", "img": _box(24, [{"n": 1, "c": GOLD_D}, {"n": 1, "c": OUTLINE}], TEAL_DEEP, false, 0), "m": 4},
		{"name": "inset_focus", "img": _box(24, [{"n": 1, "c": GOLD_L}, {"n": 1, "c": OUTLINE}], TEAL_DEEP, false, 0), "m": 4},
		{"name": "tip", "img": _box(24, [{"n": 1, "c": OUTLINE}, {"n": 1, "c": GOLD_D}], TIP, false, 0, 0.96), "m": 4},
	]
	var atlas := Image.create(256, 128, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var meta := {}
	var x := 1
	var y := 1
	var row_h := 0
	for b in boxes:
		var img: Image = b["img"]
		if x + img.get_width() + 1 > atlas.get_width():
			x = 1
			y += row_h + 1
			row_h = 0
		atlas.blit_rect(img, Rect2i(0, 0, img.get_width(), img.get_height()), Vector2i(x, y))
		meta[b["name"]] = {"x": x, "y": y, "w": img.get_width(), "h": img.get_height(), "m": b["m"]}
		x += img.get_width() + 1
		row_h = maxi(row_h, img.get_height())
	atlas.save_png(out_dir + "ui_%s.png" % skin)

	var names: Array = ICONS.keys()
	var icons := Image.create(ICON * names.size(), ICON, false, Image.FORMAT_RGBA8)
	icons.fill(Color(0, 0, 0, 0))
	var icon_meta := {}
	for i in names.size():
		icons.blit_rect(_icon(names[i]), Rect2i(0, 0, ICON, ICON), Vector2i(i * ICON, 0))
		icon_meta[names[i]] = {"x": i * ICON, "y": 0, "w": ICON, "h": ICON}
	icons.save_png(out_dir + "icons.png")

	var f := FileAccess.open(out_dir + "ui.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"boxes": meta, "icons": icon_meta}, "\t"))
	f.close()
	print("  ui.png %dx%d, icons.png %d icons" % [atlas.get_width(), atlas.get_height(), names.size()])
