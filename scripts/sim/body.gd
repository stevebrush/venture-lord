extends RefCounted
## Someone who has died, lying where they fell until they are carried off and buried.
## See burial.gd.

const NOBODY := -1

var id := 0
var name := ""
var cell := Vector2i.ZERO  ## Where it lies, or was picked up from.
var died := 0  ## The day.
var carrier := NOBODY  ## Whoever is fetching it, or has it on their shoulder.


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "cell": [cell.x, cell.y], "died": died, "carrier": carrier}


func from_dict(data: Dictionary) -> void:
	id = int(data["id"])
	name = data["name"]
	cell = Vector2i(int(data["cell"][0]), int(data["cell"][1]))
	died = int(data["died"])
	carrier = int(data["carrier"])
