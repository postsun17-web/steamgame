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


## Base look of each role. Keys: top, bottom, skirt, hat, item,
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
	for role: int in CIVILIANS:
		_dress(a[role], role, nation, int(st.get("era", 0)))
	for role: int in [Roles.GUARD, Roles.SPEARMAN, Roles.ARCHER, Roles.GUNNER, Roles.RAIDER, Roles.REBEL, Roles.NOMAD]:
		var r := a[role]
		r["uniform"] = role
		r["visitor"] = role in [Roles.RAIDER, Roles.REBEL, Roles.NOMAD]
		var dyes: Array = LIVERY[nation][int(st.get("era", 0))]
		var dye := Color(str(dyes[0]))
		if r.visitor:
			dye = Color(VISITOR_CLOTH[nation][int(st.get("era", 0))])
		r["top"] = "#" + Color(str(r.top)).lerp(dye, 0.55).to_html(false)
		r["bottom"] = "#" + Color(str(r.bottom)).lerp(dye, 0.32).to_html(false)
		r["piping"] = "#fa7952" if r.visitor else dyes[1]
	return a


const VISITOR_CLOTH := {
	"korea": ["#9d602f", "#3e6771", "#644370", "#354460"],
	"china": ["#924635", "#4e6246", "#ae7939", "#51427d"],
	"japan": ["#6d3856", "#476067", "#453842", "#396187"],
}


## Outer cloth and piping, ordered by SettingDB era. A light centred badge and
## a dark diagonal scarf stay legible even when hue differences disappear.
const LIVERY := {
	"korea": [["#436850", "#ffe29a"], ["#386d80", "#9ae1ca"], ["#334872", "#f0dcb2"], ["#275866", "#94e3e2"]],
	"china": [["#8b4132", "#ffdf79"], ["#327277", "#f2e9bd"], ["#7a3550", "#efd78c"], ["#304773", "#ffd67a"]],
	"japan": [["#684573", "#f4dfb8"], ["#4b6264", "#b5e6d7"], ["#423e5d", "#f7c988"], ["#274c76", "#e6efed"]],
}


const CIVILIANS := [
	Roles.CITIZEN, Roles.WOMAN, Roles.FARMER, Roles.FISHER, Roles.VENDOR,
	Roles.PORTER, Roles.WORKER, Roles.PHYSICIAN, Roles.TEACHER, Roles.MONK,
	Roles.FIREMAN, Roles.FOREIGNER, Roles.MIGRANT, Roles.WATER,
	Roles.OFFICIAL, Roles.CHILD, Roles.PERFORMER,
]

## Local cloth, contrasting trim, everyday headwear and the scholar's cap.
## Entries follow SettingDB's four periods within each country.
const WARDROBE := {
	"korea": [
		["#f1dab0", "#ac4934", "knot", "folds"],
		["#a6c7b0", "#27695f", "wrap", "square"],
		["#e2e7d5", "#3d6284", "knot", "gat"],
		["#fbf1d6", "#795278", "gat", "gat"],
	],
	"china": [
		["#d98353", "#773b44", "folds", "folds"],
		["#93b8af", "#385763", "wrap", "square"],
		["#6594ab", "#a3342c", "dome", "square"],
		["#425887", "#d8a34a", "button", "button"],
	],
	"japan": [
		["#b2accc", "#7f445f", "eboshi", "eboshi"],
		["#85999e", "#825236", "folded", "eboshi"],
		["#659888", "#433650", "wrap", "folded"],
		["#426d92", "#d1a559", "mage", "mage"],
	],
}


