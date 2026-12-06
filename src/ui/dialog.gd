class_name Dialog
extends Control
## A window inside the game: dims what is behind it, shows a framed panel with a title
## and a close button, and holds whatever content the caller adds to `body`.

signal closed

var body: VBoxContainer
var frame: PanelContainer
var title_label: Label
var closable: bool = true
var _dim: ColorRect
const Landscape = preload("res://src/ui/civic_scene.gd")


func _init(title: String, min_size: Vector2 = Vector2(420, 0), dim: bool = true) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim = ColorRect.new()
	_dim.color = Color(0.025, 0.045, 0.05, 0.57 if dim else 0.39)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	frame = UI.panel("window", -2)
	frame.custom_minimum_size = min_size
	centre.add_child(frame)
	var lining := UI.panel("lining", 14)
	frame.add_child(lining)
	var v := UI.vbox(8)
	lining.add_child(v)
	var head := UI.hbox(10)
	v.add_child(head)
	var in_city := not Lang.scope_setting.is_empty()
	var crest := UI.Folio.seal(Assets.skin,SettingDB.era_of(Lang.scope_setting)) if in_city else UI.crest()
	var mark := UI.icon_rect(crest, Vector2(32,32))
	mark.name = "Crest"
	head.add_child(mark)
	title_label = UI.heading(title, 21)
	head.add_child(title_label)
	head.add_child(UI.spacer())
	if in_city and min_size.x >= 660:
		var vignette := Control.new()
		vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vignette.custom_minimum_size = Vector2(187,36)
		vignette.clip_contents = true
		head.add_child(vignette)
		var scene := Landscape.new(Assets.skin)
		scene.scale = Vector2(0.5,0.5)
		scene.position.y = -17
		vignette.add_child(scene)
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0,0.22,0.83,1])
		fade.colors = PackedColorArray([UI.lacquer(), Color(UI.lacquer(),0.05),Color(UI.lacquer(),0.05),UI.lacquer()])
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		ramp.width = 96
		var veil := UI.icon_rect(ramp,Vector2(187,36))
		veil.stretch_mode = TextureRect.STRETCH_SCALE
		vignette.add_child(veil)
	var x := UI.button("×", close)
	x.custom_minimum_size = Vector2(32, 32)
	x.tooltip_text = "Esc"
	x.add_theme_font_size_override("font_size", 17)
	x.add_theme_stylebox_override("normal", UI.surface(Color.TRANSPARENT, Color(UI.GOLD, 0.34), 3, 5))
	x.name = "Close"
	head.add_child(x)
	v.add_child(HSeparator.new())
	body = UI.vbox(8)
	v.add_child(body)


func set_closable(v: bool) -> void:
	closable = v
	var x := frame.find_child("Close", true, false)
	if x != null:
		(x as Control).visible = v


func _ready() -> void:
	UI.reveal(self)
	Sfx.play("menu_open")


func close() -> void:
	if is_queued_for_deletion():
		return
	Sfx.play("menu_close")
	closed.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_queued_for_deletion() and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if closable and not event.echo:
			close()


## Simple yes / no question.
static func confirm(parent: Node, title: String, message: String, yes_text: String, no_text: String, on_yes: Callable) -> Dialog:
	var d := Dialog.new(title, Vector2(380, 0))
	d.body.add_child(UI.text(message, 360, 15))
	var row := UI.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_END
	d.body.add_child(row)
	row.add_child(UI.button(no_text, d.close, 90))
	row.add_child(UI.button(yes_text, func() -> void:
		d.close()
		on_yes.call(), 90))
	parent.add_child(d)
	return d
