class_name WalkerGen
extends RefCounted
## Draws the little people: one row per role, 4 directions x 4 walk frames each.
## Direction 0 walks toward +x (down-right on screen) and is drawn as a front view;
## direction 2 walks toward -x (up-left) and is a back view; 1 and 3 are their mirrors.

const W := AtlasLayout.WALKER_W
const H := AtlasLayout.WALKER_H
const SKIN := Color("#e6b98c")
const HAIR := Color("#2b2320")
const SHOE := Color("#3d3128")
const WOOD := Color("#7d5636")
const IRON := Color("#8a8f98")
const STRAW := Color("#d2b76c")
const LINE := Color(0.14, 0.11, 0.1, 0.92)
const SHADOW := Color(0.05, 0.07, 0.14, 0.34)

var st: Dictionary
var img: Image


func _init(style: Dictionary) -> void:
	st = style


## Look of each role for the Unified Silla setting. Keys: top, bottom, skirt, hat, item,
## sash, hair, skin, small.
func looks() -> Array[Dictionary]:
	var a: Array[Dictionary] = []
	a.resize(Roles.COUNT)
	a[Roles.CITIZEN] = {"top": "#ece4d0", "bottom": "#d5ccb6", "hat": "topknot"}
	a[Roles.WOMAN] = {"top": "#e9d7b7", "bottom": "#5d7fa6", "skirt": true, "hat": "bun", "sash": "#b8553f"}
	a[Roles.FARMER] = {"top": "#d8c9a2", "bottom": "#c9bd9c", "hat": "straw", "item": "hoe"}
	a[Roles.FISHER] = {"top": "#6f8ea3", "bottom": "#d2c8ad", "hat": "band", "band": "#e8e2cf", "item": "fish"}
	a[Roles.VENDOR] = {"top": "#e3cfa6", "bottom": "#b8553f", "skirt": true, "hat": "basket"}
	a[Roles.PORTER] = {"top": "#b99a6e", "bottom": "#cfc5aa", "hat": "band", "band": "#d9d2bb", "item": "jige"}
	a[Roles.WORKER] = {"top": "#9c7a55", "bottom": "#c9bfa5", "hat": "band", "band": "#c9a24a", "item": "axe"}
	a[Roles.PHYSICIAN] = {"top": "#4f8069", "bottom": "#4f8069", "skirt": true, "hat": "cap", "item": "box"}
	a[Roles.TEACHER] = {"top": "#5b6f8d", "bottom": "#5b6f8d", "skirt": true, "hat": "cap", "item": "scroll"}
	a[Roles.MONK] = {"top": "#8f8e86", "bottom": "#8f8e86", "skirt": true, "hat": "shaved", "sash": "#8a4a32", "item": "staff"}
	a[Roles.GUARD] = {"top": "#a8472f", "bottom": "#4a4a52", "hat": "helmet", "item": "spear", "sash": "#3a3a40"}
	a[Roles.FIREMAN] = {"top": "#c9bfa5", "bottom": "#6a5a48", "hat": "band", "band": "#c0392b", "item": "bucket"}
	a[Roles.FOREIGNER] = {"top": "#7c5290", "bottom": "#7c5290", "skirt": true, "hat": "turban", "sash": "#d9b24a", "skin": "#c99a6e"}
	a[Roles.MIGRANT] = {"top": "#b3a585", "bottom": "#a59878", "hat": "straw", "item": "bundle"}
	a[Roles.WATER] = {"top": "#e6d8ba", "bottom": "#7a9a72", "skirt": true, "hat": "jar"}
	a[Roles.OFFICIAL] = {"top": "#8c3a4d", "bottom": "#8c3a4d", "skirt": true, "hat": "wing_cap", "sash": "#d9b24a"}
	a[Roles.SPEARMAN] = {"top": "#6c6f78", "bottom": "#4f4a44", "hat": "helmet", "item": "spear", "sash": "#a8472f"}
	a[Roles.ARCHER] = {"top": "#7a6a4a", "bottom": "#4f4a44", "hat": "helmet", "item": "bow", "sash": "#2f7f86"}
	a[Roles.RAIDER] = {"top": "#4a4a57", "bottom": "#3a3a44", "hat": "band", "band": "#a8472f", "item": "sword"}
	a[Roles.CHILD] = {"top": "#e3c96a", "bottom": "#d5ccb6", "hat": "none", "small": true}
	a[Roles.PERFORMER] = {"top": "#d9b24a", "bottom": "#b8553f", "hat": "band", "band": "#2f7f86", "sash": "#3f6fa8", "item": "scroll"}
	a[Roles.GUNNER] = {"top": "#4f5f78", "bottom": "#4f4a44", "hat": "helmet", "item": "gun", "sash": "#d9b24a"}
	a[Roles.REBEL] = {"top": "#a08f6c", "bottom": "#8c8068", "hat": "band", "band": "#efe9da", "item": "pike"}
	a[Roles.NOMAD] = {"top": "#7a5a3c", "bottom": "#5a4a3a", "hat": "fur", "item": "bow", "sash": "#2f2a26"}
	var nation: String = st.get("nation", "korea")
	if NATION_LOOKS.has(nation):
		var over: Dictionary = NATION_LOOKS[nation]
		for role: int in over:
			(a[role] as Dictionary).merge(over[role], true)
	return a


