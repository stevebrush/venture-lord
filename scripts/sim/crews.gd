extends RefCounted
## Who works where: how many a place takes, who is best for it, and sending people
## there or letting them go. Nobody is taken off one job for another.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const B := preload("res://scripts/sim/balance.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Households := preload("res://scripts/sim/households.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Water := preload("res://scripts/sim/water.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")

const MENS_WORK: Array[Defs.Work] = [Defs.Work.FELLING, Defs.Work.HUNTING]  ## Nothing says that women did these.

const TOOL_NAMES := {B.Good.AXE: "axes", B.Good.HOOKS: "fish hooks", B.Good.MUSKET: "fowling pieces"}


## How many of the people at a building are doing what.
static func work_under_way(sim: Colony, building: Building) -> Dictionary:
	var counts := {
		"building": 0, "taking it down": 0, "digging": 0, "felling trees": 0, "cooking": 0, "smoking": 0, "coopering": 0, "digging for gold": 0, "splitting": 0, "mending": 0, "nursing": 0, "brewing": 0, "burning tar": 0, "digging up stumps": 0, "serving": 0, "minding the hogs": 0, "setting up the pins": 0, "taking a break": 0, "in the sick house": 0, "fishing": 0, "hunting": 0, "on watch": 0, "on guard": 0, "drilling": 0, "reading prayers": 0,
		"planting": 0, "hoeing": 0, "picking": 0, "carrying": 0, "fetching tools": 0, "eating": 0,
		"sick": 0, "waiting": 0, "refusing to work": 0,
	}
	for settler in sim.settlers:
		if settler.site != building.id:
			continue
		match settler.task:
			Settler.Task.BUILD:
				counts["taking it down" if building.dismantling else ("digging" if building.is_field() else "building")] += 1
			Settler.Task.CHOP:
				counts["felling trees"] += 1
			Settler.Task.COOK:
				counts["cooking"] += 1
			Settler.Task.SMOKE:
				counts["smoking"] += 1
			Settler.Task.TAR:
				counts["burning tar"] += 1
			Settler.Task.GRUB:
				counts["digging up stumps"] += 1
			Settler.Task.COOPER:
				counts["coopering"] += 1
			Settler.Task.DIG:
				counts["digging for gold"] += 1
			Settler.Task.SPLIT:
				counts["splitting"] += 1
			Settler.Task.FISH:
				counts["fishing"] += 1
			Settler.Task.HUNT:
				counts["hunting"] += 1
			Settler.Task.PATROL:
				counts["on watch"] += 1
			Settler.Task.GUARD:
				counts["on guard"] += 1
			Settler.Task.DRILL:
				counts["drilling"] += 1
			Settler.Task.FARM:
				counts[Farming.farm_work(building)] += 1
			Settler.Task.HAUL:
				counts["fetching tools" if settler.to_id == Settler.TO_HAND else "carrying"] += 1
			Settler.Task.MEND:
				counts["mending"] += 1
			Settler.Task.BREW:
				counts["brewing"] += 1
			Settler.Task.VISIT:
				counts["in the sick house" if settler.sick > 0 else "taking a break"] += 1
			Settler.Task.EAT:
				counts["eating"] += 1
			_:
				var tends: String = {Defs.Job.SERVE: "reading prayers", Defs.Job.NURSE: "nursing", Defs.Job.BREW: "serving", Defs.Job.HERD: "minding the hogs", Defs.Job.PINS: "setting up the pins"}.get(building.job(), "")
				counts["refusing to work" if settler.refuses else (tends if tends != "" and (settler.sick == 0 or tends == "reading prayers") else ("sick" if settler.sick > 0 else "waiting"))] += 1
	return counts


