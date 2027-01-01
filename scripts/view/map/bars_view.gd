extends CanvasLayer
## Thin bars over buildings, drawn on the screen. The thick one is how much of it stands: less than all of it while it is being built or
## built anew, or is broken. Right under it is a gold one in parts for how full the building is, with a small
## white picture of what it counts: people at work, beds, or what is in a storehouse. Each building has only one, and all are gold, as a
## color never says what something is. Beds for the sick, and storehouses, show when they are full too. Both show
## as long as either isn't full, and neither once both are. The last is for whatever is being added to it, such as carts.
## None says what state a building is in: that shows on the building itself.

const Training := preload("res://scripts/sim/training.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Palette := preload("res://scripts/view/palette.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")

enum Counts { PEOPLE, BEDS, GOODS }  ## What a gold bar is of.

const NONE := -1.0
const WIDE := 60.0  ## Points.
const HIGH := 5.0
const THIN := 3.0
const PEOPLE_HIGH := 2.5
const MOST_PARTS := 20  ## More people than this, and each part of the gold one stands for several,
const PARTS := 15  ## as there are then so many.
const UNDER_SIGN := 19.0  ## How far below where a sign would hang.
const PICTURE := 11.0  ## The dark square that a picture is on.
const EMPTY := Color(0.10, 0.08, 0.06, 0.72)

var shown: Array[Dictionary] = []  ## Each with "at", "built" and "added", from 0 to 1 or NONE, "people", how many there are and could be, and "counts".
var _paper := Node2D.new()


func _init() -> void:
	add_child(_paper)
	_paper.draw.connect(_draw_all)


func show_state(sim: Colony, camera: Camera3D, over: Callable, is_quiet := false) -> void:
	shown.clear()
	var area := get_viewport().get_visible_rect().grow(WIDE)
	for building in sim.buildings:
		var parts := parts_of(building)
		var people := Vector2i.ZERO if is_quiet else people_in(sim, building)
		var is_whole := parts.x in [NONE, 1.0] and people.x >= people.y and not (people.y > 0 and (building.kind in Defs.WARDS or building.kind == Defs.STOREHOUSE))  # One that is full is worth seeing.
		if is_whole and parts.y == NONE:
			continue
		var at := camera.unproject_position(over.call(building)) + Vector2(0, UNDER_SIGN)
		if area.has_point(at):
			shown.append({"at": at.round(), "built": NONE if is_whole else parts.x, "added": parts.y, "people": Vector2i.ZERO if is_whole else people, "id": building.id, "counts": counts(building)})
	_paper.queue_redraw()


static func counts(building: Building) -> Counts:
	if not building.done or building.dismantling or building.is_ruin():
		return Counts.PEOPLE
	if building.kind == Defs.STOREHOUSE:
		return Counts.GOODS
	return Counts.BEDS if building.kind in Defs.WARDS or building.kind in Defs.SHARED_HOMES and not building.takes_workers() else Counts.PEOPLE


## How many people a building has, and how many it could have, or nothing if it has no use for any now. For a storehouse, its slots.
static func people_in(sim: Colony, building: Building) -> Vector2i:
	if not sim.picks_work or Homesteads.is_one(building):
		return Vector2i.ZERO
	var most := 0
	var there := 0
	if counts(building) == Counts.GOODS:
		return Vector2i(mini(building.slots_taken(), Defs.DEFS[building.kind]["slots"]), Defs.DEFS[building.kind]["slots"])
	if building.kind in Defs.WARDS and building.done:  # Its beds, and not its nurses. Those on their way have one.
		if building.is_shut() or building.dismantling or building.upgrading:
			return Vector2i.ZERO
		most = Needs.SEATS[building.kind]
		there = sim.once([&"beds taken", building.id], func() -> int: return Needs.visitors(sim, building).size())
	elif building.takes_workers():
		if building.job() == Defs.Job.MOVE or not Choosing.is_wanted(sim, building):  # Carrying is done by whoever is free.
			return Vector2i.ZERO
		most = Choosing.limit(sim, building)
		there = sim.workers_at(building.id).size()
	elif building.homes() > 0 and not building.is_shut() and not building.dismantling:
		most = building.homes()
		there = sim.residents_of(building.id).size()
	return Vector2i(mini(there, most), most)


## How many parts the gold bar has, and how many of them are filled: never all unless it is full.
static func cut_up(people: Vector2i) -> Vector2i:
	if people.y <= MOST_PARTS:
		return people
	return Vector2i(maxi(people.x * PARTS / people.y, mini(people.x, 1)), PARTS)


## How full the thick and the thin one are.
static func parts_of(building: Building) -> Vector2:
	var added := _added(building)
	var built := 1.0
	if building.dismantling or building.is_ruin():
		return Vector2(NONE, NONE)
	if not building.done:
		built = building.progress()
	elif building.renewing or building.broken:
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
	elif building.training:
		whole = Training.TICKS
	elif building.fitting:
		whole = Fittings.TICKS[building.kind]
	return clampf(building.making / float(whole), 0.0, 1.0) if whole > 0 else NONE


func _draw_all() -> void:
	for each in shown:
		var corner: Vector2 = each["at"] - Vector2(WIDE / 2.0, 0)
		if each["built"] != NONE:
			_bar(corner, HIGH, each["built"], Palette.NEWS)
			corner.y += HIGH
		if each["people"] != Vector2i.ZERO:
			_draw_picture(Vector2(corner.x - PICTURE / 2.0 - 1.0, corner.y + PEOPLE_HIGH / 2.0 - (HIGH / 2.0 if each["built"] != NONE else 0.0)).round(), each["counts"])
			_draw_people(corner, cut_up(each["people"]))
			corner.y += PEOPLE_HIGH
		if each["added"] != NONE:
			_bar(corner + Vector2(0, 3.0), THIN, each["added"], Palette.NEWS)


func _draw_picture(at: Vector2, of: Counts) -> void:
	_paper.draw_rect(Rect2(at - Vector2.ONE * PICTURE / 2.0, Vector2.ONE * PICTURE), EMPTY)
	var white := Palette.ON_SIGN
	match of:
		Counts.PEOPLE:
			_paper.draw_circle(at + Vector2(0, -2.4), 1.8, white, true, -1.0, true)
			_paper.draw_colored_polygon(PackedVector2Array([at + Vector2(-3.2, 4.0), at + Vector2(-2.4, 0.6), at + Vector2(2.4, 0.6), at + Vector2(3.2, 4.0)]), white)
		Counts.BEDS:
			_paper.draw_rect(Rect2(at + Vector2(-4.0, -3.0), Vector2(1.2, 6.5)), white)
			_paper.draw_rect(Rect2(at + Vector2(-4.0, 0.2), Vector2(8.0, 1.8)), white)
			_paper.draw_rect(Rect2(at + Vector2(2.8, 0.2), Vector2(1.2, 3.3)), white)
			_paper.draw_rect(Rect2(at + Vector2(-2.3, -1.6), Vector2(2.4, 1.4)), white)
		Counts.GOODS:
			_paper.draw_colored_polygon(PackedVector2Array([
				at + Vector2(-2.2, -4.0), at + Vector2(2.2, -4.0), at + Vector2(3.4, 0.0), at + Vector2(2.2, 4.0), at + Vector2(-2.2, 4.0), at + Vector2(-3.4, 0.0),
			]), white)
			for hoop: float in [-1.8, 1.8]:
				_paper.draw_line(at + Vector2(-3.2, hoop), at + Vector2(3.2, hoop), Color(EMPTY, 1.0), 1.0)


func _draw_people(corner: Vector2, parts: Vector2i) -> void:
	_paper.draw_rect(Rect2(corner - Vector2(1, 0), Vector2(WIDE + 2.0, PEOPLE_HIGH + 1.0)), EMPTY)
	for i in parts.x:
		var from := roundf(i * (WIDE + 1.0) / parts.y)
		var to := roundf((i + 1) * (WIDE + 1.0) / parts.y) - 1.0
		_paper.draw_rect(Rect2(corner + Vector2(from, 0), Vector2(to - from, PEOPLE_HIGH)), Palette.POOR)


func _bar(corner: Vector2, high: float, part: float, color: Color) -> void:
	_paper.draw_rect(Rect2(corner - Vector2.ONE, Vector2(WIDE + 2.0, high + 2.0)), EMPTY)
	_paper.draw_rect(Rect2(corner, Vector2(WIDE * clampf(part, 0.0, 1.0), high)), color)
