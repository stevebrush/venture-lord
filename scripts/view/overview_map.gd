extends PanelContainer
## The whole map in the corner of the screen, turned the same way as the view of it, with buttons in its own corners. Click or drag on it
## to look there. What is on fire, broken or under attack shows in red.

signal place_chosen(cell: Vector2)
signal turned(by: int)  ## Quarter turns clockwise.
signal zoomed(by: int)

const Colony := preload("res://scripts/sim/colony.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const NeedToggles := preload("res://scripts/view/need_toggles.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const WIDTH := 280.0
const BUTTON := 26.0
const WOOD := Color(0.30, 0.21, 0.13)  ## Round the map.
const TROUBLE := Palette.BAD
const BLINKS := 1.6  ## Times a second, for a fight.
const N_SIZE := 14
const MARGIN := Vector2(-12, -50)  ## From the bottom right corner of the screen.
const REFRESH_SECONDS := 0.5
const TREE := Color(0.20, 0.31, 0.15)
const PERSON := Color(0.98, 0.95, 0.86)
const BUILT := Color(0.80, 0.68, 0.44)  ## As thatch.
const SITE := Palette.NEWS
const VISITORS := Palette.NEWS
const FISH := Palette.GOOD
const HOUSE := Color(0.42, 0.31, 0.17)
const SPRING := Palette.GOOD  ## Round, as the green hollows are, and dark earth square.
const EARTH := Palette.GOOD
const SMOKE := Color(0.86, 0.87, 0.88)
const SMOKE_TALL := 13.0
const NORTH := 0.545  ## How far from the middle its letter goes, as a part of the map,
const NORTH_CORNER := 0.44  ## and if it is at a corner, where there is no room outside.
const VIEW := Color(1.0, 1.0, 1.0, 0.95)

const GROUND := {
	WorldMap.Terrain.DEEP: Color(0.15, 0.29, 0.37), WorldMap.Terrain.SHALLOW: Color(0.25, 0.43, 0.47),
	WorldMap.Terrain.FORD: Color(0.45, 0.60, 0.60), WorldMap.Terrain.SAND: Color(0.77, 0.68, 0.48), WorldMap.Terrain.GRASS: Color(0.37, 0.48, 0.23),
	WorldMap.Terrain.MARSH: Color(0.33, 0.37, 0.24),
}
const LIGHTER := 0.035  ## For each step up.
const UNKNOWN := Color(0.12, 0.115, 0.11)  ## As dark as the mist.
const BLUFF := Color(0.55, 0.45, 0.32)

var needs := NeedToggles.new()
var _zoom_buttons: Dictionary[int, Button] = {}  ## By which way each goes.
var _sim: Colony
var _picture: Image
var _texture: ImageTexture
var _canvas: Control
var _drawn_trees: Dictionary[Vector2i, bool] = {}
var _drawn_explored := PackedByteArray()  ## What had been seen when it was last painted.
var _drawn_count := 0
var _scale := 1.0  ## Screen units here for each cell across the map.
var _yaw := deg_to_rad(45.0)  ## How far round the view has turned.
var _view := Rect2()  ## The part of the map the player is looking at, on the canvas.
var _wait := 0.0
var _far_smoke: Array[Vector2i] = []  ## Where the towns past the edge of the map lie. See Exploring.


func _init() -> void:
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = MARGIN.x
	offset_right = MARGIN.x
	offset_top = MARGIN.y
	offset_bottom = MARGIN.y
	_canvas = Control.new()
	_canvas.clip_contents = true
	_canvas.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_on_input)
	add_child(_canvas)
	add_child(needs)
	var corners := Control.new()
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corners)
	for each: Array in [
		["↺", "Turn the map (E)", 0, 1, turned, 1], ["↻", "Turn the map (Q)", 0, 0, turned, -1],
		["−", "Farther off", 1, 1, zoomed, -1], ["+", "Closer", 1, 0, zoomed, 1],
	]:
		var button := Widgets.round_button(each[0], BUTTON)
		button.tooltip_text = each[1]
		button.pressed.connect(func() -> void: each[4].emit(each[5]))
		corners.add_child(button)
		Widgets.pin(button, Vector2(1, each[2]), Vector2(-BUTTON - each[3] * (BUTTON + 5.0), -each[2] * BUTTON), Vector2.ONE * BUTTON)
		if each[2] == 1:
			_zoom_buttons[each[5]] = button


