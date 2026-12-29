extends Control
## A row of small faces, one for each person, that show how they feel: from a grin to a scowl, or green if they are sick.
## They overlap as much as they must to fit, as in RollerCoaster Tycoon.

enum Look { GRIN, SMILE, PLAIN, FROWN, SCOWL, SICK }

const Pen := preload("res://scripts/view/pen.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const SIZE := 22.0
const STEP := 17.0
const SKIN := Color(0.87, 0.67, 0.50)
const GREEN := Color(0.62, 0.72, 0.42)
const DARK := Color(0.20, 0.14, 0.11)

static var _pictures: Dictionary[Look, Texture2D] = {}

var _looks: Array[Look] = []


func _init() -> void:
	custom_minimum_size.y = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_looks(looks: Array[Look]) -> void:
	if looks != _looks:
		_looks = looks
		queue_redraw()


func _draw() -> void:
	var step := minf(STEP, (size.x - SIZE) / maxf(1.0, _looks.size() - 1.0))
	for i in _looks.size():
		draw_texture_rect(picture(_looks[i]), Rect2(Vector2(i * step, 0), Vector2.ONE * SIZE), false)


static func look(settler: Settler) -> Look:
	if settler.sick > 0:
		return Look.SICK
	if settler.morale >= 75:
		return Look.GRIN
	if settler.morale >= 55:
		return Look.SMILE
	if settler.morale >= 40:
		return Look.PLAIN
	return Look.FROWN if settler.morale >= 25 else Look.SCOWL


static func picture(which: Look) -> Texture2D:
	if not _pictures.has(which):
		_pictures[which] = _draw_one(which)
	return _pictures[which]


static func _draw_one(which: Look) -> Texture2D:
	var pen := Pen.new(Vector2i(20, 20), Vector2(10, 10))
	var skin := GREEN if which == Look.SICK else SKIN
	pen.ellipse(Vector2(0, 1), Vector2(7.6, 8.4), skin.darkened(0.55))
	pen.ellipse(Vector2(0, 1), Vector2(6.8, 7.6), skin)
	pen.poly([Vector2(-6.6, -2.6), Vector2(-5.4, -7.6), Vector2(0, -9.4), Vector2(5.4, -7.6), Vector2(6.6, -2.6), Vector2(0, -4.6)], DARK)
	for side: float in [-1.0, 1.0]:
		pen.ellipse(Vector2(side * 2.7, -0.4), Vector2(0.95, 1.25), DARK)
		if which == Look.SCOWL:
			pen.line(Vector2(side * 4.6, -3.4), Vector2(side * 1.2, -1.8), 1.1, DARK)
	match which:
		Look.GRIN:
			pen.poly([Vector2(-4.0, 2.8), Vector2(4.0, 2.8), Vector2(2.2, 6.2), Vector2(-2.2, 6.2)], DARK)
			pen.poly([Vector2(-3.2, 3.3), Vector2(3.2, 3.3), Vector2(2.6, 4.5), Vector2(-2.6, 4.5)], Color.WHITE)
		Look.SMILE:
			_mouth(pen, 3.6, 5.2)
		Look.PLAIN:
			_mouth(pen, 4.4, 4.4)
		_:
			_mouth(pen, 5.6, 3.9)
	return pen.finish()["texture"]


## From the height of its corners to that of its middle.
static func _mouth(pen: Pen, corners: float, middle: float) -> void:
	pen.line(Vector2(-3.2, corners), Vector2(-1.2, middle), 1.2, DARK)
	pen.line(Vector2(-1.2, middle), Vector2(1.2, middle), 1.2, DARK)
	pen.line(Vector2(1.2, middle), Vector2(3.2, corners), 1.2, DARK)