static func stage(sim: Colony, building: Building) -> Colony.Stage:
	if building.dismantling:
		return Colony.Stage.MOVE
	if building.is_ruin():
		return Colony.Stage.MOVE if building.holds_anything() else Colony.Stage.DONE
	if building.done:
		match building.job():
			Defs.Job.FELL:
				return Colony.Stage.FELL if Woodcutting.has_trees(sim, building) else Colony.Stage.DONE
			Defs.Job.COOK, Defs.Job.FISH, Defs.Job.HUNT, Defs.Job.SMOKE, Defs.Job.COOPER, Defs.Job.PATROL, Defs.Job.SERVE, Defs.Job.SPLIT, Defs.Job.BOARD, Defs.Job.GUARD, Defs.Job.WATER, Defs.Job.NURSE, Defs.Job.MEND, Defs.Job.BREW, Defs.Job.HERD, Defs.Job.PINS, Defs.Job.TAR:
				return Colony.Stage.TEND
			Defs.Job.BURY:
				return Colony.Stage.TEND if not sim.bodies.is_empty() and Burial.has_room(building) else Colony.Stage.DONE
			Defs.Job.DIG:
				return Colony.Stage.TEND if Lading.takes_ore(sim) else Colony.Stage.DONE
			Defs.Job.MOVE:
				if building.emptying:
					return Colony.Stage.MOVE if building.slots_taken() > 0 else Colony.Stage.DONE
				# Everything else can go too, but only fresh food is worth asking people for.
				return Colony.Stage.MOVE if Hauling.fresh_to_move(sim, building) > 0 else Colony.Stage.DONE
			Defs.Job.FARM when sim.picks_work:
				return Colony.Stage.TEND if Crops.wants_people(sim, building) else Colony.Stage.DONE
			Defs.Job.FARM:
				var busy := building.crop.state != Crop.State.NONE or building.food() > 0
				busy = busy or (Farming.lacks_seed(sim, building) and Farming.seed_in_store(sim) > 0) or Farming.extra_seed(building) > 0
				return Colony.Stage.TEND if busy or Farming.can_plant(sim) else Colony.Stage.DONE
		return Colony.Stage.DONE
	if building.kind == Defs.PALISADE:
		return Colony.Stage.WORK if Palisade.can_work(sim, building) else Colony.Stage.TIMBER
	return Colony.Stage.WORK if building.work < building.work_allowed() else Colony.Stage.TIMBER


## The most people that can be sent to a building now. Some places need a tool for each.
static func workers_max(sim: Colony, building: Building) -> int:
	var most := building.workers_full()
	if Burial.is_full(building):
		return 0
	if building.job() == Defs.Job.GUARD:
		return clampi(Militia.arms_for(sim, building), 0, most)
	var tool := Tools.needed_at(sim, building)
	return most if tool == B.Good.NONE else clampi(Tools.spare(sim, tool, building), 0, most)


## Whether someone can be given a job at a building. Nobody is taken off one job
## for another: they have to be idle first.
static func is_free_for(settler: Settler, building: Building) -> bool:
	return settler.is_idle() or settler.site == building.id


## Those with work that nobody sends them to: women who keep house. They aren't idle, but can
## be sent anywhere, like the idle.
static func own_work(sim: Colony) -> Dictionary[int, bool]:
	var found: Dictionary[int, bool] = {}
	for id in Households.keepers(sim):
		found[id] = true
	return found


static func has_own_work(sim: Colony, settler: Settler) -> bool:
	return Households.keeps_house(sim, settler)


## How many people are missing from somewhere that should have a set number, from the
## fewest it takes, or from the fewer that the player has chosen.
static func people_short(sim: Colony, building: Building) -> int:
	if sim.picks_work or not building.takes_workers() or stage(sim, building) == Colony.Stage.DONE:
		return 0
	if building.dismantling:  # However many there are can do it.
		return 0 if not sim.workers_at(building.id).is_empty() else 1
	var wanted := mini(workers_max(sim, building), building.workers_fewest())
	if building.fewer > 0:
		wanted = mini(wanted, building.fewer)
	return maxi(0, wanted - sim.workers_at(building.id).size())


## How many people the player is to choose for a building: all it takes to start
## it, or as many of those as there are once it has been started.
static func crew_to_choose(sim: Colony, building: Building) -> int:
	if sim.building_by_id(building.id) == null:
		return building.workers_full()
	return mini(workers_max(sim, building), sim.workers_at(building.id).size() + sim.free_count())


