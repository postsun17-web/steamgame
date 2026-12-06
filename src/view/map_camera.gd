class_name MapCamera
extends Camera2D
## Map camera: keyboard / edge / drag panning and stepped zoom that keeps pixels crisp.

const ZOOMS: Array[float] = [0.5, 1.0, 1.5, 2.0, 3.0]
const PAN_SPEED := 900.0   # screen pixels per second

var zoom_index: int = 3
var bounds: Rect2 = Rect2(-2000, 0, 4000, 2000)
var edge_scroll: bool = false
var keys_enabled: bool = true
var _dragging: bool = false
var _drag_moved: float = 0.0


func _ready() -> void:
	position_smoothing_enabled = false
	_apply_zoom()


func set_map(w: int, h: int) -> void:
	bounds = Iso.map_rect(w, h)
	_clamp()


func _apply_zoom() -> void:
	var z := ZOOMS[zoom_index]
	zoom = Vector2(z, z)


func set_zoom_index(i: int, keep_screen_point: Variant = null) -> void:
	i = clampi(i, 0, ZOOMS.size() - 1)
	if i == zoom_index:
		return
	var before := Vector2.ZERO
	var has_anchor := keep_screen_point is Vector2
	if has_anchor:
		before = screen_to_map(keep_screen_point)
	zoom_index = i
	_apply_zoom()
	if has_anchor:
		position += before - screen_to_map(keep_screen_point)
	_clamp()


func zoom_step(d: int, keep_screen_point: Variant = null) -> void:
	set_zoom_index(zoom_index + d, keep_screen_point)


func screen_to_map(p: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	return position + (p - vp * 0.5) / zoom.x


func map_to_screen(p: Vector2) -> Vector2:
	var vp := get_viewport_rect().size
	return (p - position) * zoom.x + vp * 0.5


func focus_tile(t: Vector2i) -> void:
	position = Iso.centre(t.x, t.y)
	_clamp()


func focus_point(p: Vector2) -> void:
	position = p
	_clamp()


## Map-view rectangle currently on screen.
func view_rect() -> Rect2:
	var size := get_viewport_rect().size / zoom.x
	return Rect2(position - size * 0.5, size)


func _clamp() -> void:
	position.x = clampf(position.x, bounds.position.x, bounds.end.x)
	position.y = clampf(position.y, bounds.position.y, bounds.end.y)
	# Snap to whole screen pixels so the pixel art never shimmers.
	var z := zoom.x
	position = (position * z).round() / z


## True while the right button drag has moved far enough to count as panning (so the
## release is not treated as "cancel tool").
func drag_was_pan() -> bool:
	return _drag_moved > 6.0


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_step(1, mb.position)
			return true
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_step(-1, mb.position)
			return true
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			if mb.pressed:
				_drag_moved = 0.0
			return mb.button_index == MOUSE_BUTTON_MIDDLE
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_drag_moved += mm.relative.length()
		if _drag_moved > 6.0:
			position -= mm.relative / zoom.x
			_clamp()
			return true
	return false


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if keys_enabled and not Input.is_key_pressed(KEY_CTRL):
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			dir.x -= 1
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			dir.x += 1
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			dir.y -= 1
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			dir.y += 1
	if keys_enabled and edge_scroll and get_window().has_focus():
		var m := get_viewport().get_mouse_position()
		var vp := get_viewport_rect().size
		if m.x >= 0 and m.y >= 0 and m.x <= vp.x and m.y <= vp.y:
			if m.x < 4:
				dir.x -= 1
			elif m.x > vp.x - 5:
				dir.x += 1
			if m.y < 4:
				dir.y -= 1
			elif m.y > vp.y - 5:
				dir.y += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * PAN_SPEED * delta / zoom.x
		_clamp()
