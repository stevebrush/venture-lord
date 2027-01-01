extends PanelContainer
## What there is to do before the next ship, at the top left of the map, the same as at the desk: see orders.gd. What is done has a
## line through it, and so does what it is too late for, in red. It is only there to be read, and clicks go through it.

const Colony := preload("res://scripts/sim/colony.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Story := preload("res://scripts/sim/story.gd")
const FloatWindow := preload("res://scripts/view/float_window.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

const PLACE := Vector2(FloatWindow.SIDE, FloatWindow.TOP + 12.0)  ## Just where the desk opens, which then hides it.
const WIDTH := 270.0
const GROUND := Color(0.0, 0.0, 0.0, 0.3)
const DONE := Color(1.0, 1.0, 1.0, 0.6)

var _list := VBoxContainer.new()
var _shown := []


func _init() -> void:
	position = PLACE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = GROUND
	box.set_corner_radius_all(4)
	box.set_content_margin_all(10)
	add_theme_stylebox_override("panel", box)
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.add_theme_constant_override("separation", 6)
	add_child(_list)
	hide()


func show_state(sim: Colony) -> void:
	var now := []
	if Story.is_told(sim):
		for order in Orders.current(sim):
			var note := Widgets.order_note(sim, order)
			now.append([Widgets.order_text(sim, order) + ("" if note == "" else ": " + note), Orders.is_met(sim, order) and not Orders.waits_for_ship(order), Orders.is_failed(sim, order)])
	visible = not now.is_empty()
	if now == _shown:
		return
	_shown = now
	Widgets.clear(_list)
	var heading := Widgets.title("Objectives")
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Widgets.tint(heading, Color.WHITE)
	_list.add_child(heading)
	for each: Array in now:
		if each[1]:
			_list.add_child(Widgets.struck(each[0], DONE, WIDTH))
			continue
		if each[2]:
			_list.add_child(Widgets.struck(each[0], Palette.BAD, WIDTH))
			continue
		var line := Widgets.paragraph(WIDTH)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.text = each[0]
		Widgets.tint(line, Color.WHITE)
		_list.add_child(line)
	reset_size()