## Whether there is work here and nobody to do it, or some are missing and there
## are idle people who could take their place.
static func needs_people(sim: Colony, building: Building) -> bool:
	if Staff.is_place(sim, building):
		return not building.was_staffed and not building.broken and sim.workers_at(building.id).is_empty()
	if sim.picks_work:
		return building.missed >= Choosing.MISSED and Choosing.is_wanted(sim, building) and sim.workers_at(building.id).is_empty()
	if building.job() == Defs.Job.GUARD:
		return Militia.wants_men(sim, building)
	if not has_use_for_people(sim, building):
		return false
	return sim.workers_at(building.id).is_empty() or (people_short(sim, building) > 0 and sim.idle_count() > 0)


## How many people are gone from somewhere, of those the player sent there or of the fewest it takes.
static func vacancies(sim: Colony, building: Building) -> int:
	if building.closed or building.job() == Defs.Job.MOVE or not has_use_for_people(sim, building):
		return 0
	var there := sim.workers_at(building.id).size()
	var lost := mini(workers_max(sim, building), building.manned) - there
	if building.job() == Defs.Job.GUARD:  # Nobody takes up a gun where the player sent no one.
		return maxi(0, lost)
	return maxi(people_short(sim, building), lost)


## The idle who would go to work somewhere by themselves, the best first. Nobody goes to work they can't stand, and those
## in low spirits only go while whoever does not work shall not eat.
static func willing(sim: Colony, building: Building) -> Array[int]:
	var able := able_to_carry(sim)
	return candidates(sim, building).filter(func(id: int) -> bool:
		var settler := sim.settler_by_id(id)
		return able.has(id) and settler.sick == 0 and not settler.dislikes(building.work_kind()) and (sim.no_work_no_food or settler.morale >= B.WILLING_FROM)
	)


## News of somewhere that has lost someone, if nobody will take their place and it has come down to
## half of its people or to none.
static func tell_of_loss(sim: Colony, building: Building) -> void:
	if building == null or sim.picks_work or not willing(sim, building).is_empty() or vacancies(sim, building) == 0:
		return
	var left := sim.workers_at(building.id).size()
	if left == 0 or left == building.manned / 2:
		sim.tell({"kind": "short_handed", "name": building.title(), "left": left, "of": maxi(building.manned, building.workers_fewest())}, building)


## Once a day the idle go wherever people are missing, the cooks' places first and then where food is
## had. They leave alone what the player has sent people home from.
static func fill_places(sim: Colony) -> void:
	if sim.picks_work:
		return  # See choosing.gd.
	const FIRST: Array[Defs.Job] = [Defs.Job.COOK, Defs.Job.WATER, Defs.Job.FARM, Defs.Job.FISH, Defs.Job.HUNT]
	var places := sim.buildings.filter(func(each: Building) -> bool: return vacancies(sim, each) > 0)
	places.sort_custom(func(a: Building, b: Building) -> bool:
		var ranks := [FIRST.find(a.job()), FIRST.find(b.job())].map(func(at: int) -> int: return at if at >= 0 else FIRST.size())
		return ranks[0] < ranks[1] or (ranks[0] == ranks[1] and a.id < b.id)
	)
	for place: Building in places:
		var found := willing(sim, place).slice(0, vacancies(sim, place))
		if not found.is_empty():
			var meant := [place.fewer, place.manned]
			send_workers(sim, place.id, sim.workers_at(place.id) + found)
			place.fewer = meant[0]  # It is still the player who says how many.
			place.manned = maxi(meant[1], place.manned)


## Whether there is anything for people to do somewhere that is worth asking them for.
static func has_use_for_people(sim: Colony, building: Building) -> bool:
	if building.job() == Defs.Job.BOARD and building.renewing:
		return true
	if not building.takes_workers() or stage(sim, building) == Colony.Stage.DONE or building.spent:
		return false
	if building.done and building.kind == Defs.OUTPOST and not (sim.picks_work and building.emptying):
		return false  # What is there can stay there.
	if Kitchens.is_redundant(sim, building):
		return false
	if building.job() == Defs.Job.WATER and sim.workers_at(building.id).is_empty() and Water.shore_water(sim) < B.Water.FOUL:
		return false  # Nobody has to carry any while the river is fit to drink.
	return building.job() != Defs.Job.SMOKE or not Smoking.has_nothing(sim, building)


