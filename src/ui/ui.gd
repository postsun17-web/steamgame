class_name UI
extends RefCounted
## Shared look of the interface (dark teal, wood, gold trim) and small factory helpers
## so screens can be built in code without repeating styling.

const Folio = preload("res://src/ui/folio_art.gd")
const TEAL_DARK := Color("#0b2428")
const TEAL := Color("#123a40")
const TEAL_LIGHT := Color("#1d565c")
const GOLD := Color("#e2c069")
const GOLD_DIM := Color("#a8883f")
const PAPER := Color("#fbf2da")
const DIM := Color("#bdc9bf")
const RED := Color("#f08a72")
const GREEN := Color("#9ad68c")
const YELLOW := Color("#f0d070")
const INK := Color("#1b1410")

const FONT_KO: PackedStringArray = ["Malgun Gothic", "Noto Sans CJK KR", "Noto Sans KR", "Apple SD Gothic Neo"]
const FONT_JA: PackedStringArray = ["Yu Gothic UI", "Meiryo", "Noto Sans CJK JP", "Hiragino Sans"]
const FONT_SC: PackedStringArray = ["Microsoft YaHei UI", "Noto Sans CJK SC", "PingFang SC"]
const FONT_TC: PackedStringArray = ["Microsoft JhengHei UI", "Noto Sans CJK TC", "PingFang TC"]
const FONT_LATIN: PackedStringArray = ["Segoe UI", "DejaVu Sans", "sans-serif"]

static var theme: Theme
static var font: Font
static var font_bold: Font
static var font_display: Font
static var _crests: Dictionary = {}

# Small original tile motifs, drawn at integral multiples of seventeen pixels.
# Lotus, interlocking lozenges, and a folded fan. Not official national emblems.
const CRESTS := {
	"korea": [
		"........+........",
		".......+o+.......",
		"......+o#o+......",
		"..+...+###+...+..",
		"..oo.+##*##+.oo..",
		"..o#o+##*##+o#o..",
		"...o#o+#*#+o#o...",
		"+..+##o+*+o##+..+",
		"ooo.+##o*o##+.ooo",
		".+#oo+#***#+oo#+.",
		"..+##o+***+o##+..",
		"...++#o+*+o#++...",
		".....++ooo++.....",
		"..ooo+++*+++ooo..",
		".+#+...+o+...+#+.",
		".......+#+.......",
		"........+........",
	],
	"china": [
		"........o........",
		".......o*o.......",
		"......o+.+o......",
		"...ooo+...+ooo...",
		"...o.+o+.+o+.o...",
		"...o+.+ooo+.+o...",
		"..o+o+.+++.+o+o..",
		".o+.+o+#*#+o+.+o.",
		"o*...o+***+o...*o",
		".o+.+o+#*#+o+.+o.",
		"..o+o+.+++.+o+o..",
		"...o+.+ooo+.+o...",
		"...o.+o+.+o+.o...",
		"...ooo+...+ooo...",
		"......o+.+o......",
		".......o*o.......",
		"........o........",
	],
	"japan": [
		".................",
		"......ooooo......",
		"...ooo**o**ooo...",
		"..o**o##o##o**o..",
		".o*o##o#o#o##o*o.",
		"o*##o#o#o#o#o##*o",
		"+o##o#o#o#o#o##o+",
		".+o##o#ooo#o##o+.",
		"..+oo+o+o+o+oo+..",
		"...+o+o.o.o+o+...",
		".....+o+o+o+.....",
		"......+ooo+......",
		".......+*+.......",
		"......+o+o+......",
		".....+o...o+.....",
		".................",
		".................",
	],
}


static func crest(nation: String = "") -> Texture2D:
	var key := nation if CRESTS.has(nation) else Assets.skin
	if not CRESTS.has(key):
		key = "korea"
	if not _crests.has(key):
		var art: Array = CRESTS[key]
		var tones := {"+": Color("#b58b4b"), "o": Color("#edca7c"), "*": Color("#fff1be"),
			"#": accent(key)}
		var img := Image.create(17, 17, false, Image.FORMAT_RGBA8)
		for y in art.size():
			for x in 17:
				var c: String = art[y][x]
				if tones.has(c):
					img.set_pixel(x, y, tones[c])
		_crests[key] = ImageTexture.create_from_image(img)
	return _crests[key]


static func accent(nation: String = "") -> Color:
	match nation if nation != "" else Assets.skin:
		"china": return Color("#ef8b65")
		"japan": return Color("#8fc4e9")
	return Color("#7bc8aa")


