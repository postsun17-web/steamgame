class_name Backdrop
extends Node2D
## Living scenery behind the title screen: a small village that goes about its day while
## the camera drifts across it.

var world: World
var map: MapView
var cam: MapCamera
var _acc: float = 0.0
var _t: float = 0.0
var _anchor: Vector2


func _init(sd: int) -> void:
	world = Scenario.new_game({"seed": sd, "map_kind": "harbor", "size": 100, "city": ""})


func _ready() -> void:
	map = MapView.new()
	add_child(map)
	map.bind(world)
	cam = MapCamera.new()
	cam.keys_enabled = false
	add_child(cam)
	cam.set_map(world.w, world.h)
	cam.make_current()
	_anchor = Iso.centre(world.start.x, world.start.y)
	cam.focus_point(_anchor)


func _process(delta: float) -> void:
	_t += delta
	cam.focus_point(_anchor + Vector2(cos(_t * 0.05) * 140.0, sin(_t * 0.07) * 60.0))
	_acc += minf(delta, 0.1) * Balance.TICKS_PER_SECOND
	while _acc >= 1.0:
		world.step()
		_acc -= 1.0
	map.alpha = _acc
