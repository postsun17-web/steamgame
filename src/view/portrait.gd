class_name Portrait
extends RefCounted
## Procedural pixel-art portraits of officials, drawn at runtime from a seed.
##
## Plain Image calls only (no nodes, no viewport), so it also runs in a headless `-s` script.
## Every part is rasterised into a mask and then "stamped" with a three-tone material
## (shade / base / highlight, light from the upper left) and a dark outline; eyes, wrinkles
## and other details are single pixels on top. Headgear and hair are data: see _SHAPES.

const W := 56
const H := 64

const _MW := W + 4          # mask row length: the canvas plus a 2 px margin on every side
const _CX := 27.5           # mirror axis, between columns 27 and 28
const _EY := 33             # eye row
const _NATIONS: Array[String] = ["korea", "china", "japan"]
const _SKIN: Array[int] = [0xf4d6b4, 0xecc8a0, 0xe2b98c, 0xd6a878, 0xc89868]
const _HAIR: Array[int] = [0x27221f, 0x4a4644, 0x7b7775, 0xaaa6a2, 0xcfccc6]
## Face shapes: half-widths at cheek, jaw and chin, then the chin row.
const _FACES: Array[Array] = [[10.0, 8.5, 3.5, 47], [11.0, 10.0, 5.0, 46], [10.5, 10.0, 6.5, 47],
	[9.5, 8.0, 4.0, 49], [10.5, 7.5, 2.5, 47], [10.0, 10.5, 6.0, 48]]
## Eye shapes, outer corner first: k = lid line, w = white, i = iris, s = skin shadow.
const _EYES: Array[Array] = [["kkkkk", ".wiiw", "....."], ["kkkk.", ".wiik", "....."],
	[".kkkk", "kwiiw", "....."], [".kkk.", "kwiik", ".sss."], [".....", "kkkkk", ".sii."],
	["sssss", "kkkkk", ".wii."]]
## Eyebrow rows relative to the brow line, outer end first (9 = no pixel).
const _BROWS: Array[Array] = [[0, 0, 0, 0, 0], [0, -1, -1, -1, 0], [9, 0, 0, 0, 9],
	[-1, -1, 0, 0, 0], [0, 0, -1, -1, -1], [9, -1, 0, 0, 0]]
## Beard by age band (young, middle, old): 0 none, 1 moustache, 2 goatee, 3 long, 4 full.
const _BEARDS: Array[String] = ["0000011122", "0011223344", "0122333444"]
## Court robe colours, [nation][era]; women, the gat wearer's coat and armour have their own.
const _ROBES: Array[Array] = [
	[[0x6b3f7c, 0xa63a3c, 0x3f5f95, 0xc2a04a], [0x6b3f7c, 0xa8423c, 0x4f7d55, 0x3f5f95],
		[0xb04a5c, 0x34508a, 0x3f7355], [0xb04a5c, 0x2c467c, 0x3f7355]],
	[[0x6a3f7a, 0xa5383a, 0x4c7a4a, 0x466a8e], [0x66407a, 0xb5443a, 0x4f7f58],
		[0xa83232, 0x2f4f8f, 0x3f6f4f], [0x1f2c4c, 0x2a2a3a, 0x27406a]],
	[[0x2c2a33, 0x8f3040, 0x2f5a50, 0x5a3a6a], [0x33466c, 0x6b4a34, 0x566b3f, 0x5c6c7c],
		[0x33466c, 0x6b4a34, 0x566b3f, 0x7a5a3a], [0x3a4352, 0x4c3f37, 0x2f4a45]]]
const _ROBES_F: Array[Array] = [[0xd9c36a, 0xd58a94, 0x8fbfa8, 0xe6e2d6],
	[0xb8433f, 0xe0a488, 0x6a9a70, 0x6a8fc0], [0xb03a48, 0x7a4f8a, 0xd08a4a, 0x5a8a60]]
