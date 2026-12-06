class_name UiRoot
extends Control
## Root of every screen's interface. Fills the window and applies the UI scale, so the
## interface stays readable from 720p to 4K while the map keeps its own pixel zoom.

var ui_scale: float = 1.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UI.build_theme()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	get_viewport().size_changed.connect(fit)
	fit()


func fit() -> void:
	var vp := get_viewport_rect().size
	# Keep dialogs and HUD actions reachable when a window shrinks or moves screens.
	var fit_scale := minf(vp.x / 1280.0, vp.y / 720.0)
	ui_scale = minf(Settings.effective_ui_scale(vp.y), maxf(0.01, fit_scale))
	scale = Vector2(ui_scale, ui_scale)
	position = Vector2.ZERO
	size = vp / ui_scale


## Window pixels -> this root's coordinates.
func to_ui(p: Vector2) -> Vector2:
	return p / ui_scale
