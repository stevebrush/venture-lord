extends RefCounted
## One settler: who they are, where they stand, what they are doing and how they
## are faring.

const B := preload("res://scripts/sim/balance.gd")

enum Task { NONE, WANDER, CHOP, HAUL, BUILD, COOK, FISH, EAT, FARM, LEAVE }
enum Hunger { FED, HUNGRY, STARVING }

const FROM_GROUND := -1

var id := 0
var name := ""
var skill := B.Skill.NONE
## The building they have been sent to, or 0 when idle. Less than 0 while setting
## out to explore. See Expedition.site().
var site := 0

## Position in grid units. Whole numbers are the middle of a cell.
var pos := Vector2.ZERO
var path: Array[Vector2i] = []

var task := Task.NONE
var target := Vector2i.ZERO  ## The tree being cut, or the pile being fetched.
var from_id := FROM_GROUND  ## Building the load comes from, or FROM_GROUND.
var to_id := 0  ## Building being supplied, built, worked at or eaten at.
var good := B.Good.NONE  ## What this haul is for.
var carrying := B.Good.NONE
var load := 0  ## How much they are carrying, or going to fetch.
var wait := 0  ## Ticks before doing anything else. When farming, left of a stint.
var gathers_at := 0  ## The storehouse they idle around, or 0 for the landing place.

var health := B.HEALTH
var hunger := 0  ## Since they were last full. See Balance.MEAL.
var burned := 0  ## The same, but since their last meal.
var since_meal := 0  ## Ticks since their last meal.
var called := false  ## The bell has rung, and they haven't had their dinner.
var meal := 0  ## Ticks of eating left.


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
	meal = 0


## True when walking, cutting, carrying or building, not idling about.
func is_busy() -> bool:
	return task != Task.NONE and task != Task.WANDER


## True while at work in one spot.
func is_working() -> bool:
	return path.is_empty() and task in [Task.CHOP, Task.BUILD, Task.COOK, Task.FISH, Task.FARM]


## Hard work takes more food than the rest. So does the walk to it.
func is_toiling() -> bool:
	return task in [Task.CHOP, Task.BUILD, Task.HAUL, Task.FARM]


## One tick of getting hungrier, and better or worse for it.
func live() -> void:
	var spent := B.TOIL if is_toiling() else 1
	hunger += spent
	burned += spent
	since_meal += 1
	var change := B.HEALING
	match hunger_state():
		Hunger.HUNGRY:
			change = -B.HUNGRY_HARM
		Hunger.STARVING:
			change = -B.STARVING_HARM
	health = clampi(health + change, 0, B.HEALTH)


func hunger_state() -> Hunger:
	if hunger < B.HUNGRY_AT:
		return Hunger.FED
	return Hunger.HUNGRY if hunger < B.STARVING_AT else Hunger.STARVING


## From 0 to 100.
func health_percent() -> int:
	return ceili(health / float(B.HEALTH_POINT))


func is_weak() -> bool:
	return health < B.WEAK_AT or hunger >= B.STARVING_AT


## How hard they have been working since their last meal: 1 is resting, and
## Balance.TOIL is never stopping.
func effort() -> float:
	return 1.0 if since_meal == 0 else float(burned) / since_meal


## What they would eat at dinner: whatever fills them, up to a week and a half's
## food for the work they have been doing.
func appetite() -> int:
	if since_meal == 0:
		return 0
	return mini(hunger, int(B.MEAL * B.SECOND_HELPING) * burned / since_meal)


func eat(amount: int) -> void:
	hunger -= amount
	burned = 0
	since_meal = 0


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
		"gathers_at": gathers_at,
		"health": health,
		"hunger": hunger,
		"burned": burned,
		"since_meal": since_meal,
		"called": called,
		"meal": meal,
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
	gathers_at = int(data["gathers_at"])
	health = int(data["health"])
	hunger = int(data["hunger"])
	burned = int(data["burned"])
	since_meal = int(data["since_meal"])
	called = data["called"]
	meal = int(data["meal"])
