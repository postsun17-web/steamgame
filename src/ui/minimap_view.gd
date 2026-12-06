class_name MinimapView
extends Control
## Minimap in the right-hand panel: the whole map as a diamond, the part on screen as a
## frame. Click or drag to move the camera.

const SIZE := Vector2(236, 118)
const REFRESH_SECONDS := 1.0

var game: Game
var _tex: ImageTexture
var _dirty: bool = true
var _since: float = REFRESH_SECONDS
var _drag: bool = false


func _init(g: Game) -> void:
	game = g
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var w := g.world
	w.tile_changed.connect(func(_x: int, _y: int) -> void: _dirty = true)
	w.building_added.connect(func(_b: Building) -> void: _dirty = true)
	w.building_removed.connect(func(_b: Building) -> void: _dirty = true)


func _process(delta: float) -> void:
	_since += delta
	if _dirty and _since >= REFRESH_SECONDS:
		_dirty = false
		_since = 0.0
		var img := Minimap.render(game.world)
		if _tex == null or _tex.get_size() != Vector2(img.get_size()):
			_tex = ImageTexture.create_from_image(img)
		else:
			_tex.update(img)
	queue_redraw()


## Rectangle of the control that the map image occupies (letterboxed, 2:1).
func _image_rect() -> Rect2:
	if _tex == null:
		return Rect2(Vector2.ZERO, size)
	var ts := _tex.get_size()
	var s := minf(size.x / ts.x, size.y / ts.y)
	var dst := ts * s
	return Rect2((size - dst) * 0.5, dst)


func _draw() -> void:
	var chart := Rect2(Vector2.ZERO, size)
	draw_rect(chart,UI.lacquer().darkened(0.34))
	draw_rect(chart,Color(UI.GOLD,0.48),false,1)
	for p: Vector2 in [Vector2.ZERO,Vector2(size.x,0),Vector2(0,size.y),size]:
		var s := Vector2(1 if p.x == 0 else -1,1 if p.y == 0 else -1)
		for i in 3:
			var o := p+s*(4+i*4)
			draw_line(o,o+Vector2(s.x*(18-5*i),0),Color(UI.GOLD,0.55-0.1*i),1)
			draw_line(o,o+Vector2(0,s.y*(18-5*i)),Color(UI.GOLD,0.55-0.1*i),1)
	if _tex == null:
		return
	var r := _image_rect()
	draw_texture_rect(_tex, r, false)
	var s := r.size.x / _tex.get_size().x
	var view := game.cam.view_rect()
	var a := Minimap.from_map(game.world, view.position) * s + r.position
	var b := Minimap.from_map(game.world, view.end) * s + r.position
	var frame := Rect2(a, b - a).intersection(Rect2(Vector2.ZERO, size))
	draw_rect(frame, Color(1, 1, 1, 0.12))
	draw_rect(frame, UI.GOLD, false, 1.0)


func _go(p: Vector2) -> void:
	if _tex == null:
		return
	var r := _image_rect()
	var s := r.size.x / _tex.get_size().x
	game.cam.focus_point(Minimap.to_map(game.world, (p - r.position) / s))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = event.pressed
		if _drag:
			_go((event as InputEventMouseButton).position)
		accept_event()
	elif event is InputEventMouseMotion and _drag:
		_go((event as InputEventMouseMotion).position)
		accept_event()