const _COATS: Array[int] = [0xe6e2d6, 0xb9cfc4, 0xa9bfd6, 0xc9c4b4]
const _ARMOUR: Array[int] = [0x8e2f2c, 0x2f4a7a, 0x3e5a44, 0x6a4480]
## Men's headgear per nation x era; the seed picks one of the list.
const _HATS: Array[Array] = [["bokdu"], ["goryeo"], ["samo2", "gat2"], ["samo3", "gat"],
	["tang"], ["song"], ["ming"], ["qing_summer", "qing_winter"],
	["kanmuri", "tate_eboshi", "kanmuri"], ["eboshi"], ["topknot", "eboshi2", "topknot"], ["chonmage"]]
## Shape lists: ops separated by "|", numbers in canvas pixels, omitted numbers are 0.
##   D y0 y1 hw0 hw1 round dx    mirrored dome / trapezoid whose half-width goes hw0 -> hw1
##   E dx cy rx ry ymax          ellipse: a mirrored pair dx off the axis, or a single one at -dx
##   B x0 y0 x1 y1 w h single    thick line in the left half, mirrored unless single
##   C top side                  hair on the skull (see _cap)
##   S mat no_outline pattern    stamp the mask (materials: _mats, patterns: _stamp)
##   P x y mat single            one pixel, mirrored unless single
##   W y                         brim shadow on the skin of row y
##   K mat                       cord tied under the chin
##   N y0 off bend slope         string of beads
## Women's hair is "f<nation * 4 + era>", helmets "helm<nation>" (helm3: Qing); a name ending
## in "<" is drawn before the body, i.e. behind the figure.
const _SHAPES: Dictionary = {
	# Silla headcloth: soft two-step cap, low in front and raised behind
	"bokdu": "W 25|D 16 23 8.5 10 4|D 12 16 5.5 7 3|S k",
	# Goryeo cap: tall and flat-topped, short drooping tabs
	"goryeo": "W 25|D 10 23 8.5 10 1.5|B 16 19 10 25 3 2|S k",
	# Joseon samo: two-tier cap, wings drooping (early) or level (late)
	"samo2": "W 25|D 16 23 9 10 3|D 9 16 6.5 7.5 3|B 17 18 8 22 2 3|S k",
	"samo3": "W 25|D 16 23 9 10 3|D 9 16 6.5 7.5 3|E 15.5 19.5 5.5 2.3|S k",
	# gat: wide horsehair hat (rounder crown early on) over a headband, bead strap under the chin
	"gat": "W 25|W 26|D 7 18 5.5 6.5 1|E 0 19.5 23.5 2.2|D 22 23 9 9.5|S k|N 22 12 0 1",
	"gat2": "W 25|W 26|D 8 18 4.5 6.5 3|E 0 19.5 23.5 2.2|D 22 23 9 9.5|S k|N 22 12 0 1",
	# Tang futou: soft cap, raised knob at the back, two stiffened tails
	"tang": "W 25|D 16 23 8.5 10 4|E 0 13 5.5 4.5|B 16 22 10 28 2 2|S k",
	# Song futou: square cap with long straight wings
	"song": "W 25|D 16 23 9.5 10 1|D 9 16 7.5 8 1.5|B 2 19 27 19 1 2|S k",
	# Ming wushamao: gauze cap with long rounded wings
	"ming": "W 25|D 16 23 8.5 10 4|E 0 13.5 7.5 5|E 17 20 7 2.2|S k",
	# Qing: straw cone under a red silk fringe / upturned dark brim around a red crown
	"qing_summer": "W 23|W 24|D 10 21 2 17|S s|D 10 17 2 9|S r 1|D 7 9 1.5 1.5 1|S g",
	"qing_winter": "W 25|D 11 16 6 9.5 4|S r|D 16 23 12.5 10.5|S k|D 8 10 1.5 1.5 1|S g",
	"necklace": "N 50 7 50 0.55",
	# Heian kanmuri (low cap, upright knob, pin, trailing tail) and tall eboshi
	"kanmuri": "W 25|D 17 23 9 10 2|D 7 17 2.5 3 2|B 21 17 27 17 1 1|B 31 10 37 7 2 2 1"
		+ "|B 37 7 42 12 2 2 1|B 42 12 43 24 2 1 1|S k",
	"tate_eboshi": "W 25|D 3 23 6 10 4|S k",
	# folded eboshi tied under the chin (Kamakura; lower in Muromachi)
	"eboshi": "W 25|D 17 23 9 10 1|D 9 17 2 7.5 1.5 2|S k|K w",
	"eboshi2": "W 25|D 18 23 9 10 1|D 12 18 2.5 7.5 1.5 2|S k|K w",
	# bare head with a tea-whisk topknot; Edo chonmage (the pate is shaved in _build)
	"topknot": "D 10 15 3 1.4|S h|D 16 17 1 1|S r",
	"chonmage": "D 15 20 1.6 2 1.5|S h|P 27 20 w",
	# women, Korea: high bun / side bun with ribbon / braided wreath / chignon with hairpin
	"f0": "E 0 11.5 5.5 5|C -1 2 1|S h",
	"f1": "E -5 13 5 3.5|C -1 2 1|S h|B 35 16 37 22 2 1 1|S r 1 5",
	"f2": "E 0 16.5 15 8 22|E 12 24 3.5 6|S h 0 4|C -1 2 1|S h",
	"f3": "E 0 16.5 13 7.5 22|E 11 24 3.5 6|S h 0 4|C -1 2 1|S h|P 27 12 g|P 27 13 r",
	"f3b": "C -1 2 1|E -11 44 3 3|S h|B 35 45 43 45 1 1 1|S g",
	# women, China: tall bun and forehead mark / low bun and comb / covered bun / flat coiffure
	"f4": "E 0 9.5 5 6.5|E 10 23 3.5 8|C -1 2 1|S h|P 27 26 r|B 32 12 33 12 1 2 1|S r 1 5",
	"f5": "E 0 13 6.5 4.5|C -1 2 1|S h|D 15 16 3.5 4.5|S g",
	"f6": "D 9 17 2.5 6 2.5|C -1 2 1|S h|D 15 16 3.5 4.5|S g|P 27 8 g",
	"f7": "D 10 15 14 14.5 2|C -1 2 1|S h|E 12 12.5 2 2|S r 1|B 41 16 41 25 1 1 1|S r 1 5",
	# women, Japan: floor-length loose hair, tied back later, Edo shimada with comb and pin
	"f8<": "D 16 54 8 13 5|S h",
	"f8": "C -1 2 1|B 14 22 12 65 6 1|S h|P 23 26 h|P 24 26 h",
	"f9<": "D 16 54 8 13 5|S h",
	"f9": "C -1 2 1|B 17 32 18 40 1 1|S h",
	"f10<": "D 16 50 8 12 5|S h",
	"f10": "C -1 2 1|S h|B 35 46 37 52 2 1 1|S r 1 5",
	"f11": "E 11 25 4 6|E 0 11 6 4|C -1 2 1|S h|D 15 16 3.5 4.5|S g|B 34 13 42 9 1 1 1|S g 1 5|P 43 8 r 1",
	# helmets: round bowl, trident over a red tassel / pointed bowl, temple guards, plume / Qing
	# bowl under a tall plume tube / kabuto: ribbed bowl, peak, turned-back flaps; plain horns
	"helm0": "W 25|D 12 22 8 10.5 6|S i|D 22 23 11.5 11.5|D 4 11 1 1|B 25 5 27 5 1 1|S g|P 25 4 g"
		+ "|E 0 9 2.5 2|S r",
	"helm1": "W 25|D 10 22 5 10.5 5|B 15 20 12 17 2 2|S i|D 21 23 11 11|D 6 9 1 1|S g|E 0 4.5 3 2.5|S r",
	"helm3": "W 25|D 11 22 6 10.5 5|S i|D 21 23 11 11|D 3 10 1 1|S g|E 0 6 2.5 2|S r",
	"helm2": "W 25|D 12 21 8.5 10.5 6|S i 0 6|D 21 22 11.5 12|S i|E 13 21.5 2.5 3.5|S g|K r",
	"horns": "B 24 13 18 3 2 1|B 24 13 27 13 1 1|S g",
}