func _dress(r: Dictionary, role: int, nation: String, era: int) -> void:
	var dye: Array = WARDROBE[nation][era]
	r["civil"] = role
	r["trim"] = dye[1]
	# Keep the occupation readable at native scale, even with a seasonal palette.
	var tint := Color(str(dye[0]))
	r["top"] = "#" + Color(str(r.top)).lerp(tint, 0.18).to_html(false)
	r["bottom"] = "#" + Color(str(r.bottom)).lerp(tint, 0.12).to_html(false)
	match role:
		Roles.CITIZEN:
			r["top"] = dye[0]
			r["hat"] = dye[2]
			r["skirt"] = nation == "china" or (nation == "japan" and era >= 2)
		Roles.PHYSICIAN, Roles.TEACHER:
			r["hat"] = dye[3]
		Roles.WOMAN:
			r["hat"] = "updo"
			r["sash"] = dye[1]
		Roles.OFFICIAL:
			if nation == "japan":
				r["hat"] = "eboshi" if era < 2 else "folded"
			elif nation == "china" and era == 3:
				r["hat"] = "court_dome"
			else:
				r["hat"] = "court"
		Roles.CHILD:
			r["hat"] = "locks"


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


func render_sheet(preview_path: String) -> Image:
	var L := AtlasLayout
	var roles := looks()
	# Household dye choices preserve a role's tools and the period cut.
	var dyes: Array = WARDROBE[str(st.nation)][int(st.era)]
	for variant in [1,2]:
		for role: int in L.EVERYDAY:
			var r: Dictionary = roles[role].duplicate()
			var dye := Color(str(dyes[variant-1]))
			var contrast := Color(str(dyes[2-variant]))
			r.top = "#" + Color(str(r.top)).lerp(dye if variant==2 else Color("#dac396"),0.52).to_html(false)
			r.bottom = "#" + Color(str(r.bottom)).lerp(contrast,0.53 if variant==1 else 0.36).to_html(false)
			r.trim = dyes[0] if variant==2 else dyes[1]
			if role in [Roles.FARMER,Roles.FISHER,Roles.WORKER,Roles.PORTER] and variant==2:
				r.hat = "band" if role==Roles.FARMER else "straw"
				r.band = dyes[1]
			if role == Roles.CITIZEN and variant == 1:
				r.hat = "band"
				r.band = dyes[1]
			roles.append(r)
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
	var pv := Image.create(sheet.get_width(), sheet.get_height(), false, Image.FORMAT_RGBA8)
	pv.fill((st["grass_ramps"][1] as PackedColorArray)[5])
	pv.blend_rect(sheet, Rect2i(0, 0, sheet.get_width(), sheet.get_height()), Vector2i.ZERO)
	pv.resize(pv.get_width() * 4, pv.get_height() * 4, Image.INTERPOLATE_NEAREST)
	pv.save_png(preview_path)
	return sheet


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
	if r.has("civil"):
		_cloth(r, back, ty0, swing, top, bot)
	elif r.has("uniform"):
		_livery(r, back, ty0, swing, top, bot)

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

	if r.has("uniform"):
		_headwear(r, back, hy)
	elif not r.has("civil") or not _civil_hat(hat, hy, back, r):
		_hat(hat, hy, back, r)
	_item(item, back, bob + sh, frame)
	_outline()
	return img