## System fonts to try, in order. The interface language goes first so shared Chinese
## characters take the shapes its readers expect; the rest follow as fallbacks.
static func font_names() -> PackedStringArray:
	var groups: Array = [FONT_KO, FONT_JA, FONT_SC, FONT_TC]
	match Lang.locale:
		"ja":
			groups = [FONT_JA, FONT_KO, FONT_SC, FONT_TC]
		"zh_CN":
			groups = [FONT_SC, FONT_TC, FONT_JA, FONT_KO]
		"zh_TW":
			groups = [FONT_TC, FONT_SC, FONT_JA, FONT_KO]
	var out := PackedStringArray()
	for g: PackedStringArray in groups:
		out.append_array(g)
	out.append_array(FONT_LATIN)
	return out


## Forgets the built theme (after a skin or language change); build_theme() makes a new one.
static func reset_theme() -> void:
	theme = null


static func build_theme() -> Theme:
	if theme != null:
		return theme
	var f := SystemFont.new()
	f.font_names = font_names()
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	f.hinting = TextServer.HINTING_LIGHT
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font = f
	var fb := SystemFont.new()
	fb.font_names = font_names()
	fb.font_weight = 700
	fb.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font_bold = fb
	# Keep counters in the compact UI face. Use a book face for page and city titles.
	var display := SystemFont.new()
	var names := PackedStringArray()
	match Lang.locale:
		"ko": names = ["Noto Serif KR", "Noto Serif CJK KR", "Batang"]
		"ja": names = ["Yu Mincho", "Noto Serif CJK JP", "Hiragino Mincho ProN"]
		"zh_CN": names = ["SimSun", "Noto Serif CJK SC", "Songti SC"]
		"zh_TW": names = ["PMingLiU", "Noto Serif CJK TC", "Songti TC"]
		_: names = ["Georgia", "Liberation Serif", "DejaVu Serif"]
	names.append_array(font_names())
	display.font_names = names
	display.font_weight = 700
	display.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	display.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font_display = display

	var t := Theme.new()
	t.default_font = f
	t.default_font_size = 15

	t.set_color("font_color", "Label", PAPER)
	t.set_constant("line_spacing", "Label", 3)

	t.set_stylebox("panel", "PanelContainer", Assets.box("panel", 6))
	t.set_stylebox("panel", "Panel", Assets.box("panel", 6))

	# Reserve brass for the active tool. A quiet rim keeps adjacent controls distinct.
	var base := lacquer()
	var idle := surface(base.lerp(accent(), 0.125), Color(PAPER, 0.20))
	idle.border_width_bottom = 2
	var hover := surface(base.lerp(accent(), 0.24), Color(GOLD, 0.90))
	hover.border_width_bottom = 2
	var active := surface(base.darkened(0.25), GOLD_DIM)
	active.border_width_bottom = 3
	var disabled := surface(base.darkened(0.12), Color(PAPER, 0.09))
	var focus := surface(Color.TRANSPARENT, GOLD)
	focus.draw_center = false
	for cls in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", cls, idle)
		t.set_stylebox("hover", cls, hover)
		t.set_stylebox("pressed", cls, active)
		t.set_stylebox("hover_pressed", cls, active)
		t.set_stylebox("disabled", cls, disabled)
		t.set_stylebox("focus", cls, focus)
		t.set_color("font_color", cls, PAPER)
		t.set_color("font_hover_color", cls, Color.WHITE)
		t.set_color("font_pressed_color", cls, GOLD)
		t.set_color("font_hover_pressed_color", cls, GOLD)
		t.set_color("font_focus_color", cls, PAPER)
		t.set_color("font_disabled_color", cls, Color("#919c97"))
		t.set_color("icon_disabled_color", cls, Color(1, 1, 1, 0.45))
		t.set_color("icon_normal_color", cls, Color.WHITE)
		t.set_constant("h_separation", cls, 6)

	t.set_stylebox("normal", "LineEdit", Assets.box("inset", 4))
	t.set_stylebox("focus", "LineEdit", Assets.box("inset_focus", 4))
	t.set_stylebox("read_only", "LineEdit", Assets.box("inset", 4))
	t.set_color("font_color", "LineEdit", PAPER)
	t.set_color("caret_color", "LineEdit", GOLD)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.7, 0.75, 0.72, 0.6))

	t.set_stylebox("panel", "TooltipPanel", Assets.box("tip", 4))
	t.set_color("font_color", "TooltipLabel", PAPER)
	t.set_font_size("font_size", "TooltipLabel", 14)

	t.set_stylebox("panel", "PopupMenu", Assets.box("tip", 4))
	t.set_stylebox("hover", "PopupMenu", hover)
	t.set_color("font_color", "PopupMenu", PAPER)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_constant("v_separation", "PopupMenu", 8)

	t.set_stylebox("slider", "HSlider", _flat(Color(0.03, 0.1, 0.11), 3, 3))
	t.set_stylebox("grabber_area", "HSlider", _flat(GOLD_DIM, 3, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _flat(GOLD, 3, 3))

	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("scroll", "VScrollBar", _flat(Color(0.03, 0.1, 0.11, 0.7), 4, 5))
	t.set_stylebox("grabber", "VScrollBar", _flat(GOLD_DIM, 4, 5))
	t.set_stylebox("grabber_highlight", "VScrollBar", _flat(GOLD, 4, 5))
	t.set_stylebox("grabber_pressed", "VScrollBar", _flat(GOLD, 4, 5))

	t.set_color("font_color", "CheckBox", PAPER)
	t.set_color("font_hover_color", "CheckBox", Color.WHITE)
	t.set_color("font_pressed_color", "CheckBox", PAPER)
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())

	t.set_color("default_color", "RichTextLabel", PAPER)
	t.set_font("bold_font", "RichTextLabel", fb)

	t.set_constant("separation", "HSeparator", 8)
	var line := StyleBoxLine.new()
	line.color = Color(GOLD, 0.34)
	line.thickness = 1
	t.set_stylebox("separator", "HSeparator", line)
	var vertical := StyleBoxLine.new()
	vertical.vertical = true
	vertical.color = Color(GOLD, 0.25)
	t.set_stylebox("separator", "VSeparator", vertical)
	theme = t
	return t


