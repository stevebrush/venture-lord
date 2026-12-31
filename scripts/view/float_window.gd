extends PanelContainer
## A window the player can drag about by its title, and close. It is always just as tall as what is in it: give nothing in it a height to fill,
## and have lists that could be long scroll with fit(). While the player only looks on it grows if it must but never shrinks, so that it doesn't
## jump about as what it says changes: see _hold().

signal closed

const Widgets := preload("res://scripts/view/widgets.gd")

const TOP := 62.0  ## Room for the bars at the top and bottom of the screen.
const BOTTOM := 52.0
const SIDE := 12.0
const HEADER_SIZE := 12
const SETTLES := 4  ## Frames that something has to be as tall, before the window is held to it: text that wraps takes a while to find its width.

## The small map and the buttons for the clock over it, which windows that the player hasn't moved keep clear of.
static var corner := Rect2()

## What goes under the title.
var body: VBoxContainer

var _title: Label
## Pinned by its top right corner, so it grows to the left. Otherwise by its top
## left one.
var _from_right: bool
## Where the player wants that corner, from the same corner of the screen.
var _corner: Vector2
var _first_corner: Vector2
var _is_aside := false  ## Moved over to the left, so as not to cover the small map. It stays there until it is closed.
var _grabbed := false
var _held := 0.0  ## How tall what is in it has been since the player last did something in it.
var _lately: Array[float] = []
var shown_page := ""  ## What it is about, in windows that can turn to something else by themselves.
var _fitted: Array[Array] = []  ## See fit().
var _grab := Vector2.ZERO  ## From that corner to the mouse, while dragging.


func _init(from_right: bool, at: Vector2) -> void:
	visible = false
	_from_right = from_right
	_corner = at
	_first_corner = at
	visibility_changed.connect(func() -> void:
		_is_aside = false
		let_go()
		if visible:
			_turn_to_first_tab()
	)
	set_anchors_preset(Control.PRESET_TOP_RIGHT if from_right else Control.PRESET_TOP_LEFT)
	if from_right:
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var frame := Widgets.box(Widgets.PARCHMENT, 2, 2)
	frame.set_content_margin_all(2)
	add_theme_stylebox_override("panel", frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)

	var bar := PanelContainer.new()
	var dark := Widgets.box(Widgets.HEADER, 0, 0)
	dark.set_corner_radius_all(0)
	dark.content_margin_left = Widgets.WINDOW_SIDE
	dark.content_margin_right = 4
	dark.content_margin_top = 0
	dark.content_margin_bottom = 0
	bar.add_theme_stylebox_override("panel", dark)
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_on_bar_input)
	column.add_child(bar)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(line)
	_title = Widgets.title()
	_title.add_theme_font_size_override("font_size", HEADER_SIZE)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_color_override("font_color", Color.WHITE)
	line.add_child(_title)
	var close_button := Widgets.button("×")
	close_button.theme_type_variation = "CloseButton"
	close_button.add_theme_font_size_override("font_size", 13)
	close_button.tooltip_text = "Close"
	close_button.pressed.connect(func() -> void: closed.emit())
	line.add_child(close_button)

	var room := MarginContainer.new()
	for side: String in ["left", "right"]:
		room.add_theme_constant_override("margin_" + side, int(Widgets.WINDOW_SIDE))
	for side: String in ["top", "bottom"]:
		room.add_theme_constant_override("margin_" + side, int(Widgets.WINDOW_TOP))
	column.add_child(room)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	room.add_child(body)


## Every window with tabs opens on the first, whatever was last looked at.
func _turn_to_first_tab() -> void:
	pass


func _on_bar_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_grabbed = event.pressed
		_corner = Vector2(offset_right if _from_right else offset_left, offset_top)
		_grab = event.global_position - _corner
	elif event is InputEventMouseMotion and _grabbed:
		_corner = event.global_position - _grab
		stay_on_screen()


## Has something that scrolls be as tall as the list in it, but no taller than `most` or than there is room for on the screen.
func fit(scroll: ScrollContainer, list: Control, most: float) -> void:
	_fitted.append([scroll, list, most])


## Has it be as tall as what is in it again.
func let_go() -> void:
	_held = 0.0
	_lately.clear()
	if body != null:
		body.custom_minimum_size.y = 0.0


## Any click in it may turn to another page, or bring something up.
func _input(event: InputEvent) -> void:
	if visible and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and get_global_rect().has_point(event.position):
		let_go()


func _hold() -> void:
	_lately.append(body.get_minimum_size().y)
	if _lately.size() > SETTLES:
		_lately.pop_front()
	if _lately.size() == SETTLES:
		_held = maxf(_held, _lately.min())
	body.custom_minimum_size.y = _held


## Puts the window where the player left it, or as near as fits, and makes it as tall as what is in it.
func stay_on_screen() -> void:
	var screen := get_viewport_rect().size
	var blank := maxf(0.0, body.custom_minimum_size.y - body.get_minimum_size().y)
	for each in _fitted:
		var scroll: ScrollContainer = each[0]
		if scroll.is_visible_in_tree():
			var room := screen.y - TOP - BOTTOM - (get_combined_minimum_size().y - blank - scroll.get_combined_minimum_size().y)
			scroll.custom_minimum_size.y = maxf(0.0, minf(each[1].get_combined_minimum_size().y, minf(each[2], room)))
	_hold()
	var slack := maxf(0.0, screen.x - size.x - SIDE * 2.0)
	var at := _corner
	if _from_right and _corner == _first_corner and corner.has_area():
		_is_aside = _is_aside or at.y + size.y > corner.position.y
		if _is_aside:
			at.x = corner.position.x - SIDE - screen.x
	if _from_right:
		at.x = clampf(at.x, -SIDE - slack, -SIDE)
	else:
		at.x = clampf(at.x, SIDE, SIDE + slack)
	at.y = clampf(at.y, TOP, maxf(TOP, screen.y - BOTTOM - size.y))
	offset_left = at.x
	offset_right = at.x
	offset_top = at.y
	offset_bottom = at.y