func _livery(r: Dictionary, back: bool, y: int, swing: int, top: Color, bot: Color) -> void:
	var era := int(st.get("era", 0))
	var nation := str(st.get("nation", "korea"))
	var edge := Color(str(r.piping))
	var dark := top.darkened(0.44)
	var role := int(r.uniform)
	var trim := Color(str(r.get("sash", r.piping)))
	var length := 18 + era % 2
	# The outer panels follow the moving arms. The visible hands stay below the cuffs.
	for side in 2:
		var x := 6 if side == 0 else 13
		var outer := 5 if side == 0 else 14
		var turn := swing if side == 0 else -swing
		var shade := top.lightened(0.18) if side == 0 else top.darkened(0.18)
		var drop := 2 if nation == "japan" else 1
		if role in [Roles.GUARD, Roles.NOMAD] or era == 1:
			drop += 1
		_r(outer, y + 1, outer, y + drop, shade, true)
		_p(outer, y + drop + 1, dark)
		_p(x, y + 4 + turn, edge if era >= 2 else trim)
		_r(x, y + 6, x, length, shade, true)
		_p(x, length, edge if not r.visitor else dark)
	_r(7, y + 6, 12, length, top)
	_r(7, length, 12, length, dark, true)
	if nation == "korea":
		_r(9, y + 6, 10, length, bot.darkened(0.18), true)
		_r(7, y, 12, y, trim, true)
		if era >= 2:
			_r(7, y + 1, 7, length - 1, dark, true)
			_r(12, y + 1, 12, length - 1, dark, true)
	elif nation == "china":
		_r(7, y, 12, y + 1, dark)
		for x: int in [7, 9, 11]:
			_r(x, y + 6, x, length - 1, top.lightened(0.18), true)
		if era == 3:
			_r(11, y + 1, 11, y + 4, trim, true)
	else:
		for x: int in [5, 13]:
			_r(x, y + 1, x + 1, y + 1, trim, true)
			_r(x, y + 3, x + 1, y + 3, dark, true)
		_r(6, length - 1, 13, length - 1, trim, true)
		if era >= 2:
			_r(8, y + 6, 11, length, bot)
	_r(7, y + 5, 12, y + 5, trim, true)
	if r.visitor:
		# Asymmetry, a diagonal scarf and loose tails contrast with the town badge.
		for i in 6:
			var x := 7 + i if back else 12 - i
			_p(x, y + i, edge)
			_p(x, y + i + 1, edge.darkened(0.38))
		_r(6, y + 5, 7, 20, edge.darkened(0.28))
		_p(6, 21, dark)
		if role == Roles.NOMAD:
			_r(6, y, 13, y, Color("#debc89"))
		elif role == Roles.REBEL:
			_r(12, y + 5, 12, length + 1, Color("#e2c29b"), true)
	else:
		var cy := y + 2
		match role:
			Roles.GUARD:
				_r(8, cy, 11, cy + 1, edge)
				_r(9, cy - 1, 10, cy + 2, edge, true)
			Roles.SPEARMAN:
				_r(9, cy - 1, 10, cy + 2, edge)
			Roles.ARCHER:
				_p(8, cy, edge)
				_p(11, cy, edge)
				_r(9, cy + 1, 10, cy + 1, edge, true)
			Roles.GUNNER:
				_r(8, cy - 1, 11, cy - 1, edge, true)
				_r(8, cy + 1, 11, cy + 1, edge, true)
		if back:
			_p(8, y + 5, edge)
			_p(9, y + 6, trim)


