extends RefCounted
## One settler: who they are, where they stand and what they are doing.

const B := preload("res://scripts/sim/balance.gd")

enum Task { NONE, WANDER, CHOP, HAUL, BUILD }

const FROM_GROUND := -1

var id := 0
var name := ""
var skill := B.Skill.NONE
var site := 0  ## The building they have been sent to, or 0 when idle.

## Position in grid units. Whole numbers are the middle of a cell.
var pos := Vector2.ZERO
var path: Array[Vector2i] = []

var task := Task.NONE
var target := Vector2i.ZERO  ## The tree being cut, or the pile being fetched.
var from_id := FROM_GROUND  ## Building the load comes from, or FROM_GROUND.
var to_id := 0  ## Building being supplied or built.
var good := B.Good.NONE  ## What this haul is for.
var carrying := B.Good.NONE
var load := 0  ## How much they are carrying, or going to fetch.
var wait := 0


func cell() -> Vector2i:
	return Vector2i(pos.round())


## How much building they get done in a tick.
func build_rate() -> int:
	return B.SKILL_RATE if skill == B.Skill.CARPENTER else 1


## How much chopping they get done in a tick.
func chop_rate() -> int:
	return B.SKILL_RATE if skill == B.Skill.WOODSMAN else 1


func clear_task() -> void:
	task = Task.NONE
	path.clear()
	from_id = FROM_GROUND
	to_id = 0
	good = B.Good.NONE
	load = 0
	wait = 0


## True when walking, cutting, carrying or building, not idling about.
func is_busy() -> bool:
	return task != Task.NONE and task != Task.WANDER


## True while at work in one spot.
func is_working() -> bool:
	return path.is_empty() and (task == Task.CHOP or task == Task.BUILD)


func to_dict() -> Dictionary:
	var steps := []
	for step in path:
		steps.append([step.x, step.y])
	return {
		"id": id,
		"name": name,
		"skill": skill,
		"site": site,
		"pos": [pos.x, pos.y],
		"path": steps,
		"task": task,
		"target": [target.x, target.y],
		"from_id": from_id,
		"to_id": to_id,
		"good": good,
		"carrying": carrying,
		"load": load,
		"wait": wait,
	}


func from_dict(data: Dictionary) -> void:
	id = int(data["id"])
	name = data["name"]
	skill = int(data["skill"]) as B.Skill
	site = int(data["site"])
	pos = Vector2(data["pos"][0], data["pos"][1])
	path.clear()
	for step: Array in data["path"]:
		path.append(Vector2i(int(step[0]), int(step[1])))
	task = int(data["task"]) as Task
	target = Vector2i(int(data["target"][0]), int(data["target"][1]))
	from_id = int(data["from_id"])
	to_id = int(data["to_id"])
	good = int(data["good"]) as B.Good
	carrying = int(data["carrying"]) as B.Good
	load = int(data["load"])
	wait = int(data["wait"])
