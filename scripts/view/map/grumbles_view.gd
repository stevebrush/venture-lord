extends CanvasLayer
## A small cloud with a scribble in it that comes up now and then over somebody who has something to complain of, for a few
## seconds. The lower their spirits, the more often, so that a town in a bad way is full of them. What it is about is in their
## window. Only for looks: it asks for nothing, and can't be clicked.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const PeopleView := preload("res://scripts/view/map/people_view.gd")
const Pen := preload("res://scripts/view/pen.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const ROUND := 14.0  ## Seconds in which everyone is thought of once,
const LOOKS := 0.25  ## a few of them this often.
const LASTS := 3.2  ## Seconds that a cloud stays,
const COMES := 0.18  ## and that it takes to come up, and to go.
const MOST := 24  ## At once.
const OVER_HEAD := 0.42  ## Cells over the middle of someone.
const FULL_SIZE := 18.0  ## Cells from top to bottom of the screen, past which clouds are smaller.
const CLOUD := Color(0.93, 0.90, 0.82)
const INK := Color(0.17, 0.14, 0.12)

static var _picture: Dictionary = {}

var shown: Dictionary[int, float] = {}  ## Who has one, by id, and for how long so far.
var _clouds: Dictionary[int, Sprite2D] = {}
var _next := 0  ## The next in the list to be thought of.
var _since := 0.0


## Whether there is something that they would say if they were asked, and that their window shows.
static func has_a_complaint(sim: Colony, settler: Settler) -> bool:
	return settler.site >= 0 and Morale.complaints(sim, settler).values().any(func(points: int) -> bool: return -points >= B.SPEAKS_UP)


## Goes by the player's time. Nobody has one while a fight is on, or `is_quiet`, and no new ones come while the game stands still.
func show_state(sim: Colony, camera: Camera3D, people: PeopleView, delta: float, is_quiet: bool, is_still: bool) -> void:
	if is_quiet or sim.war.battle != null:
		for id: int in shown.keys():
			_drop(id)
		return
	var area := get_viewport().get_visible_rect()
	if not is_still:
		_since += delta
		if _since >= LOOKS:
			_since = 0.0
			_think(sim, camera, people, area)
	for id: int in shown.keys():
		if not is_still:
			shown[id] += delta
		if shown[id] >= LASTS or sim.settler_by_id(id) == null or not _is_out(people, id):
			_drop(id)
			continue
		var cloud := _clouds[id]
		var up := smoothstep(0.0, COMES, shown[id]) * (1.0 - smoothstep(LASTS - COMES, LASTS, shown[id]))
		cloud.position = camera.unproject_position(people.middle_of(id) + Vector3.UP * OVER_HEAD)
		cloud.scale = Vector2.ONE / Pen.DETAIL * clampf(FULL_SIZE / camera.size * 0.36, 0.21, 0.42) * maxf(up, 0.01)


func _think(sim: Colony, camera: Camera3D, people: PeopleView, area: Rect2) -> void:
	for i in ceili(sim.settlers.size() * LOOKS / ROUND):
		if shown.size() >= MOST or sim.settlers.is_empty():
			return
		_next = (_next + 1) % sim.settlers.size()
		var settler := sim.settlers[_next]
		if shown.has(settler.id) or not _is_out(people, settler.id) or randi_range(0, 99) < settler.morale:
			continue
		if area.has_point(camera.unproject_position(people.middle_of(settler.id))) and has_a_complaint(sim, settler):
			show_over(settler.id)


## Not indoors, or in a tent.
static func _is_out(people: PeopleView, id: int) -> bool:
	return people.is_drawn(id) and people.figure_of(id).root.visible


func show_over(id: int) -> void:
	var cloud := Sprite2D.new()
	cloud.texture = _art()["texture"]
	cloud.offset = _art()["offset"]
	cloud.centered = false
	add_child(cloud)
	_clouds[id] = cloud
	shown[id] = 0.0


func _drop(id: int) -> void:
	_clouds[id].queue_free()
	_clouds.erase(id)
	shown.erase(id)


## Two puffs that lead up to a cloud, with a tangle in it.
static func _art() -> Dictionary:
	if _picture.is_empty():
		var pen := Pen.new(Vector2i(34, 38), Vector2(17, 36), 4.0)
		var lumps := [Vector2(-7, -18), Vector2(-3.5, -23.5), Vector2(4.5, -23.5), Vector2(8, -18), Vector2(3.5, -14), Vector2(-3.5, -14)]
		for rim: float in [1.5, 0.0]:
			var color := INK if rim > 0.0 else CLOUD
			for at: Vector2 in lumps:
				pen.ellipse(at, Vector2(6.4, 5.8) + Vector2.ONE * rim, color)
			pen.ellipse(Vector2(0, -19), Vector2(7, 6), color)
			pen.ellipse(Vector2(-3.5, -5.2), Vector2(2.3, 1.9) + Vector2.ONE * rim * 0.8, color)
			pen.ellipse(Vector2(-1, -1.6), Vector2(1.1, 1.0) + Vector2.ONE * rim * 0.7, color)
		var before := _tangle(0.0)
		for i in range(1, 91):
			var after := _tangle(i / 90.0)
			pen.line(before, after, 1.3, INK)
			before = after
		_picture = pen.finish()
	return _picture


## A point along one line that goes round and round, and never quite the same way.
static func _tangle(part: float) -> Vector2:
	var turn := part * TAU * 3.3
	return Vector2(0.3, -19) + Vector2(cos(turn) * (5.2 + 2.6 * sin(turn * 0.61)), sin(turn * 1.17 + 0.6) * (3.6 + 1.9 * cos(turn * 0.43)))