static var _cache: Dictionary = {}

var _img: Image
var _m: PackedByteArray = PackedByteArray()
var _box: Rect2i = Rect2i()
var _seed: int = 0
var _cheek: float = 10.0
var _jaw: float = 8.5
var _chinw: float = 3.5
var _cy: int = 47           # chin row
var _my: int = 43           # mouth row
var _armour: int = 0        # stamp pattern of the armour, 0 = court dress
var _skin: Array[Color] = []
var _hair: Array[Color] = []
var _black: Array[Color] = []
var _gold: Array[Color] = []
var _mats: Dictionary = {}  # material letter -> [shade, base, highlight, outline]


## opts: "age" (int 18..75, default from seed), "female" (bool, default false),
##       "martial" (bool: armour/helmet instead of court dress, default false)
@warning_ignore("shadowed_global_identifier")
static func make(seed: int, nation: String, era: int, opts: Dictionary = {}) -> Image:
	return Portrait.new()._build(seed, nation, clampi(era, 0, 3), _opts(seed, opts))


## Same picture as a texture, cached by (seed, nation, era, opts).
@warning_ignore("shadowed_global_identifier")
static func texture(seed: int, nation: String, era: int, opts: Dictionary = {}) -> ImageTexture:
	var key: String = "%d|%s|%d|%s" % [seed, nation, era, str(_opts(seed, opts))]
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(make(seed, nation, era, opts))
	return _cache[key] as ImageTexture


