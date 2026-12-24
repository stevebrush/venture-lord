extends PanelContainer
## A window the player can drag about by its title, and close.

signal closed

const Widgets := preload("res://scripts/view/widgets.gd")

const TOP := 62.0  ## Room for the bars at the top and bottom of the screen.
const BOTTOM := 52.0
const SIDE := 12.0

## What goes under the title.
var body: VBoxContainer

var _title: Label
## Pinned by its top right corner, so it grows to the left. Otherwise by its top
## left one.
var _from_right: bool
## Where the player wants that corner, from the same corner of the screen.
var _corner: Vector2
var _grabbed := false
var _grab := Vector2.ZERO  ## From that corner to the mouse, while dragging.


func _init(from_right: bool, corner: Vector2) -> void:
	visible = false
	_from_right = from_right
	_corner = corner
	visibility_changed.connect(func() -> void:
		if visible:
			_turn_to_first_tab()
	)
	set_anchors_preset(Control.PRESET_TOP_RIGHT if from_right else Control.PRESET_TOP_LEFT)
	if from_right:
		grow_horizontal = Control.GROW_DIRECTION_BEGIN
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)

	var bar := HBoxContainer.new()
	bar.mouse_default_cursor_shape = Control.CURSOR_MOVE
	bar.gui_input.connect(_on_bar_input)
	body.add_child(bar)
	_title = Widgets.title()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_title)
	var close_button := Widgets.button("×")
	close_button.tooltip_text = "Close"
	close_button.pressed.connect(func() -> void: closed.emit())
	bar.add_child(close_button)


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


## Puts the window where the player left it, or as near as fits.
func stay_on_screen() -> void:
	var screen := get_viewport_rect().size
	var slack := maxf(0.0, screen.x - size.x - SIDE * 2.0)
	var at := _corner
	if _from_right:
		at.x = clampf(at.x, -SIDE - slack, -SIDE)
	else:
		at.x = clampf(at.x, SIDE, SIDE + slack)
	at.y = clampf(at.y, TOP, maxf(TOP, screen.y - BOTTOM - size.y))
	offset_left = at.x
	offset_right = at.x
	offset_top = at.y
	offset_bottom = at.y
