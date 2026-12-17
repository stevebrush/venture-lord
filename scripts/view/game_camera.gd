extends Camera2D
## Pans with WASD, the arrow keys or the screen edge, and zooms in steps.

const STEPS: Array[float] = [0.5, 0.75, 1.0, 1.5, 2.0, 3.0]
const PAN_SPEED := 750.0  ## Screen units per second.
const EDGE := 6.0
const TRACKPAD_PAN := 12.0
const PINCH_STEP := 1.2

var limits := Rect2()
var locked := false  ## Stays where it is, whatever the player does.
var _step := 3
var _pinch := 1.0


func _ready() -> void:
	zoom = Vector2.ONE * STEPS[_step]


func _process(delta: float) -> void:
	if locked:
		return
	var move := Vector2(
		_held(KEY_D, KEY_RIGHT) - _held(KEY_A, KEY_LEFT),
		_held(KEY_S, KEY_DOWN) - _held(KEY_W, KEY_UP)
	)
	if move == Vector2.ZERO:
		move = _edge_push()
	position += move.limit_length() * PAN_SPEED * delta / zoom.x
	if limits.has_area():
		position = position.clamp(limits.position, limits.end)


func _unhandled_input(event: InputEvent) -> void:
	# A list that has scrolled as far as it goes hands the wheel on. It must not
	# move the map behind it.
	if locked or get_viewport().gui_get_hovered_control() != null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			change_zoom(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			change_zoom(-1)
	elif event is InputEventPanGesture:  # Two-finger scroll on a trackpad.
		position += event.delta * TRACKPAD_PAN / zoom.x
	elif event is InputEventMagnifyGesture:
		# A pinch arrives as many tiny changes. Step once they add up.
		_pinch *= event.factor
		if _pinch > PINCH_STEP or _pinch < 1.0 / PINCH_STEP:
			change_zoom(1 if _pinch > 1.0 else -1)
			_pinch = 1.0


## Keeps whatever is under the mouse in the same place.
func change_zoom(by: int) -> void:
	var next := clampi(_step + by, 0, STEPS.size() - 1)
	if next == _step:
		return
	var from_middle := get_viewport().get_mouse_position() - get_viewport_rect().size * 0.5
	position += from_middle / STEPS[_step] - from_middle / STEPS[next]
	_step = next
	zoom = Vector2.ONE * STEPS[_step]


func _held(key: Key, other: Key) -> float:
	return float(Input.is_physical_key_pressed(key) or Input.is_physical_key_pressed(other))


func _edge_push() -> Vector2:
	var size := get_viewport_rect().size
	var mouse := get_viewport().get_mouse_position()
	if not get_window().has_focus() or not Rect2(Vector2.ZERO, size).has_point(mouse):
		return Vector2.ZERO
	return Vector2(
		float(mouse.x > size.x - EDGE) - float(mouse.x < EDGE),
		float(mouse.y > size.y - EDGE) - float(mouse.y < EDGE)
	)