static func _opts(sd: int, opts: Dictionary) -> Array[int]:
	var age: int = clampi(int(opts.get("age", 22 + _h(sd, 1) % 45)), 18, 75)
	return [age, int(bool(opts.get("female", false))), int(bool(opts.get("martial", false)))]


## Stateless integer hash: trait number k of a seed.
static func _h(sd: int, k: int) -> int:
	var x: int = ((sd ^ (sd >> 32)) & 0xffffffff) ^ ((k * 0x9e3779b1) & 0xffffffff)
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	x = ((x ^ (x >> 16)) * 0x45d9f3b) & 0xffffffff
	return x ^ (x >> 16)


func _r(k: int, n: int) -> int:
	return _h(_seed, k) % n


func _build(sd: int, nation: String, era: int, o: Array[int]) -> Image:
	_seed = sd
	var age: int = o[0]
	var female: bool = o[1] == 1
	var martial: bool = o[2] == 1
	var k: int = maxi(0, _NATIONS.find(nation)) * 4 + era
	var v: int = _r(5, 12)                    # headgear / dress variant
	var hats: Array = _HATS[k]
	var name: String = "f%d" % k if female else hats[v % hats.size()]
	if martial:
		name = "helm3" if k == 7 else "helm%d" % (k / 4)
	elif name == "f3" and v % 2 == 1:
		name = "f3b"
	_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
	_m.resize(_MW * (H + 4))
	_m.fill(0)
	var face: Array = _FACES[_r(2, _FACES.size())]
	_cheek = face[0]
	_jaw = float(face[1]) - float(o[1])
	_chinw = maxf(2.5, float(face[2]) - float(o[1]))
	_cy = face[3]
	_my = _cy - 4
	var sk: Color = _c(_SKIN[_r(3, _SKIN.size())])
	_skin = [_q(sk * Color(0.86, 0.75, 0.68)), sk, _q(sk.lerp(Color(1.0, 0.97, 0.88), 0.4)), _c(0x2a1a14)]
	_hair = _mat(_HAIR[clampi((age + _r(4, 9) - 38) / 10, 0, 4)])
	_black = _mat(0x26242b)
	_gold = _mat(0xcfa53e)
	_armour = 0 if not martial else (3 if k >= 8 else (2 if k in [2, 3, 7] else 1))
	_mats = {"k": _black, "h": _hair, "g": _gold, "r": _mat(0xb5332e), "w": _mat(0xe9e3d3),
		"s": _mat(0xe0d2a8), "i": _mat(0x2f2c33 if k >= 8 else 0x6b717b),
		"a": _mat(0x6b717b if _armour == 1 else _ARMOUR[_r(8, 4)])}
	_img.fill(_c(0xd6c59e))                   # aged paper, a lighter patch behind the head
	_ell(0.0, 30.0, 23.0, 26.0)
	_stamp(_mat(0xe2d4b1), false, 5)
	_shape(name + "<")
	_dress(k, female, name.begins_with("gat"))
	_face(age, female)
	if martial:                               # neck guard hanging from the helmet over the ears
		for y in range(22, 41 if k >= 8 else _cy + 6):
			_sides(y, maxf(_fhw(mini(y, _cy)) - 1.0, 6.5), 12.5 + float(y - 22) * (0.5 if k >= 8 else 0.1))
		_stamp(_mats["a"], true, _armour)
		if k >= 8 and (k < 10 or v % 2 == 0):  # the earlier kabuto carry plain horns
			_shape("horns")
	elif not female:
		var band: int = 0 if age < 30 else (1 if age < 50 else 2)
		_beard(0 if k == 11 and _r(6, 10) < 7 else int(_BEARDS[band][_r(6, 10)]))
		if k != 7:                            # the Qing forehead is shaved, the Edo pate too
			_cap(6 if k == 11 else -1, 2 if k == 11 else 1, 0)
			_stamp(_hair, false)
	_shape(name)
	if female and not martial:                # centre parting
		_px(27, 22, _skin[1], true)
		_px(27, 23, _skin[1], true)
	for i in range(H):                        # frame
		_px(0, i, _c(0x4d3b28), true)
		_px(i, 0, _c(0x4d3b28), true)
		_px(i, H - 1, _c(0x4d3b28), true)
	return _img