## Everyone, with those the player is likeliest to want for a building first:
## the people there now, then the idle, then those with work of their own, then those
## busy elsewhere. Women are the last of the idle to be sent to fell trees or hunt.
## Within each, the right skill comes first, then those who would like it and laborers, then
## gentlemen if it is hard labor, then people skilled at something else, then anyone who can't
## stand this kind of work, and anyone starving.
static func candidates(sim: Colony, building: Building) -> Array[int]:
	var right: B.Skill = building.skill()
	var order := []
	var busy := own_work(sim)
	var is_mens := building.work_kind() in MENS_WORK
	var is_hard := building.work_kind() in Defs.HARD_LABOR
	for settler in sim.settlers:
		if building.job() == Defs.Job.GUARD and not Militia.bears_arms(settler):
			continue
		var place := 4
		if settler.is_idle():
			place = 3 if busy.has(settler.id) else (2 if settler.is_woman and is_mens else 1)
		if settler.site == building.id:
			place = 0
		var fit := 2 if settler.skill == B.Skill.NONE else 4
		var is_likely := building.work_kind() != Defs.Work.NONE and settler.prefers() == building.work_kind()
		if is_hard and settler.trade == Planters.IDLE_HANDS:
			fit = 3
		elif is_likely or (is_hard and settler.trade == Planters.OUTDOORS and settler.skill == B.Skill.NONE):
			fit = 1
		if settler.skill == right and right != B.Skill.NONE:
			fit = 0
		if settler.dislikes(building.work_kind()):
			fit += 5
		if settler.is_starving():
			fit += 10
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
	var most := workers_max(sim, building)
	return free.slice(0, most if building.fewer == 0 else mini(most, building.fewer))


## Why these people can't be sent to a building, or "" if they can.
static func workers_problem(sim: Colony, building: Building, workers: Array[int]) -> String:
	# What has been started goes on with whoever there is.
	var fewest := building.workers_fewest() if sim.building_by_id(building.id) == null else 1
	var tool := Tools.needed_at(sim, building)
	if tool != B.Good.NONE and Tools.spare(sim, tool, building) < fewest:
		return "You need %d %s for this, and have %d free." % [
			fewest, TOOL_NAMES[tool], maxi(0, Tools.spare(sim, tool, building))
		]
	if workers.size() < fewest:
		var idle := sim.free_count()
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
		if building.job() == Defs.Job.GUARD and not Militia.bears_arms(settler):
			return "%s doesn't bear arms." % settler.name
		if settler.sick > 0 and settler.site != building.id:
			return "%s is sick." % settler.name
		if not is_free_for(settler, building):
			return "%s already has a job at the %s." % [
				settler.name, sim.building_by_id(settler.site).title().to_lower()
			]
	if workers.size() > building.workers_full():
		return "There's only room for %d people." % building.workers_full()
	if building.job() == Defs.Job.GUARD and workers.size() > workers_max(sim, building):
		return "You don't have enough matchlocks for so many."
	if workers.size() > workers_max(sim, building):
		return "There aren't enough %s for everyone." % TOOL_NAMES[tool]
	return ""


