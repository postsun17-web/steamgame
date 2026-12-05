class_name WeatherView
extends CanvasLayer
## Rain, storm and snow over the map (under the interface). Only for show: the drops are
## a pattern that scrolls with time, not simulated things.

var world: World
var _canvas: Control
var _t: float = 0.0
var _amount: float = 0.0           # 0..1, eased in and out
var _kind: String = "clear"


func _init(w: World) -> void:
	world = w
	layer = 5
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_paint)
	add_child(_canvas)


func _process(delta: float) -> void:
	_t += delta
	var want := 0.0 if world.weather == "clear" else 1.0
	if world.weather != "clear":
		_kind = world.weather
	_amount = move_toward(_amount, want, delta * 0.6)
	if _amount > 0.0:
		_canvas.queue_redraw()
	elif _canvas.visible:
		_canvas.visible = false
	if _amount > 0.0 and not _canvas.visible:
		_canvas.visible = true


static func _h(n: int) -> float:
	var x := (n * 374761393 + 668265263) & 0x7fffffff
	x = (x ^ (x >> 13)) * 1274126177 & 0x7fffffff
	return float(x % 10007) / 10007.0


func _paint() -> void:
	var size := _canvas.size
	if _amount <= 0.0 or size.x <= 0.0:
		return
	if _kind == "snow":
		_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.85, 0.9, 1.0, 0.06 * _amount))
		var n := int(260 * _amount)
		for i in n:
			var fall := 26.0 + _h(i * 3 + 1) * 34.0
			var x := fmod(_h(i * 3) * size.x + sin(_t * 0.9 + i) * 14.0 + size.x, size.x)
			var y := fmod(_h(i * 3 + 2) * size.y + _t * fall, size.y)
			var s := 2.0 if _h(i * 7) > 0.6 else 1.0
			_canvas.draw_rect(Rect2(x, y, s, s), Color(1, 1, 1, 0.85))
		return
	var storm := _kind == "storm"
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.14, 0.22, (0.30 if storm else 0.14) * _amount))
	var count := int((520 if storm else 260) * _amount)
	var slant := -0.55 if storm else -0.22
	var speed := 900.0 if storm else 640.0
	var span := size.y + 80.0
	for i in count:
		var y := fmod(_h(i * 5 + 1) * span + _t * speed * (0.8 + _h(i * 5 + 3) * 0.4), span) - 40.0
		var x := fmod(_h(i * 5) * (size.x + 300.0) + y * slant + size.x + 300.0, size.x + 300.0) - 20.0
		var l := (16.0 if storm else 9.0) + _h(i * 5 + 2) * 10.0
		_canvas.draw_line(Vector2(x, y), Vector2(x + l * slant, y + l), Color(0.8, 0.88, 0.97, 0.55 if storm else 0.45), 1.0)
