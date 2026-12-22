extends RefCounted
## Who works where: how many a place takes, who is best for it, and sending people
## there or letting them go. Nobody is taken off one job for another.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

const TOOL_NAMES := {B.Good.AXE: "axes", B.Good.HOOKS: "fish hooks", B.Good.MUSKET: "muskets"}


## How many of the people at a building are doing what.
static func work_under_way(sim: Colony, building: Building) -> Dictionary:
	var counts := {
		"building": 0, "digging": 0, "felling trees": 0, "cooking": 0, "fishing": 0,
		"planting": 0, "hoeing": 0, "picking corn": 0, "carrying": 0, "fetching tools": 0, "eating": 0,
		"waiting": 0, "refusing to work": 0,
	}
	for settler in sim.settlers:
		if settler.site != building.id:
			continue
		match settler.task:
			Settler.Task.BUILD:
				counts["digging" if building.is_field() else "building"] += 1
			Settler.Task.CHOP:
				counts["felling trees"] += 1
			Settler.Task.COOK:
				counts["cooking"] += 1
			Settler.Task.FISH:
				counts["fishing"] += 1
			Settler.Task.FARM:
				counts[Farming.farm_work(building)] += 1
			Settler.Task.HAUL:
				counts["fetching tools" if settler.to_id == Settler.TO_HAND else "carrying"] += 1
			Settler.Task.EAT:
				counts["eating"] += 1
			_:
				counts["refusing to work" if settler.refuses else "waiting"] += 1
	return counts


static func stage(sim: Colony, building: Building) -> Colony.Stage:
	if building.done:
		match building.job():
			Defs.Job.FELL:
				return Colony.Stage.FELL if Woodcutting.marked_count(sim, building.id) > 0 else Colony.Stage.DONE
			Defs.Job.COOK, Defs.Job.FISH:
				return Colony.Stage.TEND
			Defs.Job.MOVE:
				if building.emptying:
					return Colony.Stage.MOVE if building.slots_taken() > 0 else Colony.Stage.DONE
				# Everything else can go too, but only fresh food is worth asking people for.
				return Colony.Stage.MOVE if Hauling.fresh_to_move(sim) > 0 else Colony.Stage.DONE
			Defs.Job.FARM:
				var busy := building.crop.state != Crop.State.NONE or building.food() > 0
				busy = busy or (Farming.lacks_seed(sim, building) and Farming.seed_in_store(sim) > 0) or Farming.extra_seed(building) > 0
				return Colony.Stage.TEND if busy or Farming.can_plant(sim) else Colony.Stage.DONE
		return Colony.Stage.DONE
	return Colony.Stage.WORK if building.work < building.work_allowed() else Colony.Stage.TIMBER


## The most people that can be sent to a building now. Some places need a tool for each.
static func workers_max(sim: Colony, building: Building) -> int:
	var most := building.workers_full()
	var tool := Tools.needed_at(building)
	return most if tool == B.Good.NONE else clampi(Tools.spare(sim, tool, building), 0, most)


## Whether someone can be given a job at a building. Nobody is taken off one job
## for another: they have to be idle first.
static func is_free_for(settler: Settler, building: Building) -> bool:
	return settler.is_idle() or settler.site == building.id


## How many people are missing from somewhere that should have a set number.
static func people_short(sim: Colony, building: Building) -> int:
	if building.crew_varies() or not building.takes_workers() or stage(sim, building) == Colony.Stage.DONE:
		return 0
	return maxi(0, workers_max(sim, building) - sim.workers_at(building.id).size())


## How many people the player is to choose for a building: all it takes to start
## it, or as many of those as there are once it has been started.
static func crew_to_choose(sim: Colony, building: Building) -> int:
	if sim.building_by_id(building.id) == null:
		return building.workers_full()
	return mini(workers_max(sim, building), sim.workers_at(building.id).size() + sim.idle_count())


## Whether there is work here and nobody to do it, or some are missing and there
## are idle people who could take their place.
static func needs_people(sim: Colony, building: Building) -> bool:
	if not building.takes_workers() or stage(sim, building) == Colony.Stage.DONE or building.spent:
		return false
	return sim.workers_at(building.id).is_empty() or (people_short(sim, building) > 0 and sim.idle_count() > 0)


## Everyone, with those the player is likeliest to want for a building first:
## the people there now, then the idle, then those busy elsewhere. Within each,
## the right skill comes first, then people skilled at something else, then
## anyone who can't stand this kind of work, and anyone starving.
static func candidates(sim: Colony, building: Building) -> Array[int]:
	var right: B.Skill = building.def()["skill"]
	var order := []
	for settler in sim.settlers:
		var place := 1 if settler.is_idle() else 2
		if settler.site == building.id:
			place = 0
		var fit := 1 if settler.skill == B.Skill.NONE else 2
		if settler.skill == right:
			fit = 0
		if settler.dislikes(building.work_kind()):
			fit += 3
		if settler.is_starving():
			fit += 6
		order.append([place, fit, settler.name, settler.id])
	order.sort()
	var ids: Array[int] = []
	for entry: Array in order:
		ids.append(entry[3])
	return ids


