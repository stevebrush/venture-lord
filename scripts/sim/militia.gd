extends RefCounted
## Those who can fight: the guards, who do nothing else, and anyone fit who picks up a gun when
## the alarm sounds. There are two kinds of gun. The matchlocks out of the ships' chests are kept
## for this, by the guards. Nobody hunts with one: deer smell and see the burning match. The hunting
## guns are goods in store like any other, that hunters and the watch have (Good.MUSKET), and whoever is near enough
## to hear the alarm comes with the one he has. At Jamestown it was John Smith who had them drill, every Saturday, on a field by the fort.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Forts := preload("res://scripts/sim/forts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SATURDAY := (Calendar.SUNDAY + 6) % 7


## The first militia house, or null until there is one.
static func guardhouse(sim: Colony) -> Building:
	for each in houses(sim):
		if each.kind == Defs.GUARDHOUSE:
			return each
	return null


## Every militia house and guard post.
static func houses(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return sim.war.is_on and each.job() == Defs.Job.GUARD)


## Whoever is on guard and fit for it, at any of them, or only at those near a place.
static func guards(sim: Colony, near := Colony.NOWHERE, within := W.CALLED) -> Array[Settler]:
	var ids := houses(sim).filter(func(each: Building) -> bool:
		return near == Colony.NOWHERE or WorldMap.distance(each.cell, near) <= within
	).map(func(each: Building) -> int: return each.id)
	return sim.settlers.filter(func(each: Settler) -> bool: return ids.has(each.site) and can_fight(each))


## Whether there are matchlocks to be had where the alarm is: in the camp, or with the guards.
static func has_arms_near(sim: Colony, place: Vector2i) -> bool:
	return WorldMap.distance(Tasks.gathering_cell(sim), place) <= W.CALLED or not guards(sim, place).is_empty()


## Whether someone has a gun of his own with him, to hunt with or to watch the stores.
static func has_gun(settler: Settler) -> bool:
	return settler.tool == B.Good.MUSKET


static func can_fight(settler: Settler) -> bool:
	return settler.sick == 0 and not settler.is_woman and not settler.is_starving() and not settler.refuses and settler.skill != B.Skill.CHAPLAIN


## Everyone at the colony who could, the best first: guards, then the best drilled, and those in good heart.
static func fighters(sim: Colony) -> Array[Settler]:
	var on_guard := guards(sim)
	var order := []
	for settler in sim.settlers:
		if settler.site >= 0 and can_fight(settler):
			order.append([0 if on_guard.has(settler) else 1, -sim.war.skill_of(settler.id) - settler.morale / 2, settler.id])
	order.sort()
	var found: Array[Settler] = []
	for entry: Array in order:
		found.append(sim.settler_by_id(entry[2]))
	return found


## Guards go from one part of the wall to another, or about the stores until there is one.
static func find_guard_work(sim: Colony, settler: Settler, house: Building) -> bool:
	var spots: Array[Vector2i] = []
	var land := Forts.lay(sim)
	var yard := land.yard_at(house.cell)
	if yard != Forts.OUTSIDE and settler.id % 3 != 0:
		for beside: Array in land.yards[yard].posts.values():
			spots.append(beside[0])
	else:
		for store in sim.buildings:
			if store == house or store.is_food_store() and WorldMap.distance(store.cell, house.cell) <= W.DRILLS_WITHIN * 2.0:
				spots.append_array(sim.map.cells_beside(store.rect()))
	for attempt in 6:
		if spots.is_empty():
			return false
		var cell := spots[sim.rng.randi_range(0, spots.size() - 1)]
		if sim.map.reachable(settler.cell(), cell) and WorldMap.distance(cell, house.cell) < W.CALLED:
			settler.task = Settler.Task.GUARD
			settler.to_id = house.id
			settler.target = cell
			settler.path = sim.map.find_path(settler.cell(), cell)
			return true
	return false


static func stand_guard(settler: Settler) -> void:
	settler.load += 1
	if settler.load >= W.GUARD_STINT:
		settler.clear_task()


# --- Drill -------------------------------------------------------------------


static func rule_drill(sim: Colony, on: bool) -> String:
	if on and guardhouse(sim) == null:
		return "Build a militia house first."
	sim.war.drills = on
	return ""


static func is_drill_day(sim: Colony) -> bool:
	return sim.war.is_on and sim.war.drills and Calendar.weekday(sim.day()) == SATURDAY and guardhouse(sim) != null


## Those too far off would only get there as it was over.
static func can_drill(sim: Colony, settler: Settler) -> bool:
	return can_fight(settler) and settler.site >= 0 and WorldMap.distance(settler.cell(), guardhouse(sim).cell) <= W.DRILLS_WITHIN


## Finds someone a place in the ranks before the guardhouse. Returns false if there is none.
static func fall_in(sim: Colony, settler: Settler) -> bool:
	if not is_drill_day(sim) or not can_drill(sim, settler):
		return false
	var ranks := parade(sim)
	if ranks.is_empty():
		return false
	var those := sim.settlers.filter(func(each: Settler) -> bool: return can_drill(sim, each))
	var cell := ranks[maxi(0, those.find(settler)) % ranks.size()]
	if not sim.map.reachable(settler.cell(), cell):
		return false
	settler.clear_task()
	settler.task = Settler.Task.DRILL
	settler.target = cell
	settler.path = sim.map.find_path(settler.cell(), cell)
	return true


## Open ground near the guardhouse, in rows with room between them.
static func parade(sim: Colony) -> Array[Vector2i]:
	var house := guardhouse(sim)
	var found: Array[Vector2i] = []
	if house == null:
		return found
	for cell in Tasks.cells_around(sim, house.rect(), 420):
		if cell.y % 2 == 0 and not sim.map.trees.has(cell) and not sim.map.is_water(cell) and sim.building_at(cell) == null:
			found.append(cell)
		if found.size() >= 80:
			break
	return found


## They stand to it until the day is over.
static func drill(sim: Colony, settler: Settler) -> void:
	if not is_drill_day(sim):
		settler.clear_task()


## Once a day, for the day before.
static func new_day(sim: Colony) -> void:
	for settler in guards(sim):
		sim.war.learn(settler.id, W.GUARD_GAIN)
	for settler in sim.settlers:
		if settler.task == Settler.Task.DRILL:
			sim.war.learn(settler.id, W.DRILL_GAIN)


## How well drilled those who would fight are, out of 100.
static func average_skill(sim: Colony) -> int:
	var those := fighters(sim).slice(0, sim.war.arms)
	var total := 0
	for each in those:
		total += sim.war.skill_of(each.id)
	return total / maxi(1, those.size())
