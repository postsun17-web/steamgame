class_name Graph
extends Control
## A small line graph of one number over the months.

var values: PackedFloat32Array = PackedFloat32Array()
var line_color: Color = UI.GOLD
var caption: String = ""
var first_label: String = ""
var last_label: String = ""


func _init(title: String, color: Color) -> void:
	caption = title
	line_color = color
	custom_minimum_size = Vector2(330, 132)


func set_values(v: PackedFloat32Array, from_text: String, to_text: String) -> void:
	values = v
	first_label = from_text
	last_label = to_text
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var r := Rect2(Vector2(4, 22), size - Vector2(8, 40))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.1, 0.11, 0.75))
	draw_rect(r, Color(0.02, 0.06, 0.07, 0.9))
	draw_string(font, Vector2(6, 16), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.PAPER)
	if values.size() < 2:
		return
	var lo := values[0]
	var hi := values[0]
	for v in values:
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if lo > 0.0:
		lo = 0.0
	if hi - lo < 1.0:
		hi = lo + 1.0
	var now := values[values.size() - 1]
	draw_string(font, Vector2(size.x - 126, 16), Lang.num(int(now)), HORIZONTAL_ALIGNMENT_RIGHT, 120, 14, line_color)
	# Zero line when the series dips below it.
	if lo < 0.0:
		var zy := r.position.y + r.size.y * (hi / (hi - lo))
		draw_line(Vector2(r.position.x, zy), Vector2(r.end.x, zy), Color(1, 1, 1, 0.18), 1.0)
	var pts := PackedVector2Array()
	var n := values.size()
	for i in n:
		var x := r.position.x + r.size.x * float(i) / float(n - 1)
		var y := r.end.y - r.size.y * ((values[i] - lo) / (hi - lo))
		pts.append(Vector2(x, y))
	draw_polyline(pts, line_color, 1.5)
	draw_string(font, Vector2(6, size.y - 4), first_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.DIM)
	draw_string(font, Vector2(size.x - 126, size.y - 4), last_label, HORIZONTAL_ALIGNMENT_RIGHT, 120, 11, UI.DIM)
	draw_string(font, Vector2(r.position.x + 3, r.position.y + 12), Lang.num(int(hi)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.DIM)