# ---- colours ------------------------------------------------------------------------

func _c(hex: int) -> Color:
	return Color8((hex >> 16) & 255, (hex >> 8) & 255, hex & 255)


func _q(c: Color) -> Color:
	return Color8(roundi(c.r * 255.0), roundi(c.g * 255.0), roundi(c.b * 255.0))


## Material from one base colour: [shade, base, highlight, outline].
func _mat(hex: int, dark: float = 0.0) -> Array[Color]:
	var b: Color = _c(hex).darkened(dark)
	var cool: Color = Color(0.16, 0.10, 0.22)
	return [_q(b.darkened(0.22).lerp(cool, 0.14)), _q(b), _q(b.lerp(Color(1.0, 0.96, 0.84), 0.26)),
		_q(b.darkened(0.6).lerp(cool, 0.35))]


# ---- mask drawing ------------------------------------------------------------------

func _row(y: int, x0: int, x1: int) -> void:
	x0 = maxi(x0, -2)
	x1 = mini(x1, W + 1)
	if y < -2 or y > H + 1 or x1 < x0:
		return
	for x in range(x0, x1 + 1):
		_m[(y + 2) * _MW + x + 2] = 1
	var r: Rect2i = Rect2i(x0, y, x1 - x0 + 1, 1)
	_box = r if _box.size.x == 0 else _box.merge(r)


func _sym(y: int, hw: float, dx: float = 0.0) -> void:
	_row(y, ceili(_CX + dx - hw), floori(_CX + dx + hw))


## The two mirrored spans of row y that lie between `inner` and `outer` px from the axis.
func _sides(y: int, inner: float, outer: float) -> void:
	_row(y, ceili(_CX - outer), floori(_CX - inner))
	_row(y, ceili(_CX + inner), floori(_CX + outer))


## Mirrored shape from row y0 to y1 whose half-width goes from hw0 to hw1; r rounds the top.
func _dome(y0: int, y1: int, hw0: float, hw1: float, r: float = 0.0, dx: float = 0.0) -> void:
	for y in range(y0, y1 + 1):
		var hw: float = lerpf(hw0, hw1, float(y - y0) / maxf(1.0, float(y1 - y0)))
		var d: float = r - float(y - y0) - 0.5
		if d > 0.0:
			hw -= r - sqrt(maxf(0.0, r * r - d * d))
		_sym(y, hw, dx)


## Ellipse: a mirrored pair dx px off the axis, or (dx <= 0) a single one at -dx.
func _ell(dx: float, cy: float, rx: float, ry: float, y1: int = H + 1) -> void:
	for y in range(ceili(cy - ry), mini(y1, floori(cy + ry)) + 1):
		var hw: float = rx * sqrt(1.0 - pow((float(y) - cy) / ry, 2.0))
		_sym(y, hw, -dx)
		if dx > 0.0:
			_sym(y, hw, dx)