## What differs from the Korean look, per nation: mostly the cut and colour of clothes.
const NATION_LOOKS := {
	"china": {
		Roles.CITIZEN: {"top": "#6f87a0", "bottom": "#4f5f73", "hat": "cap"},
		Roles.WOMAN: {"top": "#e3b7a8", "bottom": "#a8473f", "sash": "#d9b24a"},
		Roles.FARMER: {"top": "#8f9a7a", "bottom": "#6f7a66"},
		Roles.FISHER: {"top": "#5f7f8f", "bottom": "#8a8f80", "hat": "straw"},
		Roles.VENDOR: {"top": "#c9b38a", "bottom": "#5f7f6a"},
		Roles.PORTER: {"top": "#8f7a5f", "bottom": "#6f6a5f", "band": "#3a3a40"},
		Roles.WORKER: {"top": "#7a6a55", "bottom": "#5f5a50", "band": "#a8472f"},
		Roles.PHYSICIAN: {"top": "#3f6f7a", "bottom": "#3f6f7a"},
		Roles.TEACHER: {"top": "#3f4f6f", "bottom": "#3f4f6f"},
		Roles.MONK: {"top": "#c9a24a", "bottom": "#c9a24a", "sash": "#8a4a32"},
		Roles.GUARD: {"top": "#a33327", "bottom": "#3a3a44"},
		Roles.FIREMAN: {"top": "#8f8a7a", "bottom": "#5f5a50"},
		Roles.MIGRANT: {"top": "#9a9580", "bottom": "#7f7a68"},
		Roles.WATER: {"top": "#d9c9a8", "bottom": "#5f7f9a"},
		Roles.OFFICIAL: {"top": "#a8392c", "bottom": "#a8392c", "sash": "#d9b24a"},
		Roles.SPEARMAN: {"top": "#8a3a30", "bottom": "#3f3f48", "sash": "#d9b24a"},
		Roles.ARCHER: {"top": "#5a6a7a", "bottom": "#3f3f48", "sash": "#a33327"},
		Roles.CHILD: {"top": "#d9553f", "bottom": "#4f5f73"},
		Roles.PERFORMER: {"top": "#3f806c", "bottom": "#b53c2b", "band": "#d9b24a", "sash": "#d9b24a"},
	},
	"japan": {
		Roles.CITIZEN: {"top": "#4f6a8a", "bottom": "#3f4f66"},
		Roles.WOMAN: {"top": "#d9a8a0", "bottom": "#8a5a7a", "sash": "#c9a24a"},
		Roles.FARMER: {"top": "#7a8a6a", "bottom": "#5f6a5a"},
		Roles.FISHER: {"top": "#3f5f7a", "bottom": "#c9c0a8"},
		Roles.VENDOR: {"top": "#c9b99a", "bottom": "#35557a"},
		Roles.PORTER: {"top": "#7a6a55", "bottom": "#4f4a44", "band": "#35557a"},
		Roles.WORKER: {"top": "#6a5a48", "bottom": "#4a4640", "band": "#e8e2cf"},
		Roles.PHYSICIAN: {"top": "#5a6a5a", "bottom": "#5a6a5a"},
		Roles.TEACHER: {"top": "#4a4a5a", "bottom": "#4a4a5a"},
		Roles.MONK: {"top": "#3a3a40", "bottom": "#3a3a40", "sash": "#c9a24a"},
		Roles.GUARD: {"top": "#3f4f6a", "bottom": "#2f2f38", "sash": "#b0412e"},
		Roles.FIREMAN: {"top": "#35557a", "bottom": "#2f3f58", "band": "#e8e2cf"},
		Roles.MIGRANT: {"top": "#8f8672", "bottom": "#6f6a5c"},
		Roles.WATER: {"top": "#d9cdb0", "bottom": "#6a7f6a"},
		Roles.OFFICIAL: {"top": "#5a3f7a", "bottom": "#5a3f7a", "sash": "#e8e2cf"},
		Roles.SPEARMAN: {"top": "#2f3f5a", "bottom": "#2f2f38", "sash": "#b0412e"},
		Roles.ARCHER: {"top": "#5a4a3a", "bottom": "#2f2f38", "sash": "#e8e2cf"},
		Roles.CHILD: {"top": "#c9553f", "bottom": "#3f4f66"},
		Roles.PERFORMER: {"top": "#b0412e", "bottom": "#2f4f7a", "band": "#e8e2cf", "sash": "#c9a24a"},
	},
}


