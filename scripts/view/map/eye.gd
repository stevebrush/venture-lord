extends Camera3D
## The camera. It looks down at a fixed angle from one of four sides, pans with
## WASD, the arrow keys or the screen edge, and zooms in steps.

const LandView := preload("res://scripts/view/map/land_view.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SIZES: Array[float] = [44.0, 32.0, 24.0, 18.0, 13.0, 9.0, 6.5, 4.5]  ## Tiles from top to bottom of the screen.
const START := 3  ## Which of those a game opens at.
const PITCH := 30.0  ## Degrees down from level. At 30 a tile is twice as wide as it is high.
const FAR_OFF := 80.0
const PAN_SPEED := 0.95  ## Screens a second.
const TURN_TIME := 0.40
const ZOOM_TIME := 0.12
const VISIT_TIME := 0.9
const EDGE := 6.0
const TRACKPAD_PAN := 0.022
const PINCH_STEP := 1.2
const SHAKES := 0.0045  ## How far shake() moves it, in screens,
const SHAKES_FOR := 0.28  ## and the seconds until it is still.

var focus := Vector3.ZERO  ## What is in the middle of the screen.
var edge_pans := true
var locked := false  ## Stays where it is, whatever the player does.

var _land: LandView
var _zoom := START
var _side := 0  ## Quarter turns, counted on past four so that it turns the short way.
var _yaw := 45.0
var _pinch := 1.0
var _shaking := 0.0  ## Seconds left of it.
var _left := {}  ## Where it was looking before visit().


func setup(land: LandView) -> void:
	_land = land
	projection = PROJECTION_ORTHOGONAL
	size = SIZES[_zoom]
	_settle()


func _process(delta: float) -> void:
	_shaking = maxf(0.0, _shaking - delta)
	if locked:
		_settle()
		return
	var move := Vector2(
		_held(KEY_D, KEY_RIGHT) - _held(KEY_A, KEY_LEFT), _held(KEY_S, KEY_DOWN) - _held(KEY_W, KEY_UP)
	)
	if move == Vector2.ZERO and edge_pans:
		move = _edge_push()
	if move != Vector2.ZERO:
		pan(move.limit_length() * PAN_SPEED * delta * size)
	_settle()


func _unhandled_input(event: InputEvent) -> void:
	if locked:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q:
			turn(-1)
		elif event.keycode == KEY_E:
			turn(1)
	# A list that has scrolled as far as it goes hands the wheel on. It must not
	# move the map behind it.
	if get_viewport().gui_get_hovered_control() != null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			change_zoom(1, event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			change_zoom(-1, event.position)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		pan(-event.relative * size / get_viewport().get_visible_rect().size.y)
	elif event is InputEventPanGesture:
		pan(event.delta * TRACKPAD_PAN * size)
	elif event is InputEventMagnifyGesture:
		_pinch *= event.factor
		if _pinch > PINCH_STEP or _pinch < 1.0 / PINCH_STEP:
			change_zoom(1 if _pinch > 1.0 else -1, get_viewport().get_mouse_position())
			_pinch = 1.0


## Moves the view by so many tiles' width of screen, right and down.
func pan(by: Vector2) -> void:
	var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(_yaw))
	var down := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(_yaw))
	focus += right * by.x + down * by.y / sin(deg_to_rad(PITCH))
	_keep_on_map()


## Turns the map a quarter, about whatever is in the middle of the screen.
func turn(by: int) -> void:
	var middle: Variant = _land.under(position, -basis.z)
	if middle != null:
		focus = middle  # Straight ahead, so nothing moves yet.
	_side += by
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(self, "_yaw", 45.0 + 90.0 * _side, TURN_TIME)


## Turned so many quarters from the start, at once.
func face(side: int) -> void:
	_side = side
	_yaw = 45.0 + 90.0 * side
	_settle()


## Whether it can go any closer, for 1, or farther off, for -1.
func can_zoom(by: int) -> bool:
	return not locked and _zoom + by >= 0 and _zoom + by < SIZES.size()