## Sets exactly who is at a building.
static func send_workers(sim: Colony, id: int, workers: Array[int]) -> String:
	var building := sim.building_by_id(id)
	if building == null or not building.takes_workers():
		return "There's no work to do there."
	if not workers.is_empty() and Burial.is_full(building):
		return "There is no room for more graves there."
	if building.spent and not workers.is_empty():
		return "There's nothing to hunt there for now." if building.kind == Defs.HUNTING_CAMP else "There's nothing to catch there for now."
	if not workers.is_empty():
		var problem := workers_problem(sim, building, workers)
		var is_done := stage(sim, building) == Colony.Stage.DONE
		var is_moved := is_done and (building.emptying or Hauling.to_move(sim, building) == Vector2i.ZERO)
		if problem == "" and building.job() == Defs.Job.MOVE and is_moved:
			problem = "There's nothing to move, or no storehouse with room for it."
		if problem == "" and building.job() == Defs.Job.FARM and is_done:
			problem = "There's nothing to do here until %s." % Calendar.day_text(B.PLANT_FROM)
		if problem != "":
			return problem
	# Fewer than it takes, when there were more to be had, is how the player wants it.
	var is_fewer := not workers.is_empty() and workers.size() < mini(building.workers_fewest(), crew_to_choose(sim, building))
	building.fewer = workers.size() if is_fewer else 0
	building.closed = workers.is_empty()
	building.manned = workers.size()
	for settler in sim.settlers:
		var wanted := workers.has(settler.id)
		if settler.site == id and not wanted:
			send_home(sim, settler)
		elif settler.site != id and wanted:
			send_home(sim, settler)
			settler.site = id
	sim.revision += 1
	return ""


## Everyone who could drop what they are doing to carry things: the idle, but for those
## who refuse to work. Houses are still kept, and the chapel served.
static func able_to_carry(sim: Colony) -> Array[int]:
	var ids: Array[int] = []
	var busy := own_work(sim)
	for settler in sim.settlers:
		if settler.is_idle() and not settler.refuses and not busy.has(settler.id):
			ids.append(settler.id)
	return ids


## Whether someone could be called on to go exploring or to march: the idle, and where people choose their own work,
## whoever isn't cooking or on guard.
static func can_be_called(sim: Colony, settler: Settler) -> bool:
	if settler.is_idle():
		return true
	var site := sim.building_by_id(settler.site)
	return (
		sim.picks_work and site != null and not Homesteads.is_one(site) and not Staff.is_place(sim, site) and settler.sick == 0 and not settler.refuses and settler.carrying == B.Good.NONE
		and site.job() not in [Defs.Job.COOK, Defs.Job.GUARD, Defs.Job.BURY]
	)


## Sends everyone who can carry to empty a place, on top of whoever is at it already.
static func move_goods(sim: Colony, id: int) -> String:
	var place := sim.building_by_id(id)
	if place == null or not place.done or place.kind not in [Defs.LANDING, Defs.OUTPOST, Defs.STOREHOUSE]:
		return "There's nothing to move there."
	if sim.picks_work:
		place.closed = false
		place.emptying = place.kind != Defs.LANDING
		Choosing.look_round(sim)
		sim.revision += 1
		return ""
	var able := able_to_carry(sim)
	if able.is_empty():
		return "Nobody is idle to move it."
	var was_emptying := place.emptying
	if place.kind == Defs.STOREHOUSE:
		place.emptying = true
	var problem := send_workers(sim, id, sim.workers_at(id) + able)
	if problem != "":
		place.emptying = was_emptying
	return problem


## How many of the people at a building are sick. They stay, and get little done.
static func sick_at(sim: Colony, building: Building) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.sick > 0 and each.site == building.id).size()


static func free_people(sim: Colony, people: Array[int]) -> String:
	var freed := 0
	var left: Dictionary[int, bool] = {}
	for settler in sim.settlers:
		if settler.site > 0 and people.has(settler.id):
			left[settler.site] = true
			send_home(sim, settler)
			freed += 1
	for id in left:
		sim.building_by_id(id).manned = sim.workers_at(id).size()
		sim.building_by_id(id).closed = sim.workers_at(id).is_empty()
	sim.revision += 1
	return "" if freed > 0 else "They're idle already, or off exploring."


## Takes someone off their site. If they are carrying something or fetching it, they
## finish that first, and a thief eats what he has stolen. The dead are put down.
static func send_home(sim: Colony, settler: Settler) -> void:
	settler.site = 0
	Burial.put_down(sim, settler)
	if settler.task != Settler.Task.HAUL and settler.carrying == B.Good.NONE:
		settler.clear_task()


## Lets everyone at a building go.
static func release(sim: Colony, building: Building) -> void:
	for settler in sim.settlers:
		if settler.site == building.id:
			send_home(sim, settler)