func show_zoom(can_go_in: bool, can_go_out: bool) -> void:
	_zoom_buttons[1].disabled = not can_go_in
	_zoom_buttons[-1].disabled = not can_go_out


func show_map(sim: Colony) -> void:
	_sim = sim
	_far_smoke.clear()
	_scale = WIDTH / (WorldMap.SIZE * sqrt(2.0))
	_canvas.custom_minimum_size = Vector2(WIDTH, WIDTH / 2.0)
	_picture = Image.create_empty(WorldMap.SIZE, WorldMap.SIZE, false, Image.FORMAT_RGBA8)
	_drawn_trees.clear()
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		_paint(cell)
	_drawn_explored = sim.map.explored.duplicate()
	_drawn_count = sim.map.explored_count
	_texture = ImageTexture.create_from_image(_picture)


func refresh(eye: Eye, delta: float) -> void:
	_yaw = eye.turned()
	var middle := _to_canvas(eye.at_sea_level())
	var screen := get_viewport().get_visible_rect().size
	var size := Vector2(eye.size * screen.x / screen.y, eye.size) * _scale
	_view = Rect2(middle - size / 2.0, size)
	_canvas.queue_redraw()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH_SECONDS
	if _drawn_trees.size() == _sim.map.trees.size() and _drawn_count == _sim.map.explored_count:
		return
	if _drawn_count != _sim.map.explored_count:
		_drawn_count = _sim.map.explored_count
		for i in _drawn_explored.size():
			if _drawn_explored[i] != _sim.map.explored[i]:
				_paint(Vector2i(i % WorldMap.SIZE, i / WorldMap.SIZE))
		_drawn_explored = _sim.map.explored.duplicate()
	for cell: Vector2i in _drawn_trees.keys():
		if not _sim.map.trees.has(cell):
			_drawn_trees.erase(cell)
			_paint(cell)
	_texture.update(_picture)


func _paint(cell: Vector2i) -> void:
	var color: Color = GROUND[_sim.map.terrain_at(cell)]
	if _sim.map.trees.has(cell):
		color = TREE
		_drawn_trees[cell] = true
	if not _sim.map.is_explored(cell):
		_picture.set_pixelv(cell, UNKNOWN)
		return
	if _sim.map.trees.has(cell):
		pass
	elif _sim.map.slope_at(cell) >= 3:
		color = BLUFF
	_picture.set_pixelv(cell, color.lightened(_sim.map.step_at(cell) * LIGHTER))


## From cells to the canvas: turned like the view, and seen from the same angle.
func _turning() -> Transform2D:
	var across := Vector2(cos(_yaw), sin(_yaw) * 0.5) * _scale
	var down := Vector2(-sin(_yaw), cos(_yaw) * 0.5) * _scale
	var middle := Vector2.ONE * (WorldMap.SIZE - 1) / 2.0
	return Transform2D(across, down, _canvas.size / 2.0 - across * middle.x - down * middle.y)


func _to_canvas(cell: Vector2) -> Vector2:
	return _turning() * cell


