extends CanvasLayer
## Thin bars over buildings, drawn on the screen, while there is work being done on them. The thick one is how far along it is, on one
## that is being built, built anew or fixed. The thin one is for whatever is being added to it, such as carts.
## None says what state a building is in: that shows on the building itself.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")

const NONE := -1.0
const WIDE := 44.0  ## Points.
const HIGH := 5.0
const THIN := 3.0
const UNDER_SIGN := 19.0  ## How far below where a sign would hang.
const EMPTY := Color(0.10, 0.08, 0.06, 0.72)

var shown: Array[Dictionary] = []  ## Each with "at", "built" and "added", from 0 to 1 or NONE.
var _paper := Node2D.new()


func _init() -> void:
	add_child(_paper)
	_paper.draw.connect(_draw_all)


func show_state(sim: Colony, camera: Camera3D, over: Callable) -> void:
	shown.clear()
	var area := get_viewport().get_visible_rect().grow(WIDE)
	for building in sim.buildings:
		var parts := parts_of(building)
		if parts == Vector2(NONE, NONE):
			continue
		var at := camera.unproject_position(over.call(building)) + Vector2(0, UNDER_SIGN)
		if area.has_point(at):
			shown.append({"at": at.round(), "built": parts.x, "added": parts.y, "id": building.id})
	_paper.queue_redraw()


## How full the thick and the thin one are.
static func parts_of(building: Building) -> Vector2:
	var added := _added(building)
	var built := NONE
	if building.dismantling or building.is_ruin():
		return Vector2(NONE, NONE)
	if not building.done:
		built = building.progress()
	elif building.renewing or building.broken and building.renewed > 0:
		built = building.renewed / float(Repairs.FULL)
	return Vector2(built, added)


## What is being added to it, and how far along that is.
static func _added(building: Building) -> float:
	var whole := 0
	if building.carting:
		whole = Carts.TICKS
	elif building.staking:
		whole = Weirs.TICKS
	elif building.upgrading:
		whole = Upgrades.work(building)
	elif building.boarding:
		whole = Clapboard.TICKS[building.kind]
	elif building.fitting:
		whole = Fittings.TICKS[building.kind]
	return clampf(building.making / float(whole), 0.0, 1.0) if whole > 0 else NONE


func _draw_all() -> void:
	for each in shown:
		var corner: Vector2 = each["at"] - Vector2(WIDE / 2.0, 0)
		if each["built"] != NONE:
			_bar(corner, HIGH, each["built"], Palette.NEWS)
		if each["added"] != NONE:
			_bar(corner + Vector2(0, HIGH + 3.0), THIN, each["added"], Palette.NEWS)


func _bar(corner: Vector2, high: float, part: float, color: Color) -> void:
	_paper.draw_rect(Rect2(corner - Vector2.ONE, Vector2(WIDE + 2.0, high + 2.0)), EMPTY)
	_paper.draw_rect(Rect2(corner, Vector2(WIDE * clampf(part, 0.0, 1.0), high)), color)