## Thick line of w x h blocks in the left half, mirrored to the right unless `single`.
func _bar(x0: float, y0: float, x1: float, y1: float, w: int, h: int, single: bool = false) -> void:
	var n: int = maxi(1, ceili(maxf(absf(x1 - x0), absf(y1 - y0))))
	for i in range(n + 1):
		var x: int = roundi(lerpf(x0, x1, float(i) / float(n)))
		var y: int = roundi(lerpf(y0, y1, float(i) / float(n)))
		for j in range(h):
			_row(y + j, x, x + w - 1)
			if not single:
				_row(y + j, W - x - w, W - 1 - x)


## Hair on the skull. top = bare half-width above the hairline (-1: none), side = temple
## width, grow = 1 for hair with volume (a pixel beyond the skull).
func _cap(top: int, side: int, grow: int) -> void:
	for y in range(18 - grow * 2, 32):
		var hw: float = _fhw(maxi(y + grow, 18)) + float(grow)
		var open: int = maxi(top, (y - 21) * 2 if y > 22 else -1)
		if y > 24:
			open = floori(hw - 0.5 - float(side))
		if open < 0:
			_sym(y, hw)
		else:
			_sides(y, float(open) + 0.5, hw)


## Paints the mask with a material and clears it. Patterns: 1 small plates, 2 studs,
## 3 laced rows, 4 braid, 5 flat (no shading), 6 ribs.
func _stamp(mat: Array[Color], outline: bool = true, pattern: int = 0) -> void:
	var r: Rect2i = _box.grow(1).intersection(Rect2i(0, 0, W, H))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i: int = (y + 2) * _MW + x + 2
			if _m[i] == 0:
				if outline and _m[i - 1] + _m[i + 1] + _m[i - _MW] + _m[i + _MW] > 0:
					_img.set_pixel(x, y, mat[3])
				continue
			var lit: bool = _m[i - 1] == 0 or _m[i - _MW] == 0
			var dark: bool = _m[i + 1] == 0 or _m[i + _MW] == 0 or _m[i + 2] == 0
			var c: Color = mat[1] if lit == dark or pattern == 5 else (mat[2] if lit else mat[0])
			var odd: int = 2 if y % 6 < 3 else 0
			if pattern == 1 and (y % 3 == 0 or (x + odd) % 4 == 0):
				c = mat[0]
			elif pattern == 2 and y % 3 == 1 and (x + odd) % 4 == 0:
				c = _gold[2]
			elif pattern == 3 and (y % 3 == 0 or x % 2 == 0):
				c = _black[1] if y % 3 == 0 else mat[2]
			elif (pattern == 4 and (x + y * 2) % 5 == 0) or (pattern == 6 and (x + 1) % 3 == 0):
				c = mat[2]
			_img.set_pixel(x, y, c)
	_m.fill(0)
	_box = Rect2i()


func _px(x: int, y: int, c: Color, mirror: bool = false) -> void:
	if x >= 0 and x < W and y >= 0 and y < H:
		_img.set_pixel(x, y, c)
	if mirror:
		_px(W - 1 - x, y, c)


## Runs one shape list of _SHAPES (see there for the ops).
func _shape(name: String) -> void:
	for op: String in String(_SHAPES.get(name, "")).split("|", false):
		var a: PackedStringArray = op.split(" ")
		var n: PackedFloat64Array = (op + " 0 0 0 0 0 0").split_floats(" ")
		match a[0]:
			"D": _dome(int(n[1]), int(n[2]), n[3], n[4], n[5], n[6])
			"E": _ell(n[1], n[2], n[3], n[4], int(n[5]) if n[5] > 0.0 else H + 1)
			"B": _bar(n[1], n[2], n[3], n[4], int(n[5]), int(n[6]), n[7] > 0.0)
			"C": _cap(int(n[1]), int(n[2]), int(n[3]))
			"S": _stamp(_mats[a[1]], n[2] == 0.0, int(n[3]))
			"P": _px(int(n[1]), int(n[2]), _mats[a[3]][1], n[4] == 0.0)
			"W":                              # brim shadow: darken the lit skin of a row
				for x in range(W):
					var c: Color = _img.get_pixel(x, int(n[1]))
					if c.is_equal_approx(_skin[1]) or c.is_equal_approx(_skin[2]):
						_img.set_pixel(x, int(n[1]), _skin[0])
			"K":                              # cord along the jaw, tied under the chin
				for y in range(40, _cy + 1):
					_px(ceili(_CX - _fhw(y)) - 1, y, _mats[a[1]][1], true)
				for x in range(25, 28):
					_px(x, _cy + 1 + (x - 25) % 2, _mats[a[1]][1], true)
			"N":                              # beads: off px either side, closing in below row bend
				for y in range(int(n[1]), H):
					var o: int = roundi(n[2] - maxf(0.0, float(y) - (n[3] if n[3] > 0.0 else float(_cy))) * n[4])
					if o >= 0:
						_px(27 - o, y, _gold[1] if y % 2 == 0 else _black[3], true)