func write(path: String, preview_path: String) -> void:
	var L := AtlasLayout
	var roles := looks()
	var sheet := Image.create(W * L.WALKER_DIRS * L.WALKER_FRAMES, H * roles.size(), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	for r in roles.size():
		for fr in L.WALKER_FRAMES:
			var front := figure(false, fr, roles[r])
			var back := figure(true, fr, roles[r])
			var front_m := front.duplicate() as Image
			front_m.flip_x()
			var back_m := back.duplicate() as Image
			back_m.flip_x()
			var imgs: Array[Image] = [front, front_m, back, back_m]
			for d in 4:
				var cell := L.walker_cell(r, d, fr)
				sheet.blit_rect(imgs[d], Rect2i(0, 0, W, H), Vector2i(cell.x * W, cell.y * H))
	sheet.save_png(path)
	var pv := Image.create(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8)
	pv.fill((st["grass_ramps"][1] as PackedColorArray)[5])
	pv.blend_rect(sheet, Rect2i(0, 0, sheet.get_width(), sheet.get_height()), Vector2i.ZERO)
	pv.resize(pv.get_width() * 4, pv.get_height() * 4, Image.INTERPOLATE_NEAREST)
	pv.save_png(preview_path)
	print("  %s %dx%d" % [path.get_file(), sheet.get_width(), sheet.get_height()])


func _p(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < W and y < H:
		img.set_pixel(x, y, c)


## Filled rectangle (inclusive) with a lit left column and shaded right column.
func _r(x0: int, y0: int, x1: int, y1: int, c: Color, flat: bool = false) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var cc := c
			if not flat and x1 > x0:
				if x == x0:
					cc = c.lightened(0.14)
				elif x == x1:
					cc = c.darkened(0.2)
			_p(x, y, cc)


func figure(back: bool, frame: int, r: Dictionary) -> Image:
	img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var skin: Color = Color(r.get("skin", "#e6b98c") as String)
	var top := Color(r["top"] as String)
	var bot := Color(r["bottom"] as String)
	var skirt: bool = r.get("skirt", false)
	var small: bool = r.get("small", false)
	var hat: String = r.get("hat", "none")
	var item: String = r.get("item", "")
	var bob := -1 if (frame == 1 or frame == 3) else 0
	var fy := 23
	var sh := 3 if small else 0  # children are shorter: everything above the legs drops

	for x in range(6, 15):
		_p(x, fy + 1, SHADOW)
	for x in range(7, 14):
		_p(x, fy, SHADOW)

	# Legs.
	for leg in 2:
		var lifted := (leg == 0 and frame == 1) or (leg == 1 and frame == 3)
		var x0 := 8 + leg * 2
		var yb := fy - (1 if lifted else 0)
		var step := 0
		if lifted:
			step = -1 if back else 1
		_r(x0 + step, 19, x0 + 1 + step, yb - 1, bot.darkened(0.12))
		_r(x0 + step, yb, x0 + 1 + step, yb, SHOE, true)

	# Lower garment.
	if skirt:
		_r(7, 15 + bob + sh, 12, 18, bot)
		_r(6, 19, 13, 21, bot)
		for x in range(6, 14):
			_p(x, 21, bot.darkened(0.25))
	else:
		_r(7, 15 + bob + sh, 12, 19, bot)

	# Torso and arms.
	var ty0 := 10 + bob + sh
	var ty1 := 15 + bob + sh
	_r(7, ty0, 12, ty1, top)
	var swing: int = [0, 1, 0, -1][frame]
	_r(6, ty0 + 1, 6, ty1 - 1 + swing, top.lightened(0.1), true)
	_p(6, ty1 + swing, skin)
	_r(13, ty0 + 1, 13, ty1 - 1 - swing, top.darkened(0.22), true)
	_p(13, ty1 - swing, skin.darkened(0.12))
	if not back:
		# Front opening of the jacket.
		_p(10, ty0, top.darkened(0.25))
		_p(10, ty0 + 1, top.darkened(0.25))
		_p(9, ty0 + 2, top.darkened(0.25))
	if r.has("sash"):
		_r(7, ty1, 12, ty1, Color(r["sash"] as String), true)

	# Head.
	var hy := 5 + bob + sh
	var hair := HAIR
	if hat == "shaved":
		hair = skin.darkened(0.08)
	_r(9, hy + 4, 10, hy + 4, skin.darkened(0.15), true)
	if back:
		_r(8, hy, 11, hy + 3, hair, true)
		_p(8, hy + 3, skin.darkened(0.1))
		_p(11, hy + 3, skin.darkened(0.1))
	else:
		_r(8, hy, 11, hy + 3, skin, true)
		_r(8, hy, 11, hy, hair, true)
		_p(8, hy + 1, hair)
		_p(8, hy + 2, hair)
		_p(10, hy + 2, HAIR)
		_p(11, hy + 1, skin.darkened(0.1))
		_p(11, hy + 3, skin.darkened(0.14))

	_hat(hat, hy, back, r)
	_item(item, back, bob + sh, frame)
	_outline()
	return img


func _hat(hat: String, hy: int, back: bool, r: Dictionary) -> void:
	match hat:
		"topknot":
			_r(9, hy - 1, 10, hy - 1, HAIR, true)
		"band":
			var bc := Color(r.get("band", "#e8e2cf") as String)
			_r(8, hy + 1, 11, hy + 1, bc, true)
			_r(9, hy - 1, 10, hy - 1, HAIR, true)
			if back:
				_p(12, hy + 2, bc)
		"straw":
			_r(9, hy - 2, 10, hy - 2, STRAW.lightened(0.15), true)
			_r(7, hy - 1, 12, hy - 1, STRAW, true)
			_r(5, hy, 14, hy, STRAW.darkened(0.14), true)
			_p(5, hy, STRAW)
		"cap":
			_r(8, hy - 2, 11, hy, HAIR.lightened(0.08), true)
			_p(8, hy - 2, Color(0, 0, 0, 0))
		"wing_cap":
			_r(8, hy - 2, 11, hy, HAIR.lightened(0.08), true)
			_p(6, hy - 1, HAIR)
			_p(7, hy - 1, HAIR)
			_p(12, hy - 1, HAIR)
			_p(13, hy - 1, HAIR)
		"bun":
			if back:
				_r(9, hy - 1, 10, hy - 1, HAIR, true)
				_p(10, hy + 1, Color("#d9b24a"))
			else:
				_p(7, hy + 1, HAIR)
				_p(7, hy + 2, HAIR)
				_p(7, hy, Color("#d9b24a"))
		"helmet":
			_r(8, hy - 1, 11, hy, IRON, true)
			_p(8, hy - 1, IRON.lightened(0.25))
			_r(9, hy - 2, 10, hy - 2, IRON.darkened(0.1), true)
			_p(9, hy - 3, Color("#b8402e"))
			_p(7, hy + 1, IRON.darkened(0.2))
			_p(12, hy + 1, IRON.darkened(0.3))
		"fur":
			_r(7, hy - 2, 12, hy, Color("#6a4a30"), true)
			_r(8, hy - 3, 11, hy - 3, Color("#8a6a48"), true)
			_p(7, hy + 1, Color("#6a4a30"))
			_p(12, hy + 1, Color("#5a3d28"))
		"turban":
			_r(8, hy - 2, 11, hy, Color("#efe9da"), true)
			_p(7, hy - 1, Color("#efe9da"))
			_p(12, hy - 1, Color("#d6cfbd"))
			_p(10, hy - 3, Color("#d9b24a"))
		"jar":
			_r(8, hy - 5, 11, hy - 1, Color("#6f7f96"))
			_p(8, hy - 5, Color(0, 0, 0, 0))
			_p(11, hy - 5, Color(0, 0, 0, 0))
			_r(9, hy - 6, 10, hy - 6, Color("#4f5c70"), true)
		"basket":
			_r(7, hy - 3, 12, hy - 1, Color("#a9824e"))
			_p(8, hy - 4, Color("#d9b24a"))
			_p(9, hy - 4, Color("#7fae5a"))
			_p(10, hy - 4, Color("#c0553f"))
			_p(11, hy - 4, Color("#d9b24a"))


func _item(item: String, back: bool, bob: int, frame: int) -> void:
	# Items are authored for the front view (held on the viewer's right) and mirrored
	# for the back view.
	var m := func(x: int) -> int: return (19 - x) if back else x
	match item:
		"hoe":
			for i in 12:
				_p(m.call(14 + (0 if i < 6 else 1)), 16 + bob - i, WOOD)
			_r(mini(m.call(15), m.call(17)), 4 + bob, maxi(m.call(15), m.call(17)), 5 + bob, IRON, true)
		"axe":
			for i in 8:
				_p(m.call(14), 16 + bob - i, WOOD)
			_r(mini(m.call(14), m.call(16)), 8 + bob, maxi(m.call(14), m.call(16)), 10 + bob, IRON, true)
		"staff":
			for y in range(5 + bob, 23):
				_p(m.call(15), y, WOOD.lightened(0.1))
		"spear":
			for y in range(2 + bob, 23):
				_p(m.call(15), y, WOOD)
			_p(m.call(15), 1 + bob, IRON.lightened(0.3))
			_p(m.call(15), 0 + bob, IRON.lightened(0.3))
			_p(m.call(15), 3 + bob, Color("#b8402e"))
		"bow":
			for y in range(8 + bob, 18 + bob):
				_p(m.call(15), y, Color("#d8d0bc"))
			_p(m.call(16), 9 + bob, WOOD)
			_p(m.call(17), 11 + bob, WOOD)
			_p(m.call(17), 12 + bob, WOOD)
			_p(m.call(17), 13 + bob, WOOD)
			_p(m.call(17), 14 + bob, WOOD)
			_p(m.call(16), 16 + bob, WOOD)
		"gun":
			for i in 12:
				_p(m.call(14 + i / 6), 17 + bob - i, WOOD.darkened(0.15) if i < 4 else IRON.darkened(0.25))
			_p(m.call(16), 5 + bob, IRON.lightened(0.2))
		"pike":
			for y in range(3 + bob, 23):
				_p(m.call(15), y, Color("#9fae6a"))
			_p(m.call(15), 2 + bob, Color("#c9d28a"))
			_p(m.call(15), 1 + bob, Color("#c9d28a"))
		"sword":
			for i in 6:
				_p(m.call(14 + i / 2), 15 + bob - i, IRON.lightened(0.25))
			_p(m.call(14), 16 + bob, WOOD)
		"bucket":
			_r(mini(m.call(14), m.call(16)), 16 + bob, maxi(m.call(14), m.call(16)), 18 + bob, WOOD)
			_r(mini(m.call(14), m.call(16)), 16 + bob, maxi(m.call(14), m.call(16)), 16 + bob, Color("#6fa0b4"), true)
		"box":
			_r(mini(m.call(14), m.call(16)), 15 + bob, maxi(m.call(14), m.call(16)), 17 + bob, Color("#5a3d28"))
			_p(m.call(15), 14 + bob, Color("#5a3d28"))
		"scroll":
			_r(mini(m.call(14), m.call(15)), 13 + bob, maxi(m.call(14), m.call(15)), 15 + bob, Color("#efe7cf"), true)
		"fish":
			for y in range(6 + bob, 17 + bob):
				_p(m.call(15), y, WOOD)
			_p(m.call(16), 13 + bob, Color("#c9d3d8"))
			_p(m.call(16), 14 + bob, Color("#aab6bd"))
			_p(m.call(16), 15 + bob, Color("#c9d3d8"))
		"bundle":
			if back:
				_r(8, 10 + bob, 11, 14 + bob, Color("#8c6f8a"))
			else:
				_r(5, 9 + bob, 6, 13 + bob, Color("#8c6f8a"))
			_p(m.call(13), 11 + bob, Color("#8c6f8a"))
		"jige":
			# A-frame carrier loaded with sacks.
			if back:
				_r(7, 5 + bob, 12, 13 + bob, Color("#cdb685"))
				_r(7, 9 + bob, 12, 9 + bob, Color("#a8925f"), true)
				for y in range(6 + bob, 19):
					_p(6, y, WOOD)
					_p(13, y, WOOD.darkened(0.2))
			else:
				_r(3, 5 + bob, 6, 12 + bob, Color("#cdb685"))
				_r(3, 8 + bob, 6, 8 + bob, Color("#a8925f"), true)
				for y in range(6 + bob, 19):
					_p(5, y, WOOD)


func _outline() -> void:
	var src := img.duplicate() as Image
	for y in H:
		for x in W:
			if src.get_pixel(x, y).a > 0.5:
				continue
			var touch := false
			for k in 4:
				var nx := x + (1 if k == 0 else (-1 if k == 1 else 0))
				var ny := y + (1 if k == 2 else (-1 if k == 3 else 0))
				if nx < 0 or ny < 0 or nx >= W or ny >= H:
					continue
				if src.get_pixel(nx, ny).a > 0.5:
					touch = true
					break
			if touch and y < 23:
				img.set_pixel(x, y, LINE)