static func _flat(c: Color, margin_v: float = 2, margin_h: float = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(2)
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	return sb


## The same family of ink colours as the three pixel-art frames.
static func lacquer() -> Color:
	match Assets.skin:
		"china":
			return Color("#36191a")
		"japan":
			return Color("#16223b")
	return Color("#0d3034")


static func surface(fill: Color, rim: Color, pad_v: float = 6, pad_h: float = 9) -> StyleBoxFlat:
	var box := _flat(fill, pad_v, pad_h)
	box.set_corner_radius_all(0)
	box.set_border_width_all(1)
	box.border_color = rim
	return box


## Narrow inlaid bar for quantities that already have a text label.
static func meter(fraction: float, tint: Color = GOLD) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size.y = 4
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = clampf(fraction, 0.0, 1.0)
	bar.add_theme_stylebox_override("background", _flat(Color(PAPER, 0.13), 0, 0))
	bar.add_theme_stylebox_override("fill", _flat(tint, 0, 0))
	return bar


static func reveal(control: Control) -> void:
	# Let automated captures see the resting state even on high-refresh displays.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--autoplay="):
			return
	control.modulate.a = 0.75
	control.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(control, "modulate:a", 1.0, 0.12)


# =======================================================================================
# Factories
# =======================================================================================

static func label(text: String, size: int = 15, color: Color = PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	if color != PAPER:
		l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func heading(text: String, size: int = 18) -> Label:
	var l := label(text, size, GOLD)
	l.add_theme_font_override("font", font_display if size >= 18 else font_bold)
	return l


## Label that wraps inside the given width.
static func text(body: String, width: float, size: int = 14, color: Color = PAPER) -> Label:
	var l := label(body, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func button(caption: String, on_press: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	if min_w > 0.0:
		b.custom_minimum_size.x = min_w
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		on_press.call())
	return b


static func icon_rect(tex: Texture2D, size: Vector2, smooth: bool = false) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func paper(pad: float = 10) -> PanelContainer:
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel", Folio.paper(Assets.skin,pad))
	return page


static func ink(value: String, size: int = 15, strong: bool = false) -> Label:
	var l := label(value,size,Color("332d25"))
	if strong:
		l.add_theme_font_override("font",font_bold)
	return l


static func ink_text(value: String, width: float, size: int = 15) -> Label:
	return text(value,width,size,Color("3f3528"))


static func panel(style: String = "panel", pad: float = 6.0) -> PanelContainer:
	var p := PanelContainer.new()
	if style == "lining":
		p.add_theme_stylebox_override("panel", _flat(lacquer(), pad, pad))
	elif style == "tip":
		p.add_theme_stylebox_override("panel", surface(lacquer().darkened(0.22), Color(GOLD, 0.4), pad + 4, pad + 6))
	else:
		p.add_theme_stylebox_override("panel", Assets.box(style, pad))
	return p


static func hbox(sep: int = 6) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h


static func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func spacer(min_size: Vector2 = Vector2.ZERO) -> Control:
	var c := Control.new()
	c.custom_minimum_size = min_size
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func gap(w: float, h: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
