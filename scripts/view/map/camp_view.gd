extends Node3D
## The tents of everyone who has no roof. There is one for every few of them, so they
## come down as bunkhouses go up.

const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")

const LOOKS_AGAIN := 20  ## Ticks.

var tents: Dictionary[Vector2i, Array] = {}  ## Who sleeps in each, by its cell.
var _land: LandView
var _mesh: ArrayMesh
var _drawn: Array[MeshInstance3D] = []
var _seen_revision := -1
var _seen_tick := -1


func setup(land: LandView, models: BuildingModels) -> void:
	_land = land
	_mesh = models.tent()


func has_tent(cell: Vector2i) -> bool:
	return tents.has(cell)


func show_state(sim: Colony) -> void:
	var tick := sim.tick_count / LOOKS_AGAIN
	if tick == _seen_tick and sim.revision == _seen_revision:
		return
	_seen_tick = tick
	_seen_revision = sim.revision
	tents = Camp.tents(sim)
	var cells := tents.keys()
	while _drawn.size() < cells.size():
		var tent := MeshInstance3D.new()
		tent.mesh = _mesh
		add_child(tent)
		_drawn.append(tent)
	for i in _drawn.size():
		_drawn[i].visible = i < cells.size()
		if i < cells.size():
			var cell: Vector2i = cells[i]
			_drawn[i].position = _land.place(Vector2(cell))
			# Pitched by hand, so no two quite alike, and open toward one side or the other.
			_drawn[i].rotation.y = (cell.x * 37 + cell.y * 53) % 21 * 0.03 - 0.3 + (PI if (cell.x + cell.y) % 4 == 0 else 0.0)