## The best people for a building who wouldn't have to leave other work, as many
## as it takes. Those who would hate it only go if there is nobody else.
static func suggest_workers(sim: Colony, building: Building) -> Array[int]:
	var free := candidates(sim, building).filter(func(id: int) -> bool:
		return is_free_for(sim.settler_by_id(id), building)
	)
	return free.slice(0, workers_max(sim, building))


## Why these people can't be sent to a building, or "" if they can.
static func workers_problem(sim: Colony, building: Building, workers: Array[int]) -> String:
	# What has been started goes on with whoever there is.
	var fewest := building.workers_fewest() if sim.building_by_id(building.id) == null else 1
	var tool := Tools.needed_at(building)
	if tool != B.Good.NONE and Tools.spare(sim, tool, building) < fewest:
		return "You need %d %s for this, and have %d free." % [
			fewest, TOOL_NAMES[tool], maxi(0, Tools.spare(sim, tool, building))
		]
	if workers.size() < fewest:
		var idle := sim.idle_count()
		if idle + sim.workers_at(building.id).size() < fewest:
			return "Only %d %s idle, and this takes %d. Free some up first." % [
				idle, "person is" if idle == 1 else "people are", fewest
			]
		if fewest == 1:
			return "Choose someone to work here."
		if building.crew_varies():
			return "Choose at least %d people." % fewest
		return "Choose %d people to work here." % fewest
	for id in workers:
		var settler := sim.settler_by_id(id)
		if settler == null or settler.site < 0:
			return "Some of those people are off exploring."
		if settler.sick > 0:
			return "%s is sick." % settler.name
		if not is_free_for(settler, building):
			return "%s already has a job at the %s." % [
				settler.name, sim.building_by_id(settler.site).title().to_lower()
			]
	if workers.size() > building.workers_full():
		return "There's only room for %d people." % building.workers_full()
	if workers.size() > workers_max(sim, building):
		return "There aren't enough %s for everyone." % TOOL_NAMES[tool]
	return ""


## Sets exactly who is at a building.
static func send_workers(sim: Colony, id: int, workers: Array[int]) -> String:
	var building := sim.building_by_id(id)
	if building == null or not building.takes_workers():
		return "There's no work to do there."
	if not workers.is_empty():
		var problem := workers_problem(sim, building, workers)
		var is_done := stage(sim, building) == Colony.Stage.DONE
		var is_moved := is_done and (building.emptying or Hauling.to_move(sim) == Vector2i.ZERO)
		if problem == "" and building.job() == Defs.Job.MOVE and is_moved:
			problem = "There's nothing to move, or no storehouse with room for it."
		if problem == "" and building.job() == Defs.Job.FARM and is_done:
			problem = "There's nothing to do here until %s." % Calendar.day_text(B.PLANT_FROM)
		if problem != "":
			return problem
	for settler in sim.settlers:
		var wanted := workers.has(settler.id)
		if settler.site == id and not wanted:
			send_home(settler)
		elif settler.site != id and wanted:
			send_home(settler)
			settler.site = id
	sim.revision += 1
	return ""


## Sends up to `count` idle people to take the places of some who have fallen sick or
## died, the likeliest first, so that the player needn't. Nobody is made to do what they
## can't stand, and nobody starving goes: those the player has to choose.
static func fill_in(sim: Colony, building: Building, count: int) -> void:
	if building == null or building.spent or building.emptying or not building.takes_workers():
		return
	if stage(sim, building) == Colony.Stage.DONE:
		return
	count = mini(count, workers_max(sim, building) - sim.workers_at(building.id).size())
	if count <= 0 or sim.idle_count() == 0:
		return
	for id in candidates(sim, building):
		var settler := sim.settler_by_id(id)
		if count <= 0:
			break
		if settler.is_idle() and not settler.is_starving() and not settler.dislikes(building.work_kind()):
			send_home(settler)
			settler.site = building.id
			count -= 1
	sim.revision += 1


## How many who worked at a building are away from it sick.
static func sick_from(sim: Colony, building: Building) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.sick > 0 and each.was_at == building.id).size()


## Once a day: anyone who has become idle takes the place of someone who is still sick.
static func cover_for_the_sick(sim: Colony) -> void:
	for building in sim.buildings:
		var away := sick_from(sim, building)
		if away > 0:
			fill_in(sim, building, mini(away, people_short(sim, building)))


static func free_people(sim: Colony, people: Array[int]) -> String:
	var freed := 0
	for settler in sim.settlers:
		if settler.site > 0 and people.has(settler.id):
			send_home(settler)
			freed += 1
	sim.revision += 1
	return "" if freed > 0 else "They're idle already, or off exploring."


## Takes someone off their site. If they are carrying something or fetching it,
## they finish that first.
static func send_home(settler: Settler) -> void:
	settler.site = 0
	if settler.task != Settler.Task.HAUL:
		settler.clear_task()


## Lets everyone at a building go.
static func release(sim: Colony, building: Building) -> void:
	for settler in sim.settlers:
		if settler.site == building.id:
			send_home(settler)
