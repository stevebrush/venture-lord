extends RefCounted
## The danger on the way to the water. A few men wait in the trees for whoever carries it, where there is nobody with a
## gun to see them. A wall or a manned bulwark or watchtower keeps the ground round it safe, so the way can be guarded
## from end to end, or partly, or left to luck. They come often while there is war, seldom in an uneasy peace, and
## never from people who like the colony well enough. See fighting.gd for what happens then.

const Approach := preload("res://scripts/sim/approach.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Town := preload("res://scripts/sim/town.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


## Whether anyone here could be shot at out of the grass: far from the middle of things, not behind a wall, and with no
## guards near. `planned` is a watchtower to count as if it were up and manned.
static func is_open(sim: Colony, cell: Vector2i, planned: Building = null) -> bool:
	return not open_part(sim, [cell] as Array[Vector2i], planned).is_empty()


## The cells of a way that are like that.
static func open_part(sim: Colony, way: Array[Vector2i], planned: Building = null) -> Array[Vector2i]:
	var home := Fighting.middle(sim)
	var land := Approach.lay(sim)
	var posts := Militia.bulwarks(sim).filter(func(each: Building) -> bool: return not sim.workers_at(each.id).is_empty())
	if planned != null:
		posts.append(planned)
	return way.filter(func(cell: Vector2i) -> bool:
		return WorldMap.distance(cell, home) >= W.SNIPE_FAR and not land.is_behind(cell) and not posts.any(func(post: Building) -> bool:
			return WorldMap.distance(post.cell, cell) <= W.GUARDS_COVER
		)
	)


## Whether there is anyone who might ever do it.
static func is_possible(sim: Colony) -> bool:
	return sim.war.is_on and Town.stands(sim)


## Percent a day that some of them lie in wait, wherever they can.
static func odds(sim: Colony) -> int:
	if not is_possible(sim):
		return 0
	if War.is_at_war(sim):
		return W.AMBUSH_AT_WAR if sim.war.attacks > 0 else 0  # They say nothing of it before the first attack.
	if not sim.neighbors.is_met or sim.neighbors.is_about():
		return 0
	return clampi((W.AMBUSH_BELOW - sim.neighbors.regard + 2) / 3, 0, W.AMBUSH_MOST)


## Those with water to carry, going or coming, who are out in the open now.
static func exposed(sim: Colony) -> Array[Settler]:
	return sim.settlers.filter(func(each: Settler) -> bool:
		if each.task != Settler.Task.HAUL or each.site <= 0:
			return false
		var site := sim.building_by_id(each.site)
		return site != null and site.job() == Defs.Job.WATER and is_open(sim, each.cell())
	)


## Once a day. With half of the people who carry it in the open, it is half as likely. Returns whether there is a fight.
static func new_day(sim: Colony) -> bool:
	var percent := odds(sim)
	if percent == 0:
		return false
	var out := exposed(sim)
	if out.is_empty():
		return false
	var carrying := sim.settlers.filter(func(each: Settler) -> bool: return each.site == out[0].site and each.task == Settler.Task.HAUL).size()
	if sim.rng.randi_range(1, 100) > maxi(1, percent * out.size() / maxi(1, carrying)):
		return false
	Fighting.creep_up(sim, out[sim.rng.randi_range(0, out.size() - 1)], true)
	return sim.war.battle != null
