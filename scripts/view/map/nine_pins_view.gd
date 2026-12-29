extends Node3D
## The pins and the ball of a nine-pin court: somebody bowls, the pins go over, and they are set up again. With nobody there
## to play, the pins only stand.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildingsView := preload("res://scripts/view/map/buildings_view.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const TURN := 5.0  ## Seconds from one bowl to the next.
const LETS_GO := 0.7  ## Seconds into that at which the ball leaves the hand,
const HITS := 2.0  ## gets to the pins,
const SET_UP := 3.9  ## and they are put up again.
const FALLS := 0.35  ## Seconds that a pin takes to go over.
const FROM := -1.75  ## Where the ball starts, along the alley from the middle of the court,
const TO := 2.15  ## and stops.
const PINS_AT := 1.72
const APART := 0.13
const UP := 0.06  ## The ground of the alley, over the land.
const WOOD := Color(0.62, 0.44, 0.235)
const BALL := Color(0.17, 0.10, 0.06)

static var clock := 0.0  ## Shared with whoever bowls. See PeopleView.

var _courts: Dictionary[int, Array] = {}  ## The ball, and then the pins, by the court's id.
var _pin := ArrayMesh.new()
var _ball := SphereMesh.new()


func setup() -> void:
	var maker := Maker.new()
	maker.tube([[0.0, 0.026, 0.026], [0.07, 0.036, 0.036], [0.15, 0.019, 0.019], [0.185, 0.026, 0.026], [0.21, 0.0, 0.0]], 8, WOOD)
	var wood := StandardMaterial3D.new()
	wood.vertex_color_use_as_albedo = true
	maker.finish(_pin, wood)
	_ball.radius = 0.065
	_ball.height = 0.13
	var dark := StandardMaterial3D.new()
	dark.albedo_color = BALL.linear_to_srgb()
	_ball.material = dark


## Whether someone is bowling there, and not only watching: the first of those who have come.
static func bowler(sim: Colony, court: Building) -> Settler:
	if NinePins.gives(sim, court) == 0:
		return null
	for settler in Needs.visitors(sim, court):
		if settler.staying > 0:
			return settler
	return null


func show_state(sim: Colony, buildings: BuildingsView, delta: float, speed: float) -> void:
	clock = fmod(clock + delta * clampf(speed, 0.0, 2.0), TURN)
	var there: Dictionary[int, bool] = {}
	for court in sim.buildings:
		if not NinePins.is_one(court) or not court.done:
			continue
		there[court.id] = true
		if not _courts.has(court.id):
			_courts[court.id] = _make()
		_place(court, buildings.middle_of(court.rect()), bowler(sim, court) != null)
	for id: int in _courts.keys():
		if not there.has(id):
			for part: Node3D in _courts[id]:
				part.queue_free()
			_courts.erase(id)


func _make() -> Array:
	var parts := []
	for i in 10:
		var part := MeshInstance3D.new()
		part.mesh = _ball if i == 0 else _pin
		add_child(part)
		parts.append(part)
	return parts


func _place(court: Building, middle: Vector3, is_on: bool) -> void:
	var turn := Basis(Vector3.UP, court.facing * PI / 2.0)
	var ball: Node3D = _courts[court.id][0]
	var part := clampf((clock - LETS_GO) / (HITS - LETS_GO), 0.0, 1.0) if is_on else 0.0
	ball.visible = is_on and clock >= LETS_GO and clock < SET_UP
	var along := lerpf(FROM, PINS_AT, part) if clock < HITS else lerpf(PINS_AT, TO, minf(1.0, (clock - HITS) * 2.0))
	ball.position = middle + turn * Vector3(along, UP + 0.065, 0)
	for i in 9:
		var pin: Node3D = _courts[court.id][i + 1]
		var at := Vector2(i / 3 + i % 3 - 2, i / 3 - i % 3) * APART * 0.8  # A diamond, one corner to the bowler.
		var over := 0.0
		if is_on and (i * 7 + court.id) % 9 < 7:  # A couple always stay up.
			over = clampf((clock - HITS - (at.x + 0.2) * 0.4) / FALLS, 0.0, 1.0) if clock < SET_UP else clampf(1.0 - (clock - SET_UP) / FALLS, 0.0, 1.0)
		var way := Vector3(1.0, 0.0, at.y * 6.0).normalized()
		var lean := Basis(Vector3.UP.cross(way).normalized(), over * PI * 0.48)
		pin.transform = Transform3D(turn * lean, middle + turn * (Vector3(PINS_AT + at.x, UP, at.y) + way * over * 0.05))