# ---- body ----------------------------------------------------------------------------

func _dress(k: int, female: bool, gat: bool) -> void:
	var pal: Array = _ROBES_F[k / 4] if female else (_COATS if gat else _ROBES[k / 4][k % 4])
	var pick: int = _r(7, pal.size())
	var robe: Array[Color] = _mats["a"] if _armour > 0 else _mat(pal[pick])
	var band: Color = _mats["r"][1] if _armour > 0 else _mat(pal[(pick + 1) % pal.size()] if female else pal[pick], 0.3)[1]
	var inner: Array[Color] = _mat(0x9fb4cf if k == 7 else 0xe9e3d3)
	var wings: bool = k == 11 and _armour == 0 and not female   # kamishimo over the kimono
	for y in range(50, H + 2):
		_sym(y, (8.0 + 20.0 * sqrt(minf(1.0, float(y - 50) / 9.0))) * (0.86 if female else (0.8 if wings else 1.0)))
	_stamp(robe, true, _armour)
	var nw: float = 4.5 if female else 5.5
	var neck: Array[Color] = [_q(_skin[0].darkened(0.12)), _skin[0], _skin[0], _skin[3]]
	if not gat and _armour == 0 and (k == 7 or (not female and k <= 8)):
		_ell(0.0, 49.5, 8.5, 5.0)             # round neckline showing the inner collar
		_stamp(inner)
		_dome(_cy - 4, 47, nw, nw)
		_ell(0.0, 48.0, nw, 4.5)
		_stamp(neck, false)
	else:                                     # crossed collar: the lapel on the viewer's right lies on top
		for y in range(_cy - 4, 57):
			_sym(y, minf(nw, floorf(4.0 - float(y - 47) * 0.45) + 1.5))
		_stamp(neck, false)
		for s: int in [-1, 1]:
			for y in range(47, H):
				var e: int = floori(4.0 - float(y - 47) * 0.45)
				for j in range(5 if s > 0 or e >= 0 else 0):
					_px((28 + e if s > 0 else 27 - e) + s * j, y, inner[1] if j < 2 else band)
	if k == 7 and _armour == 0 and not female and _r(9, 2) == 0:
		_shape("necklace")
	if wings:                                 # stiff shoulder panels, pointed at the tips
		for y in range(50, H + 2):
			var t: float = float(y - 50)
			_sides(y, 7.5 - t * 0.4, minf(13.0 + 6.5 * t, maxf(20.0, 29.0 - 1.5 * t)))
		_stamp(_mat([0x6f8296, 0x8a7f66, 0x5f7a6f][_r(9, 3)]))


# ---- face ----------------------------------------------------------------------------

## Half-width of the head at row y.
func _fhw(y: int) -> float:
	if y <= 31:
		return _cheek * pow(maxf(0.0, 1.0 - pow(float(31 - y) / 14.0, 2.6)), 0.385)
	var jy: int = _cy - 5
	if y <= jy:
		return lerpf(_cheek, _jaw, float(y - 31) / float(jy - 31))
	var u: float = minf(1.0, float(y - jy) / float(_cy - jy))
	return _chinw + (_jaw - _chinw) * sqrt(1.0 - u * u)


