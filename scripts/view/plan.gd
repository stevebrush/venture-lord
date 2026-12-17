extends RefCounted
## A building the player is getting ready to start. Nothing here is in the
## colony until they start building it.

const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

var building: Building
var workers: Array[int] = []
var trees: Array[Vector2i] = []  ## Only for a lumber camp.


func _init(planned: Building) -> void:
	building = planned


func is_camp() -> bool:
	return building.kind == Defs.LUMBER_CAMP


func add_trees(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if not trees.has(cell):
			trees.append(cell)


func to_command() -> Dictionary:
	return {
		"type": "place_building", "kind": building.kind, "cell": building.cell,
		"workers": workers, "trees": trees,
	}
