extends PanelContainer
## The whole map in the corner of the screen. Click or drag on it to look there.

signal place_chosen(world: Vector2)

const Art := preload("res://scripts/view/placeholder_art.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Iso := preload("res://scripts/view/iso.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const WIDTH := 224.0
const MARGIN := Vector2(-12, -50)  ## From the bottom right corner of the screen.
const REFRESH_SECONDS := 0.5
const TREE := Color(0.20, 0.31, 0.15)
const PERSON := Color(0.98, 0.95, 0.86)
const BUILT := Color(0.78, 0.36, 0.20)
const SITE := Color(0.95, 0.74, 0.30)
const VISITORS := Color(0.96, 0.55, 0.18)
const FISH := Color(0.66, 0.87, 0.93)
const VIEW := Color(1.0, 1.0, 1.0, 0.95)

var _iso: Iso
var _sim: Colony
var _picture: Image
var _texture: ImageTexture
var _canvas: Control
var _drawn_trees: Dictionary[Vector2i, bool] = {}
var _start := Vector2.ZERO  ## Where the picture's top left corner is in the world.
var _scale := 1.0  ## Screen units here for each one in the world.
var _view := Rect2()  ## The part of the world the player is looking at.
var _wait := 0.0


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


func show_map(sim: Colony, iso: Iso) -> void:
	_sim = sim
	_iso = iso
	var corners := iso.outline(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE))
	_start = Vector2(corners[3].x, corners[0].y)
	var size := Vector2(corners[1].x, corners[2].y) - _start
	_scale = WIDTH / size.x
	_canvas.custom_minimum_size = size * _scale

	_picture = Image.create_empty(WorldMap.SIZE * 4, WorldMap.SIZE * 2, false, Image.FORMAT_RGBA8)
	_picture.fill(Widgets.PARCHMENT_DARK.darkened(0.35))
	for cell in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE, WorldMap.SIZE)):
		_paint(cell)
	_texture = ImageTexture.create_from_image(_picture)


## `view` is the part of the world on the screen.
func refresh(view: Rect2, delta: float) -> void:
	_view = view
	_canvas.queue_redraw()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = REFRESH_SECONDS
	if _drawn_trees.size() == _sim.map.trees.size():
		return
	for cell: Vector2i in _drawn_trees.keys():
		if not _sim.map.trees.has(cell):
			_drawn_trees.erase(cell)
			_paint(cell)
	_texture.update(_picture)


## Each cell is a small diamond, so neighbors overlap and leave no gaps.
func _paint(cell: Vector2i) -> void:
	var color: Color = Art.GROUND[_sim.map.terrain_at(cell)]
	if _sim.map.trees.has(cell):
		color = TREE
		_drawn_trees[cell] = true
	var at := Vector2i((cell.x - cell.y + WorldMap.SIZE - 1) * 2, cell.x + cell.y)
	_picture.fill_rect(Rect2i(at, Vector2i(4, 2)), color)


func _to_canvas(world: Vector2) -> Vector2:
	return (world - _start) * _scale


func _draw_map() -> void:
	if _sim == null:
		return
	_canvas.draw_texture_rect(_texture, Rect2(Vector2.ZERO, _canvas.size), false)
	for cell in _sim.map.fish.keys().filter(func(spot: Vector2i) -> bool: return Fishing.knows_fish(_sim, spot)):
		_canvas.draw_circle(_to_canvas(_iso.to_world(cell)), 1.8, FISH)
	for settler in _sim.settlers:
		_dot(_iso.to_world(settler.pos), 1.2, PERSON)
	if _sim.neighbors.is_about():
		_dot(_iso.to_world(_sim.neighbors.pos), 4.2, VISITORS)
	for building in _sim.buildings:
		var middle := Vector2(building.rect().position) + Vector2(building.rect().size - Vector2i.ONE) * 0.5
		_dot(_iso.to_world(middle), 4.6, Widgets.INK)
		_dot(_iso.to_world(middle), 3.2, BUILT if building.done else SITE)
	_canvas.draw_rect(Rect2(_to_canvas(_view.position), _view.size * _scale), VIEW, false, 1.0)


func _dot(world: Vector2, size: float, color: Color) -> void:
	_canvas.draw_rect(Rect2(_to_canvas(world) - Vector2.ONE * size * 0.5, Vector2.ONE * size), color)


func _on_input(event: InputEvent) -> void:
	var pressed: bool = event is InputEventMouseButton and event.pressed
	pressed = pressed and event.button_index == MOUSE_BUTTON_LEFT
	var dragged: bool = event is InputEventMouseMotion
	dragged = dragged and event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
	if pressed or dragged:
		place_chosen.emit(event.position / _scale + _start)
