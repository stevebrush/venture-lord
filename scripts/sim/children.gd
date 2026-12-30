extends RefCounted
## On trial, in Survival (`sim.picks_work`): children, who are born on homesteads with a church near. They live off the
## homestead and do no work, and come to town as settlers a year later. More of them are girls, as there are too many
## single men.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Names := preload("res://scripts/sim/names.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")

const EVERY := 200  ## Days from one to the next, and before the first,
const VARIES := 30  ## more or less.
const MOST := 3  ## For one couple.
const GROWN := 365  ## Days old.
const GIRLS := 65  ## Percent.


## Those who live at a homestead, the oldest first.
static func at(sim: Colony, place: Building) -> Array[Dictionary]:
	return sim.children.filter(func(each: Dictionary) -> bool: return each["place"] == place.id)


static func new_day(sim: Colony) -> void:
	if not sim.picks_work:
		return
	for child: Dictionary in sim.children.duplicate():
		if sim.day() - int(child["born"]) >= GROWN:
			_grow_up(sim, child)
	for place in sim.buildings:
		if not Homesteads.is_one(place) or not place.done:
			continue
		if sim.workers_at(place.id).size() != 2:  # The next couple begin anew.
			place.next_child = 0
			place.children_had = 0
		elif place.next_child == 0:
			place.next_child = _next(sim)
		elif sim.day() >= place.next_child and place.children_had < MOST and Homesteads.has_church(sim, place):
			bear(sim, place)


static func _next(sim: Colony) -> int:
	return sim.day() + EVERY + sim.rng.randi_range(-VARIES, VARIES)


## A child is born to the couple who live there.
static func bear(sim: Colony, place: Building) -> void:
	var parents := sim.workers_at(place.id).map(func(id: int) -> Settler: return sim.settler_by_id(id))
	var father: Settler = parents[1] if parents[0].is_woman else parents[0]
	var is_girl := sim.rng.randi_range(1, 100) <= GIRLS
	var child := {"id": sim.next_child_id, "name": Names.of_a_child(sim.rng, father.name, is_girl, _taken(sim)), "is_girl": is_girl, "born": sim.day(), "place": place.id}
	sim.next_child_id += 1
	sim.children.append(child)
	place.children_had += 1
	place.next_child = _next(sim)
	sim.tell({"kind": "birth", "name": child["name"], "is_girl": is_girl, "father": father.name, "place": place.title()}, place)
	sim.revision += 1


static func _taken(sim: Colony) -> Array[String]:
	var names: Array[String] = []
	for settler in sim.settlers:
		names.append(settler.name)
	for who: Dictionary in sim.dead + sim.children:
		names.append(who["name"])
	return names


static func _grow_up(sim: Colony, child: Dictionary) -> void:
	sim.children.erase(child)
	var place := sim.building_by_id(child["place"])
	var who := Newcomers.bring_one(sim, child["name"])
	who.is_woman = child["is_girl"]
	who.skill = B.Skill.NONE
	if place != null:
		var beside := Tasks.cells_around(sim, place.rect(), 1)
		who.pos = Vector2(beside[0]) if not beside.is_empty() else who.pos
	sim.tell({"kind": "grown", "name": who.name, "is_girl": who.is_woman}, who)
	sim.revision += 1


# --- For testing ----------------------------------------------------------------


static func dev_bear(sim: Colony) -> String:
	for place in sim.buildings:
		if Homesteads.is_one(place) and place.done and sim.workers_at(place.id).size() == 2:
			bear(sim, place)
			return ""
	return "There is no couple on a finished homestead."


static func dev_grow(sim: Colony) -> String:
	if sim.children.is_empty():
		return "There are no children."
	for child: Dictionary in sim.children.duplicate():
		_grow_up(sim, child)
	return ""
