extends RefCounted
## A party sent out to explore. Its people walk to the edge of the known country,
## are gone for some days, and come back with what they found.

const B := preload("res://scripts/sim/balance.gd")
const Settler := preload("res://scripts/sim/settler.gd")

## Where a party can go: to the neighbors' town, or either way along the shore, as
## seen looking out to sea.
enum Goal { TOWN, LEFT, RIGHT }

const FIRST_SITE := -10  ## Below every building's id, and Building.PLANNED.

var goal := Goal.TOWN
var exit := Vector2i.ZERO  ## Where they leave from, and come back to.
var began := 0  ## The tick they were sent.
var food := 0  ## Barrels they took.
var went := 0  ## How many, once they are gone.
var ticks_left := 0  ## Until they are back, once they are gone.
var members: Array[Settler] = []  ## Those who are gone. Empty until they leave.


func is_gone() -> bool:
	return not members.is_empty()


## What a settler's `site` is while they are on their way out with this party.
func site() -> int:
	return site_for(goal)


static func site_for(where: Goal) -> int:
	return FIRST_SITE - where


static func is_shore(where: Goal) -> bool:
	return where != Goal.TOWN


## Days from being sent to coming back.
static func days(where: Goal) -> int:
	return B.SHORE_TRIP_DAYS if is_shore(where) else B.TOWN_TRIP_DAYS


## Barrels for this many people. Walking all day is hungry work.
static func food_for(where: Goal, people: int) -> int:
	return ceili(people * days(where) * B.TICKS_PER_DAY * B.TOIL / float(B.BARREL))


## The chance in a hundred that some of them don't come back. `regard` is what the
## neighbors think of the colony. People in good heart look out for each other.
static func danger(where: Goal, people: int, regard: int, morale := B.USUAL_MORALE) -> int:
	var risk := maxi(0, B.SAFE_IN_TOWN - people) * B.TOWN_DANGER
	if is_shore(where):
		risk = maxi(0, B.SAFE_ON_SHORE - people) * B.SHORE_DANGER
	elif regard < B.HOSTILE_BELOW:
		risk += B.HOSTILE_DANGER
	return risk * (100 + B.USUAL_MORALE - morale) / 100


## What the party's morale comes to, between them.
func morale() -> int:
	var total := 0
	for settler in members:
		total += settler.morale
	return total / maxi(1, members.size())


## What the neighbors make of this many strangers walking into their town.
static func regard_change(people: int) -> int:
	if people < B.RESPECTED.x:
		return 0
	if people <= B.RESPECTED.y:
		return B.REGARD_RESPECT
	return maxi(B.REGARD_CROWD, B.RESPECTED.y - people)


func to_dict() -> Dictionary:
	return {
		"goal": goal, "exit": [exit.x, exit.y], "began": began, "food": food, "went": went,
		"ticks_left": ticks_left,
		"members": members.map(func(each: Settler) -> Dictionary: return each.to_dict()),
	}


func from_dict(data: Dictionary) -> void:
	goal = int(data["goal"]) as Goal
	exit = Vector2i(int(data["exit"][0]), int(data["exit"][1]))
	began = int(data["began"])
	food = int(data["food"])
	went = int(data["went"])
	ticks_left = int(data["ticks_left"])
	members.clear()
	for entry: Dictionary in data["members"]:
		var settler := Settler.new()
		settler.from_dict(entry)
		members.append(settler)
