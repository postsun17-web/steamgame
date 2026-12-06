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


func _init(title: String, min_size: Vector2 = Vector2(420, 0), dim: bool = true) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP if dim else Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.06, 0.07, 0.62 if dim else 0.21)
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
	var mark := UI.icon_rect(UI.crest(), Vector2(34, 34))
	mark.name = "Crest"
	head.add_child(mark)
	title_label = UI.heading(title, 21)
	head.add_child(title_label)
	head.add_child(UI.spacer())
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
	Sfx.play("menu_close")
	closed.emit()
	queue_free()


func _unhandled_key_input(event: InputEvent) -> void:
	if closable and event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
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