func _draw_map() -> void:
	if _sim == null:
		return
	_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.size), WOOD)
	_canvas.draw_set_transform_matrix(_turning())
	_canvas.draw_texture(_texture, Vector2(-0.5, -0.5))
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	var edge := PackedVector2Array()
	for corner: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1), Vector2.ZERO]:
		edge.append(_to_canvas(corner * WorldMap.SIZE - Vector2.ONE * 0.5))
	_canvas.draw_polyline(edge, Widgets.PARCHMENT_DARK, 1.5, true)
	for cell in _sim.map.fish.keys().filter(func(spot: Vector2i) -> bool: return Fishing.knows_fish(_sim, spot)):
		_canvas.draw_circle(_to_canvas(cell), 1.8, FISH)
	for house in _sim.map.houses:
		if _sim.map.is_explored(house.position):
			_dot(Vector2(house.get_center()), 3.0, HOUSE)
	if _sim.map.is_explored(_sim.map.spring):
		_round_dot(_sim.map.spring)
	for spot in _sim.map.told:
		if _sim.map.greens.has(spot):
			_round_dot(spot)
			continue
		_dot(spot, 5.4, Widgets.INK)
		_dot(spot, 3.8, EARTH)
	if _far_smoke.is_empty() and Exploring.knows_far_towns(_sim):
		_far_smoke = Exploring.far_smoke(_sim)
	for town: Vector2i in [_sim.map.town] + _far_smoke:
		var foot := _to_canvas(town)
		foot.y = maxf(foot.y, SMOKE_TALL)  # Not over the top.
		for i in 3:  # The smoke can be seen from anywhere.
			_canvas.draw_circle(foot - Vector2(-1.5 * i, 2.0 + 3.5 * i), 1.4 + 0.9 * i, Color(SMOKE, 0.75 - 0.2 * i))
	for settler in _sim.settlers:
		_dot(settler.pos, 1.2, PERSON)
	if _sim.neighbors.is_about() and Sight.can_see(_sim, Vector2i(_sim.neighbors.pos.round())):
		_dot(_sim.neighbors.pos, 4.2, VISITORS)
	for building in _sim.buildings:
		var middle := Vector2(building.rect().position) + Vector2(building.rect().size - Vector2i.ONE) * 0.5
		_dot(middle, 4.6, Widgets.INK)
		_dot(middle, 3.2, BUILT if building.done else SITE)
	for building in _sim.buildings:  # Over all the others.
		if building.broken or building.is_ruin() or Fire.is_alight(_sim, building):
			_dot(Vector2(building.rect().get_center()), 7.6, Widgets.PARCHMENT)
			_dot(Vector2(building.rect().get_center()), 5.6, TROUBLE)
	if _sim.war.battle != null and not _sim.war.battle.is_creeping:
		var beat := fmod(Time.get_ticks_msec() / 1000.0 * BLINKS, 1.0)
		var at := _to_canvas(Vector2(_sim.war.battle.place))
		_canvas.draw_circle(at, 3.5, TROUBLE)
		_canvas.draw_arc(at, 4.0 + 9.0 * beat, 0.0, TAU, 24, Color(TROUBLE, 1.0 - beat), 2.0, true)
	_canvas.draw_rect(_view, VIEW, false, 1.0)
	var font := get_theme_default_font()
	var middle := _to_canvas((Vector2.ONE * 0.5 + Vector2(_sim.map.north()) * (NORTH if _sim.map.north().x == 0 else NORTH_CORNER)) * WorldMap.SIZE)
	var letter := font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, N_SIZE)
	_canvas.draw_string(font, middle + Vector2(-letter.x, letter.y * 0.6) / 2.0, "N", HORIZONTAL_ALIGNMENT_LEFT, -1, N_SIZE, Widgets.PARCHMENT)


func _round_dot(cell: Vector2) -> void:
	_canvas.draw_circle(_to_canvas(cell), 3.2, Widgets.INK)
	_canvas.draw_circle(_to_canvas(cell), 2.2, SPRING)


func _dot(cell: Vector2, size: float, color: Color) -> void:
	_canvas.draw_rect(Rect2(_to_canvas(cell) - Vector2.ONE * size * 0.5, Vector2.ONE * size), color)


func _on_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.pressed
	pressed = pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion
	dragged = dragged and event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
	if pressed or dragged:
		place_chosen.emit(_turning().affine_inverse() * event.position)
