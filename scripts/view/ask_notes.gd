extends VBoxContainer
## Under the buttons of a building's window: the same signs that hang over it on the map, each with what is wrong beside it.

const Asks := preload("res://scripts/view/asks.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const SIDE := 32.0  ## Of a sign, as large as on the map.
const GAP := 12

var _width: float
var _lines: Array[HBoxContainer] = []


func _init(width: float) -> void:
	_width = width
	add_theme_constant_override("separation", 6)
	hide()


func show_state(sim: Colony, building: Building) -> void:
	var notes := Asks.notes(sim, building)
	visible = not notes.is_empty()
	while _lines.size() < notes.size():
		_add_line()
	for i in _lines.size():
		_lines[i].visible = i < notes.size()
		if not _lines[i].visible:
			continue
		var kind: Signs.Kind = notes[i]["sign"]
		(_lines[i].get_child(0) as TextureRect).texture = Signs.of(kind)["texture"]
		var text: Label = _lines[i].get_child(1)
		text.text = notes[i]["text"]
		Widgets.tint(text, Widgets.AMBER if kind in Signs.WASTEFUL else Widgets.WAX)


## What it says now, a line for each sign.
func says() -> Array:
	return _lines.filter(func(line: Control) -> bool: return line.visible).map(func(line: Control) -> String: return line.get_child(1).text) if visible else []


func _add_line() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", GAP)
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2.ONE * SIDE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(picture)
	var text := Widgets.paragraph(_width - SIDE - GAP)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(text)
	add_child(line)
	_lines.append(line)