func _headwear(r: Dictionary, back: bool, y: int) -> void:
	var nation := str(st.get("nation", "korea"))
	var era := int(st.get("era", 0))
	var edge := Color(str(r.piping))
	var dark := Color("#302937") if r.visitor else Color("#253241")
	var lit := dark.lightened(0.23)
	var role := int(r.uniform)
	if r.visitor:
		var cap := Color("#986348") if role == Roles.NOMAD else Color("#813e3a")
		cap = cap.lerp(Color(str(r.top)), 0.6)
		var band := Color("#f5dcb2") if role == Roles.REBEL else edge
		var width := 2 if role == Roles.NOMAD else 1
		_r(8 - width, y - 1, 11 + width, y, cap)
		_r(8, y - 2, 11, y - 2, cap)
		_r(7, y, 12, y, band, true)
		_r(6, y + 1, 7, y + 2 + era % 2, band.darkened(0.22))
		if nation == "korea":
			_r(8, y - 3, 9 + era % 2, y - 2, dark)
		elif nation == "china":
			_r(6, y - 1, 13, y - 1, cap.lightened(0.18), true)
			_p(11, y - 3, edge)
		else:
			_r(7, y - 2, 9, y - 2, band)
			_p(6, y - 3, band)
		match era:
			0: # Narrow knotted wrap
				_r(10, y - 3, 11, y - 2, band.darkened(0.28))
			1: # Lined hood with long side folds
				_r(7, y - 3, 12, y - 2, cap)
				_r(6, y, 6, y + 4, cap.lightened(0.22))
				_r(13, y, 13, y + 4, cap.darkened(0.28))
			2: # Low flared straw brim
				_r(5, y - 1, 14, y - 1, Color("#c99551"))
				_r(7, y - 2, 12, y - 2, Color("#efd098"))
				_r(9, y - 3, 10, y - 3, Color("#e2bd7e"))
			3: # Turned-up cloth cap with a trailing knot
				_r(7, y - 3, 12, y - 2, dark)
				_r(6, y - 1, 13, y - 1, cap.lightened(0.26))
				_r(5, y + 1, 6, y + 1, band, true)
				_r(5, y + 2, 5, y + 4, band.darkened(0.25))
		if back:
			_r(9, y + 1, 10, y + 3, cap)
		return
	_r(7, y - 1, 12, y, dark)
	_r(8, y - 2, 11, y - 1, lit)
	if nation == "korea":
		match era:
			0:
				_r(9, y - 3, 10, y - 2, edge)
				_r(7, y, 12, y, edge.darkened(0.32), true)
			1:
				_r(8, y - 3, 11, y - 2, dark)
				_r(7, y + 1, 7, y + 3, lit, true)
				_r(12, y + 1, 12, y + 3, dark, true)
			2:
				_r(6, y, 13, y, dark)
				_r(9, y - 3, 10, y - 1, lit)
				_p(9, y - 3, edge)
			3:
				_r(5, y, 14, y, dark)
				_r(7, y - 1, 12, y - 1, Color("#ad4832"))
				_p(10, y - 3, edge)
	elif nation == "china":
		match era:
			0:
				_r(9, y - 3, 10, y - 2, dark)
				_r(6, y - 1, 7, y - 1, edge, true)
				_r(12, y - 1, 13, y - 1, edge, true)
			1:
				_r(7, y - 2, 12, y - 2, lit)
				_r(6, y, 13, y, edge.darkened(0.3))
				_p(7, y + 1, dark)
				_p(12, y + 1, dark)
			2:
				_r(5, y, 14, y, lit)
				_r(7, y - 1, 12, y - 1, dark)
				_r(9, y - 3, 10, y - 2, Color("#d85438"), true)
			3:
				_r(6, y - 1, 13, y - 1, Color("#b44230"))
				_r(8, y - 2, 11, y - 2, Color("#e36a41"))
				_p(10, y - 3, edge)
				_r(5, y, 14, y, dark)
	else:
		match era:
			0:
				_r(7, y - 3, 10, y - 2, dark)
				_r(7, y, 12, y, edge, true)
			1:
				_r(6, y, 7, y + 2, dark)
				_r(12, y, 13, y + 2, dark)
				_p(6, y - 1, edge)
				_p(13, y - 1, edge)
			2:
				_r(6, y, 13, y, dark)
				_p(7, y - 3, edge)
				_p(12, y - 3, edge)
				_p(8, y - 2, edge)
				_p(11, y - 2, edge)
			3:
				_r(5, y, 14, y, dark)
				_r(6, y - 1, 13, y - 1, lit)
				_r(8, y - 2, 11, y - 2, dark)
				_r(9, y - 1, 10, y - 1, edge)
	if back:
		_r(7, y + 1, 12, y + 1, dark)
		_r(8, y + 2, 11, y + 2, lit)
	else:
		_p(9, y, edge)