## Keeps whatever is at `about` on the screen in the same place.
func change_zoom(by: int, about: Vector2) -> void:
	var next := clampi(_zoom + by, 0, SIZES.size() - 1)
	if next == _zoom:
		return
	var screen := get_viewport().get_visible_rect().size
	var aside := (about - screen / 2.0) / screen.y * (SIZES[_zoom] - SIZES[next])
	_zoom = next
	var goal := focus + basis.x * aside.x - basis.y * aside.y
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "size", SIZES[next], ZOOM_TIME)
	tween.tween_property(self, "focus", goal, ZOOM_TIME)


## Puts a place on the map in the middle of the screen, or `aside` of it by so many
## points across the screen.
func look_at_place(at: Vector2, aside := 0.0) -> void:
	focus = _land.place(at) - basis.x * aside * size / get_viewport().get_visible_rect().size.y
	_settle()


## Glides to a place to show it to the player, `aside` of the middle by so many points.
## leave() goes back.
func visit(at: Vector2, zoom_step: int, aside := 0.0) -> void:
	_left = {"focus": focus, "zoom": _zoom}
	_zoom = zoom_step
	_glide(_land.place(at) - basis.x * aside * SIZES[zoom_step] / get_viewport().get_visible_rect().size.y)


## Glides somewhere for good, with nothing to go back to.
func glide_to(at: Vector2, zoom_step: int, aside := 0.0) -> void:
	_left = {}
	_zoom = zoom_step
	_glide(_land.place(at) - basis.x * aside * SIZES[zoom_step] / get_viewport().get_visible_rect().size.y)


func leave() -> void:
	if _left.is_empty():
		return
	_zoom = _left["zoom"]
	_glide(_left["focus"])
	_left = {}


func _glide(to: Vector3) -> void:
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "size", SIZES[_zoom], VISIT_TIME)
	tween.tween_property(self, "focus", to, VISIT_TIME)


## Where the middle of the screen would be if there were no hills.
func at_sea_level() -> Vector2:
	var level := focus + basis.z * (-focus.y / basis.z.y)
	return Vector2(level.x, level.z)


## The way along the ground from whatever is on the screen towards the camera.
func toward() -> Vector2:
	return Vector2(basis.z.x, basis.z.z).normalized()


## How far round it has turned, in radians.
func turned() -> float:
	return deg_to_rad(_yaw)


## A small jolt, as when something is driven into the ground.
func shake() -> void:
	_shaking = SHAKES_FOR


func is_turning() -> bool:
	return absf(_yaw - 45.0 - 90.0 * _side) > 0.01


## For taking pictures: goes there at once.
func look(at: Vector3, zoom_step: int, side: int) -> void:
	focus = at
	_zoom = zoom_step
	_side = side
	size = SIZES[zoom_step]
	_yaw = 45.0 + 90.0 * side
	_settle()


func _settle() -> void:
	basis = Basis.from_euler(Vector3(deg_to_rad(-PITCH), deg_to_rad(_yaw), 0.0))
	position = focus + basis.z * FAR_OFF
	if _shaking > 0.0:
		var much := size * SHAKES * pow(_shaking / SHAKES_FOR, 2.0)
		position += (basis.y * cos(_shaking * 95.0) + basis.x * sin(_shaking * 70.0) * 0.6) * much
	# Only as deep as what is on the screen, since shadows are spread over all of it.
	var deep := size * 0.9 + 9.0
	near = maxf(0.5, FAR_OFF - deep)
	far = FAR_OFF + deep


func _keep_on_map() -> void:
	# Slide along the line of sight to sea level first, so hills don't matter.
	var along := -basis.z
	focus += along * (-focus.y / along.y)
	focus.x = clampf(focus.x, 0.0, WorldMap.SIZE)
	focus.z = clampf(focus.z, 0.0, WorldMap.SIZE)


func _held(key: Key, other: Key) -> float:
	return float(Input.is_physical_key_pressed(key) or Input.is_physical_key_pressed(other))


func _edge_push() -> Vector2:
	var screen := get_viewport().get_visible_rect().size
	var mouse := get_viewport().get_mouse_position()
	if not get_window().has_focus() or not Rect2(Vector2.ZERO, screen).has_point(mouse):
		return Vector2.ZERO
	return Vector2(
		float(mouse.x > screen.x - EDGE) - float(mouse.x < EDGE), float(mouse.y > screen.y - EDGE) - float(mouse.y < EDGE)
	)
