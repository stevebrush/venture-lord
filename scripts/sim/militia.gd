extends RefCounted
## Those who can fight: the men at the bulwarks, who do nothing else, and anyone fit who picks up a gun
## when raiders are seen. There are two kinds of gun. The matchlocks out of the ships' chests are kept
## for this, and each man at a bulwark has one. Nobody hunts with one: deer smell and see the burning match. The hunting
## guns are goods in store like any other, that hunters and the watch have (Good.MUSKET), and whoever is near enough
## to hear the alarm comes with the one he has.

const Training := preload("res://scripts/sim/training.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")



## Every bulwark that is up, and every watchtower, which men guard in the same way.
static func bulwarks(sim: Colony) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return sim.war.is_on and each.job() == Defs.Job.GUARD)


## Those that are part of a wall, and not a tower out on its own.
static func on_walls(sim: Colony) -> Array[Building]:
	return bulwarks(sim).filter(func(each: Building) -> bool: return each.kind == Defs.BULWARK)


## The men who put a watchtower up stay to keep watch in it: as many as there are matchlocks for, and would bear them.
static func take_post(sim: Colony, tower: Building) -> void:
	var free := arms_for(sim, tower)
	for id in sim.workers_at(tower.id):
		if free > 0 and bears_arms(sim.settler_by_id(id)):
			free -= 1
		else:
			Crews.send_home(sim, sim.settler_by_id(id))
	tower.manned = sim.workers_at(tower.id).size()


static func bulwark_at(sim: Colony, cell: Vector2i) -> Building:
	var there := sim.building_at(cell)
	return there if there != null and there.kind == Defs.BULWARK else null


## Whoever is on guard and fit for it, at any of them, or only at those near a place.
static func guards(sim: Colony, near := Colony.NOWHERE, within := W.CALLED) -> Array[Settler]:
	var ids := bulwarks(sim).filter(func(each: Building) -> bool:
		return near == Colony.NOWHERE or WorldMap.distance(each.cell, near) <= within
	).map(func(each: Building) -> int: return each.id)
	if ids.is_empty():
		return []
	return sim.settlers.filter(func(each: Settler) -> bool: return ids.has(each.site) and can_fight(each))


static func guards_at(sim: Colony, cell: Vector2i) -> Array[Settler]:
	return guards(sim, cell, 0.5)


## Matchlocks that nobody at a bulwark has, but for those at `besides`.
static func arms_free(sim: Colony, besides: Building = null) -> int:
	if sim.picks_work:
		return sim.war.arms
	var ids := bulwarks(sim).map(func(each: Building) -> int: return each.id)
	var held := sim.settlers.filter(func(each: Settler) -> bool: return ids.has(each.site) and (besides == null or each.site != besides.id)).size()
	return maxi(0, sim.war.arms - held)


## Guns for the men at a bulwark or a watchtower. Where people choose their own work each of them has one, and only those who
## answer the alarm have to share what there is.
static func arms_for(sim: Colony, place: Building) -> int:
	return place.workers_full() if sim.picks_work else arms_free(sim, place)


## Whether men have been lost from a bulwark, or nobody was ever sent, and there are matchlocks for some.
static func wants_men(sim: Colony, bulwark: Building) -> bool:
	var there := sim.workers_at(bulwark.id).size()
	return bulwark.job() == Defs.Job.GUARD and not bulwark.closed and there < maxi(1, bulwark.manned) and arms_for(sim, bulwark) > there


## Whether there are matchlocks to be had where the alarm is: in the camp, or with the guards.
static func has_arms_near(sim: Colony, place: Vector2i) -> bool:
	return WorldMap.distance(Tasks.gathering_cell(sim), place) <= W.CALLED or not guards(sim, place).is_empty()


## Whether someone has a gun of his own with him, to hunt with or to watch the stores.
static func has_gun(settler: Settler) -> bool:
	return settler.tool == B.Good.MUSKET


static func can_fight(settler: Settler) -> bool:
	return bears_arms(settler) and settler.sick == 0 and not settler.is_starving() and not settler.refuses


## Whether anyone would ask it of them.
static func bears_arms(settler: Settler) -> bool:
	return not settler.is_woman and settler.skill != B.Skill.CHAPLAIN


## Everyone at the colony who could, the best first: guards, then the best trained, and those in good heart.
static func fighters(sim: Colony) -> Array[Settler]:
	var on_guard := guards(sim)
	var order := []
	for settler in sim.settlers:
		if settler.site >= 0 and can_fight(settler):
			order.append([0 if on_guard.has(settler) else 1, -Training.skill_of(sim, settler) - settler.morale / 2, settler.id])
	order.sort()
	var found: Array[Settler] = []
	for entry: Array in order:
		found.append(sim.settler_by_id(entry[2]))
	return found


## Where men stand at a bulwark, all of them: right behind it, where raiders can't walk to if there is such a side, and
## toward the camp. They are drawn up on it. NOWHERE if nobody can get there.
static func place_at(sim: Colony, cell: Vector2i) -> Vector2i:
	var land := Approach.lay(sim)
	var camp := Tasks.gathering_cell(sim)
	var best := Colony.NOWHERE
	var least := INF
	for step in Approach.ROUND:
		var spot := cell + step
		if not sim.map.is_walkable(spot) or not sim.map.reachable(camp, spot):
			continue
		var far := WorldMap.distance(spot, camp) + (0.0 if land.is_behind(spot) else 1000.0)
		if far < least:
			least = far
			best = spot
	return best


## Guards stay where they are, day and night.
static func find_guard_work(sim: Colony, settler: Settler, bulwark: Building) -> bool:
	var cell := place_at(sim, bulwark.cell)
	if cell == Colony.NOWHERE or not sim.map.reachable(settler.cell(), cell):
		return false
	settler.task = Settler.Task.GUARD
	settler.to_id = bulwark.id
	settler.target = cell
	settler.path = sim.map.find_path(settler.cell(), cell)
	return true


## Returns whether it is time to look round for something else to do.
static func stand_guard(settler: Settler) -> bool:
	settler.load += 1
	if settler.load < W.GUARD_STINT:
		return false
	settler.clear_task()
	return true


## They go to eat one at a time, so that a bulwark is never left empty for it.
static func must_stay(sim: Colony, settler: Settler) -> bool:
	if not sim.war.is_on or settler.site <= 0 or settler.is_starving():
		return false
	var site := sim.building_by_id(settler.site)
	if site == null or site.job() != Defs.Job.GUARD:
		return false
	return sim.settlers.any(func(each: Settler) -> bool: return each != settler and each.site == settler.site and each.task == Settler.Task.EAT)


## How well trained those who would fight are, out of 100.
static func average_skill(sim: Colony, those: Array[Settler] = fighters(sim).slice(0, sim.war.arms)) -> int:
	var total := 0
	for each in those:
		total += Training.skill_of(sim, each)
	return total / maxi(1, those.size())
