extends CanvasLayer
## Thin bars over buildings, drawn on the screen. The blue one is how far along the work is, on one that is being built, built anew
## or fixed, and otherwise what state it is in. The gold one under it is for whatever is being added to it, such as carts.
## Neither shows when there is nothing to tell.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")

const NONE := -1.0
const WIDE := 44.0  ## Points.
const HIGH := 5.0
const THIN := 3.0
const UNDER_SIGN := 19.0  ## How far below where a sign would hang.
const AS_NEW := 90  ## Percent. In a better state than this, a bar would only be clutter.
const BLUE := Color(0.27, 0.56, 0.86)
const GOLD := Color(0.93, 0.72, 0.22)
const EMPTY := Color(0.10, 0.08, 0.06, 0.72)

var shown: Array[Dictionary] = []  ## Each with "at", "blue" and "gold", from 0 to 1 or NONE.
var _paper := Node2D.new()


func _init() -> void:
	add_child(_paper)
	_paper.draw.connect(_draw_all)


func show_state(sim: Colony, camera: Camera3D, over: Callable) -> void:
	shown.clear()
	var area := get_viewport().get_visible_rect().grow(WIDE)
	for building in sim.buildings:
		var parts := parts_of(sim, building)
		if parts.x == NONE:
			continue
		var at := camera.unproject_position(over.call(building)) + Vector2(0, UNDER_SIGN)
		if area.has_point(at):
			shown.append({"at": at.round(), "blue": parts.x, "gold": parts.y, "id": building.id})
	_paper.queue_redraw()


## How full the blue and the gold one are. If there is any gold, both show.
static func parts_of(sim: Colony, building: Building) -> Vector2:
	var gold := _added(building)
	var blue := 1.0
	if building.dismantling or building.is_ruin():
		return Vector2(NONE, NONE)
	if not building.done:
		blue = building.progress()
	elif building.renewing or building.broken:
		blue = building.renewed / float(Repairs.FULL)
	elif sim.picks_work and Repairs.wears(building):
		blue = Repairs.condition(building) / 100.0
		if gold == NONE and blue * 100.0 >= AS_NEW:
			return Vector2(NONE, NONE)
	elif gold == NONE:
		return Vector2(NONE, NONE)
	return Vector2(blue, gold)


## What is being added to it, and how far along that is.
static func _added(building: Building) -> float:
	var whole := 0
	if building.carting:
		whole = Carts.TICKS
	elif building.upgrading:
		whole = Kitchens.UPGRADE_TICKS
	elif building.boarding:
		whole = B.WALL_TICKS
	elif building.fitting:
		whole = Fittings.TICKS[building.kind]
	return clampf(building.making / float(whole), 0.0, 1.0) if whole > 0 else NONE


func _draw_all() -> void:
	for each in shown:
		var corner: Vector2 = each["at"] - Vector2(WIDE / 2.0, 0)
		_bar(corner, HIGH, each["blue"], BLUE)
		if each["gold"] != NONE:
			_bar(corner + Vector2(0, HIGH + 3.0), THIN, each["gold"], GOLD)


func _bar(corner: Vector2, high: float, part: float, color: Color) -> void:
	_paper.draw_rect(Rect2(corner - Vector2.ONE, Vector2(WIDE + 2.0, high + 2.0)), EMPTY)
	_paper.draw_rect(Rect2(corner, Vector2(WIDE * clampf(part, 0.0, 1.0), high)), color)