func _face(age: int, female: bool) -> void:
	for y in range(18, _cy + 1):
		_sym(y, _fhw(y))
	_ell(_cheek + 0.5, 35.0, 1.8, 2.5 + 0.5 * float(_r(10, 3)))   # ears
	_stamp(_skin)
	var sh: Color = _skin[0]
	var deep: Color = _q(sh.darkened(0.28))
	_px(ceili(_CX - _cheek) - 1, 35, sh, true)
	var cols: Dictionary = {"k": _c(0x4a2f25), "w": _c(0xf4eee0), "i": _c(0x140e0d), "s": sh}
	var eye: Array = _EYES[_r(11, _EYES.size())]
	var brow: Array = _BROWS[_r(12, 3 if female else _BROWS.size())]
	var thick: int = 1 if not female and _r(13, 3) == 0 else 0
	var lift: int = 1 if _r(14, 4) == 0 else 0                # one brow sits a pixel higher
	for i in range(5):
		for r in range(3):
			if cols.has(eye[r][i]):
				_px(20 + i, _EY - 1 + r, cols[eye[r][i]], true)
		for t in range(thick + 1):
			var by: int = _EY - 3 + int(brow[i]) - t
			if by < _EY:
				_px(20 + i, by, _hair[0])
				_px(35 - i, by - lift, _hair[0])
	var nb: int = _EY + 6 + (1 if _cy >= 48 else 0)           # nose: shaded on the right
	var nose: int = _r(15, 4)
	var nw: int = 1 if nose == 1 else 0
	for y in range(_EY + 1, nb):
		_px(29, y, sh)
		if y > _EY + 2:
			_px(27, y, _skin[2])
	for x in range(27 - nw, 29 + nw):
		_px(x, nb, sh)
	_px(26 - nw, nb, deep, true)
	if nose == 2:
		_px(27, nb + 1, sh, true)
	if nose == 3:
		_px(25, nb - 1, sh, true)
	var mouth: int = _r(16, 2 if female else 5)               # 2 smile, 3 smirk, 4 frown
	var mw: int = 2 + mouth % 2
	var lip: Color = _c(0xa8322f) if female else _c(0x6e3229)
	for x in range(28 - mw, 28 + mw):
		var corner: bool = x == 28 - mw or (x == 27 + mw and mouth != 3)
		_px(x, _my + (0 if not corner or mouth < 2 else (1 if mouth == 4 else -1)), lip)
	_px(27, _my + 2, sh, true)
	if female:
		_px(27, _my + 1, lip, true)
	if age >= 42:                                             # folds beside the mouth
		_px(24, nb + 1, sh, true)
		_px(23, nb + 2, sh, true)
	if age >= 52:                                             # bags, forehead line
		for x in range(21, 24):
			_px(x, _EY + 2, sh, true)
		for x in range(24, 28):
			_px(x, 28, sh, true)
	if age >= 62:                                             # second line, hollow cheeks
		for x in range(25, 28):
			_px(x, 26, sh, true)
		_px(21, nb, sh, true)
		_px(21, nb + 1, sh, true)
	if _r(17, 5) == 0:                                        # mole
		_px(22 + 11 * _r(18, 2), nb + _r(19, 3), deep)


func _beard(kind: int) -> void:
	if kind == 0:
		return
	for i in range(5):                                        # moustache
		_px(27 - i, _my - 2 + (1 if i >= 3 else 0), _hair[1], true)
	if kind >= 3:
		_px(22, _my, _hair[1], true)
		_px(22, _my + 1, _hair[1], true)
	for y in range(_my + 2, _cy + (11 if kind == 3 else 3)):
		var t: float = float(y - _my - 2)
		if kind == 2:
			_sym(y, 2.5 - t * 0.3)
		elif kind == 3:
			_sym(y, 3.5 - t * 0.19)
		elif kind == 4:
			_sym(y, _fhw(mini(y, _cy)) - float(maxi(0, y - _cy)) * 1.5 + 0.5)
	if kind == 4:
		for y in range(_EY + 4, _my + 2):
			_sides(y, _fhw(y) - 2.0, _fhw(y))
	_stamp(_hair, false)
