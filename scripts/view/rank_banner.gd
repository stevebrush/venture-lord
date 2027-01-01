extends PanelContainer
## Says for a few seconds, at the top of the screen, what the colony has become and how much there is that is new to build. It stops nothing, and
## clicks go through it. What is new has a red dot in the Build window.

const Palette := preload("res://scripts/view/palette.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const TOP := 84.0
const LASTS := 7.0  ## Seconds,
const FADES := 1.0  ## the last of them as it goes.

var _title := Widgets.title()
var _below := Widgets.label("")
var _left := 0.0
var is_held := false  ## While a window is up, it waits.


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", Widgets.box(Widgets.PARCHMENT, 2, 16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	for line: Label in [_title, _below]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(line)
	hide()


func say(title: String, below: String) -> void:
	_title.text = title
	_below.text = below
	_below.visible = below != ""
	_left = LASTS


func text() -> String:
	return "" if _left <= 0.0 else "%s\n%s" % [_title.text, _below.text]


func _process(seconds: float) -> void:
	visible = _left > 0.0 and not is_held
	if not visible:
		return
	_left -= seconds
	modulate.a = clampf(_left / FADES, 0.0, 1.0)
	reset_size()
	position = Vector2((get_viewport_rect().size.x - size.x) / 2.0, TOP)