## Work sleeves end at the wrist. Formal sleeves hang below the hands.
## Vertical folds meet the moving jacket at the waist but end above the shoes.
func _cloth(r: Dictionary, back: bool, y: int, swing: int, top: Color, bot: Color) -> void:
	var nation := str(st.get("nation", "korea"))
	var era := int(st.get("era", 0))
	var role := int(r.civil)
	var trim := Color(str(r.get("sash", r.trim)))
	var pearl := Color("#fff2d4")
	var formal := role in [Roles.OFFICIAL, Roles.TEACHER, Roles.PHYSICIAN, Roles.PERFORMER]
	var full := role in [Roles.WOMAN, Roles.VENDOR, Roles.WATER]
	var child := role == Roles.CHILD
	var belt := y + 5
	var hem := 21 if r.get("skirt", false) else 19
	var cuff := 3
	if nation == "korea":
		belt -= (1 + era / 2) if full else 0
		cuff = 4 if era == 0 or era == 2 else 3
		# Full chima and the narrower, higher jacket of the later periods.
		if full:
			_r(7, belt + 1, 12, 18, bot)
			_r(6, 18 - era / 2, 13, 20, bot)
			_r(5, 20, 14, 21, bot)
			_r(5, 21, 14, 21, bot.darkened(0.23), true)
			_r(8, belt + 2, 8, 20, bot.lightened(0.2), true)
			_r(11, belt + 1, 11, 20, bot.darkened(0.2), true)
		elif not child and not formal:
			_r(7, 18, 8, 20, bot.lightened(0.08))
			_r(11, 18, 12, 20, bot.darkened(0.12))
		if not back:
			_p(8, y, pearl)
			_p(9, y + 1, pearl)
			_p(10, y + 2, pearl)
			_p(11, y, pearl.darkened(0.13))
			_p(10, y + 1, pearl.darkened(0.13))
			if full or formal:
				_r(11, y + 2, 11, y + 4, trim, true)
				_p(12, y + 3, trim.lightened(0.26))
		if era == 0:
			_r(7, hem - 1, 12, hem - 1, trim.darkened(0.05), true)
		elif era == 1:
			_r(7, belt + 1, 7, hem - 1, trim.darkened(0.1), true)
		elif era == 2:
			_p(7, y, trim)
			_p(12, y, trim)
		else:
			_r(8, y, 11, y, pearl, true)
	elif nation == "china":
		# High-waisted early skirts, a long open outer robe, a pleated hem,
		# and the later side fastening all read from the back as well.
		match era:
			0:
				belt -= 2 if full else 1
				_r(7, belt + 1, 12, belt + 2, bot)
				_r(6, hem - 1, 13, hem, bot)
				_r(6, hem, 13, hem, trim, true)
			1:
				for x: int in [7, 12]:
					_r(x, y + 1, x, hem - 1, top.lightened(0.18) if x == 7 else top.darkened(0.2), true)
				_r(8, y + 1, 8, belt - 1, pearl, true)
			2:
				for x: int in [7, 9, 12]:
					_r(x, belt + 1, x, hem - 1, bot.darkened(0.24), true)
				_r(6, hem, 13, hem, bot.lightened(0.18), true)
				cuff = 4
			3:
				_r(7, y, 12, y, trim, true)
				_r(11, y + 1, 11, hem - 1, top.darkened(0.32), true)
				for k in 3:
					_p(11, y + 1 + k * 2, pearl)
				cuff = 2
		if era < 3 and not back:
			for k in 3:
				_p(8 + k, y + k, pearl)
			_p(11, y, pearl)
		if era == 3 and back and role in [Roles.CITIZEN, Roles.PHYSICIAN, Roles.TEACHER, Roles.OFFICIAL]:
			_r(9, y - 2, 9, y + 4, HAIR, true)
			_p(10, y + 5, HAIR)
	else:
		# Layered hems give way to tied sleeves and broad obi.
		cuff = 5 - era
		if era == 0:
			_r(6, hem - 1, 13, hem, trim)
			_r(6, hem - 1, 13, hem - 1, pearl, true)
		elif era == 1:
			for x: int in [7, 12]:
				_r(x, y, x, y + 3, pearl.darkened(0.14), true)
		elif era == 2:
			_r(7, belt + 1, 7, hem, top, true)
			_r(12, belt + 1, 12, hem, top.darkened(0.24), true)
		else:
			_r(7, belt - 1, 12, belt, trim)
			if back and full:
				_r(6, belt - 2, 13, belt, trim)
				_r(9, belt - 2, 10, belt + 1, trim.darkened(0.25), true)
			if not child:
				for x: int in [8, 11]:
					_r(x, belt + 1, x, hem - 1, bot.lightened(0.19), true)
		if not back:
			for k in 4:
				_p(8 + k, y + k, pearl)
			_p(11, y, pearl)
			_p(10, y + 1, pearl.darkened(0.17))
		elif role == Roles.FIREMAN or (era == 3 and not full):
			_r(9, y + 1, 10, y + 2, pearl, true)
	_r(7, belt, 12, belt, trim, true)
	if role == Roles.MONK:
		for k in 6:
			_p(7 + k, y + k, trim)
			_p(7 + k, y + k + 1, trim.lightened(0.16))
	if role == Roles.OFFICIAL and era >= 2 and nation != "japan":
		_r(8, y + 1, 11, y + 3, trim)
		_r(9, y + 2, 10, y + 2, top.darkened(0.45), true)
	for side in 2:
		var x := 6 if side == 0 else 13
		var out := 5 if side == 0 else 14
		var end := y + cuff + (swing if side == 0 else -swing)
		var shade := top.lightened(0.14) if side == 0 else top.darkened(0.19)
		if formal or full or (nation == "japan" and era == 0):
			_r(out, y + 2, out, end + 1, shade, true)
			_p(out, end + 1, trim)
		_p(x, mini(end, y + 4 + (swing if side == 0 else -swing)), pearl if era % 2 else trim)


## The highest crown starts at y - 3, leaving one pixel for the outline on a high step.
func _civil_hat(hat: String, y: int, back: bool, r: Dictionary) -> bool:
	var nation := str(st.get("nation", "korea"))
	var era := int(st.get("era", 0))
	var trim := Color(str(r.trim))
	var ink := Color("#272436")
	var sheen := Color("#524e60")
	var pin := Color("#f1bd59")
	match hat:
		"knot":
			_r(8, y - 1, 11, y, HAIR)
			_r(9, y - 2, 10, y - 2, HAIR)
			_r(8, y, 11, y, trim, true)
		"wrap":
			_r(7, y - 1, 12, y, ink)
			_r(8, y - 2, 10, y - 2, sheen, true)
			_r(7, y + 1, 7, y + 3, ink, true)
			_p(6, y + 3, sheen)
		"folds":
			_r(7, y - 1, 12, y, ink)
			_r(8, y - 2, 11, y - 2, ink)
			_p(8, y - 3, sheen)
			_p(11, y - 3, ink)
			_r(6, y + 1, 7, y + 1, sheen, true)
		"square":
			_r(7, y - 3, 12, y, ink)
			_r(8, y - 3, 11, y - 3, sheen, true)
			_r(7, y, 12, y, trim.darkened(0.35), true)
		"gat":
			_r(8, y - 3, 11, y - 1, ink)
			_r(7, y - 1, 12, y - 1, ink)
			_r(4, y, 15, y, ink, true)
			_r(5, y - 1, 7, y - 1, sheen, true)
			_r(12, y - 1, 14, y - 1, ink, true)
			_p(7, y + 1, sheen)
			_p(12, y + 1, ink)
		"dome", "button", "court_dome":
			var court := hat == "court_dome"
			_r(7, y - 1, 12, y, ink)
			_r(8, y - 2, 11, y - 2, trim if court else sheen)
			if hat != "dome":
				_r(9, y - 3, 10, y - 3, pin if court else Color("#c3422a"), true)
			if court:
				_r(6, y - 1, 13, y - 1, Color("#ba3833"))
				_r(5, y, 14, y, ink)
			else:
				_p(10, y, trim)
		"eboshi", "folded":
			_r(8, y - 2, 11, y, ink)
			_r(7, y - 3, 9, y - 3, sheen, true)
			_p(7, y - 2, ink)
			if hat == "folded":
				_r(6, y - 1, 8, y - 1, sheen, true)
				_p(6, y, ink)
			else:
				_p(10, y - 3, ink)
				_p(7, y + 1, Color("#d0c7bc"))
		"mage":
			_r(7, y, 8, y + 2, HAIR)
			_r(8, y - 1, 11, y - 1, HAIR)
			_r(7, y - 2, 9, y - 2, HAIR)
			_p(9, y, SKIN.darkened(0.06))
			_p(10, y, SKIN.darkened(0.05))
		"court":
			_r(8, y - 3, 11, y, ink)
			_r(7, y - 1, 12, y, ink)
			var reach := 4 if nation == "china" and era == 1 else 2
			for i in reach:
				var rise := 1 if nation == "korea" and era >= 2 else 0
				_p(6 - i, y - 1 - rise * i, sheen)
				_p(13 + i, y - 1 - rise * i, ink)
			_p(10, y - 1, pin)
		"updo":
			_r(7, y - 1, 12, y, HAIR)
			_r(7, y, 7, y + 3, HAIR, true)
			if nation == "china":
				var width := 2 if era == 3 else 0
				_r(8 - width, y - 3, 11 + width, y - 2, HAIR)
				_p(7 - width, y - 2, trim)
				_p(8 - width, y - 2, pin)
			elif nation == "japan":
				if era < 2:
					_r(6, y, 7, y + 7, HAIR)
					if back:
						_r(8, y + 2, 11, y + 8, HAIR)
				else:
					_r(6, y - 2, 10, y - 1, HAIR)
					_r(5, y - 2, 8, y - 2, pin, true)
					_p(9, y - 3, HAIR)
			else:
				var bun := y + 2 if era >= 2 else y - 2
				_r(6, bun, 8, bun + 1, HAIR)
				_p(5, bun, pin)
				_p(6, bun, trim)
		"locks":
			for x: int in [7, 11]:
				_r(x, y - 2, x + 1, y - 1, HAIR)
				_p(x, y, trim)
			if nation == "korea":
				_r(7, y + 2, 7, y + 5, HAIR, true)
				_p(7, y + 5, trim)
		"straw":
			var brim := 5 if nation == "japan" else (4 if nation == "china" else 6)
			var crown := 3 if nation == "china" or era < 2 else 2
			for k in crown:
				var half := 1 + k + (1 if nation == "japan" else 0)
				_r(10 - half, y - crown + k, 9 + half, y - crown + k, STRAW.darkened(k * 0.07))
			_r(brim, y, 19 - brim, y, STRAW.darkened(0.28))
			_r(brim + 1, y - 1, 10, y - 1, STRAW.lightened(0.12), true)
			if nation == "japan":
				_p(brim, y + 1, STRAW)
				_p(19 - brim, y + 1, STRAW.darkened(0.3))
		"band":
			var band := Color(str(r.get("band", "#ece5d4")))
			_r(7, y, 12, y, band)
			_r(8, y - 1, 11, y - 1, HAIR)
			var tail := 2 + era % 2
			if nation == "japan":
				_r(6, y, 7, y + tail, band.darkened(0.12))
				_p(5, y + tail, band)
			elif nation == "china":
				_r(8, y - 2, 10, y - 2, band)
				_r(7, y - 1, 12, y - 1, band.darkened(0.16))
			else:
				_r(9, y - 2, 10, y - 2, HAIR)
				_p(7, y + 1, band)
		_:
			return false
	return true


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
