extends RefCounted
## What each settler does from one tick to the next: choosing something to do, walking
## there, and passing the time when there is nothing. The work itself is in the file
## for that kind of work.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Camp := preload("res://scripts/sim/camp.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farming := preload("res://scripts/sim/farming.gd")
const Fishing := preload("res://scripts/sim/fishing.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Households := preload("res://scripts/sim/households.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Mining := preload("res://scripts/sim/mining.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const NinePins := preload("res://scripts/sim/nine_pins.gd")
const Footfall := preload("res://scripts/sim/footfall.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Staff := preload("res://scripts/sim/staff.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const War := preload("res://scripts/sim/war.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Burial := preload("res://scripts/sim/burial.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")

const WAITING_REACH := 6.0  ## How far from their site people will stand about.
## What is put down when the Sabbath begins, unless they have something in their hands
## to take where it is going.
const LABOR: Array[Settler.Task] = [Settler.Task.CHOP, Settler.Task.HAUL, Settler.Task.BUILD, Settler.Task.FISH, Settler.Task.FARM, Settler.Task.BURY, Settler.Task.HUNT, Settler.Task.SPLIT, Settler.Task.MEND, Settler.Task.GRUB, Settler.Task.ROAD]


## Has someone in a field move along to another part of it every so often.
static func end_stint(settler: Settler, length: int) -> void:
	if settler.wait == 0:
		settler.wait = length
	settler.wait -= 1
	if settler.wait == 0:
		settler.clear_task()


## The sick with no work keep to their bunkhouse or tent.
static func _rest(sim: Colony, settler: Settler) -> void:
	settler.clear_task()
	settler.wait = B.RETRY_TICKS * 2
	_retire(sim, settler)


## How fast someone walks, as a percentage: sick people are slow, and so is everyone in snow.
static func _walks(sim: Colony, settler: Settler) -> int:
	var pace := B.SICK_WALKS if settler.sick > 0 else 100
	return pace * B.SNOW_WALKS / 100 if Winter.is_deep(sim) and not sim.map.roads.has(settler.cell()) else pace


static func update(sim: Colony, settler: Settler) -> void:
	if War.has_hold_of(sim, settler):
		return
	if settler.task == Settler.Task.DRILL and not Militia.is_drill_day(sim):
		settler.clear_task()
	if (sim.tick_count + settler.id) % B.THINKS_OF_FOOD == 0 and (Food.see_to_meal(sim, settler) or Needs.see_to(sim, settler)):
		return
	if not settler.path.is_empty():
		var was := settler.cell()
		settler.pos = sim.map.walk(settler.pos, settler.path, _walks(sim, settler))
		if sim.picks_work and settler.site >= 0 and settler.cell() != was:
			Footfall.tread(sim, settler.cell())
			Staff.tread(sim, settler)
			if not sim.wrecks.is_empty():
				Crime.notice(sim, settler)
		if settler.task == Settler.Task.DESERT and WorldMap.distance(settler.cell(), sim.map.landing) >= B.GONE_AT:
			Discipline.desert(sim, settler)
		return
	if settler.task == Settler.Task.NONE or settler.task == Settler.Task.WANDER:  # As most of the idle are.
		_look_for_work(sim, settler)
		return
	if not settler.is_working():
		_act(sim, settler)
		return
	if settler.task in LABOR and settler.carrying == B.Good.NONE and (_rests_today(sim, settler) or _drills_today(sim, settler)):
		give_up(sim, settler)
		return
	var pace := Morale.pace(sim, settler)
	if settler.task == Settler.Task.BUILD and sim.weather.raining:
		pace = pace * B.RAIN_BUILDS / 100
	settler.work_owed += pace
	while settler.work_owed >= 100:
		settler.work_owed -= 100
		if settler.is_working():
			_act(sim, settler)


## One tick of whatever someone is doing, now that they have got there.
static func _act(sim: Colony, settler: Settler) -> void:
	match settler.task:
		Settler.Task.CHOP:
			Woodcutting.chop(sim, settler)
		Settler.Task.HAUL:
			Hauling.haul(sim, settler)
		Settler.Task.BUILD:
			Construction.build(sim, settler)
		Settler.Task.COOK:
			Kitchens.cook(sim, settler)
		Settler.Task.FISH:
			Fishing.fish(sim, settler)
		Settler.Task.FARM:
			Farming.farm(sim, settler)
		Settler.Task.BURY:
			Burial.bury(sim, settler)
		Settler.Task.HUNT:
			Hunting.hunt(sim, settler)
		Settler.Task.SMOKE:
			Smoking.smoke(sim, settler)
		Settler.Task.COOPER:
			Coopering.work(sim, settler)
		Settler.Task.BREW:
			PublicHouse.brew(sim, settler)
		Settler.Task.TAR:
			Exports.burn(sim, settler)
		Settler.Task.GRUB:
			Exports.dig(sim, settler)
		Settler.Task.ROAD:
			Roads.lay(sim, settler)
		Settler.Task.DIG:
			Mining.dig(sim, settler)
		Settler.Task.SPLIT:
			Clapboard.split(sim, settler)
		Settler.Task.STEAL:
			Discipline.steal(sim, settler)
		Settler.Task.STOCKS:
			Discipline.sit_in_stocks(sim, settler)
		Settler.Task.PATROL:
			Discipline.patrol(sim, settler)
		Settler.Task.HERD:
			Hogs.mind(settler)
		Settler.Task.TEND:
			Homesteads.tend(settler)
		Settler.Task.DESERT:
			Discipline.desert(sim, settler)
		Settler.Task.GUARD:
			if Militia.stand_guard(settler):  # At once, or he would be seen to step down and up again.
				_look_for_work(sim, settler)
		Settler.Task.DRILL:
			Militia.drill(sim, settler)
		Settler.Task.EAT:
			Food.eat(sim, settler)
		Settler.Task.VISIT:
			Needs.stay(sim, settler)
		Settler.Task.MEND:
			Repairs.mend(sim, settler)
		Settler.Task.MARCH:
			pass  # See exploring.gd.
		_:
			_look_for_work(sim, settler)


static func _look_for_work(sim: Colony, settler: Settler) -> void:
	if settler.carrying != B.Good.NONE:  # Whatever they were taking it for is over.
		give_up(sim, settler)
		return
	if settler.wait > 0 and not _drills_today(sim, settler):
		settler.wait -= 1
		return
	if Food.see_to_meal(sim, settler):
		return
	if (settler.sick == 0 or settler.site > 0) and Tools.see_to(sim, settler):
		return
	if settler.site < 0:
		Exploring.muster(sim, settler)
		return
	if settler.sick > 0 and Needs.see_to(sim, settler):
		return
	if settler.sick > 0 and settler.site == 0:
		_rest(sim, settler)
		return
	if Hauling.even_out(sim, settler):
		return
	if not _rests_today(sim, settler) and Roads.find_work(sim, settler):
		return
	if Winter.fetch_wood(sim, settler) or Households.fill_loft(sim, settler):
		return
	if _drills_today(sim, settler) and Militia.fall_in(sim, settler):
		return
	if not _rests_today(sim, settler) and Food.pack_first(sim, settler):
		return
	var site := sim.building_by_id(settler.site)
	var rests := site != null and Worship.rests_from(sim, site)
	if site != null and not settler.refuses and not rests and _find_work_at(sim, settler, site):
		return
	settler.clear_task()
	if site == null or rests:
		settler.wait = sim.rng.randi_range(80, 400)
		var chapel := Worship.gathers_at(sim, settler)
		if chapel != Colony.NOWHERE:
			_stroll(sim, settler, chapel, 5)
		elif Households.keeps_house(sim, settler):
			_go_about_the_house(sim, settler)
		else:
			_retire(sim, settler)
	elif Homesteads.is_settled(sim, settler):
		settler.wait = B.RETRY_TICKS * 2
		_retire(sim, settler)
	else:
		settler.wait = B.RETRY_TICKS
		# Those with nothing to do for now wait by their own site, or inside.
		if sim.picks_work and site.done and (site.kind in Defs.INDOORS or Staff.is_place(sim, site)):
			var door := _cell_beside_building(sim, settler, site.id)
			if door != Colony.NOWHERE and not site.rect().grow(1).has_point(settler.cell()):
				settler.task = Settler.Task.WANDER
				settler.path = sim.map.find_path(settler.cell(), door)
		elif _is_crowded(sim, settler) or WorldMap.distance(settler.cell(), site.cell) > WAITING_REACH:
			_stroll(sim, settler, site.cell, 3)


## Whoever keeps house goes from one thing by its walls to the next.
static func _go_about_the_house(sim: Colony, settler: Settler) -> void:
	settler.wait = sim.rng.randi_range(15, 50)
	var beside := sim.map.cells_beside(sim.building_by_id(settler.home).rect())
	var spot: Vector2i = beside[sim.rng.randi_range(0, beside.size() - 1)] if not beside.is_empty() else settler.cell()
	if spot != settler.cell() and sim.map.reachable(settler.cell(), spot):
		settler.task = Settler.Task.WANDER
		settler.path = sim.map.find_path(settler.cell(), spot)


## Sends someone with nothing to do to their tent or home.
static func _retire(sim: Colony, settler: Settler) -> void:
	var around := _gathering_place(sim, settler)
	var bed := Camp.bed(sim, settler)
	if bed == Colony.NOWHERE or not sim.map.reachable(settler.cell(), bed):
		_stroll(sim, settler, around, 5)
	elif settler.cell() != bed:
		settler.task = Settler.Task.WANDER
		settler.path = sim.map.find_path(settler.cell(), bed)


static func _is_crowded(sim: Colony, settler: Settler) -> bool:
	for other in sim.settlers:
		if other != settler and other.pos == settler.pos:
			return true
	return false


static func _stroll(sim: Colony, settler: Settler, around: Vector2i, reach: int) -> void:
	var offset := Vector2i(sim.rng.randi_range(-reach, reach), sim.rng.randi_range(-reach, reach))
	var spot := around + offset
	var there := sim.building_at(spot)
	if there != null and there.is_field() and there.id != settler.site:
		return  # Nobody stands about in the corn.
	if sim.map.walled.has(spot):
		return
	if sim.map.is_walkable(spot) and sim.map.reachable(settler.cell(), spot):
		settler.task = Settler.Task.WANDER
		settler.path = sim.map.find_path(settler.cell(), spot)


static func _find_work_at(sim: Colony, settler: Settler, site: Building) -> bool:
	var claims := Claims.of(sim)
	if site.dismantling or site.is_ruin():
		return Dismantling.find_work(sim, settler, claims, site)
	if site.broken and Staff.is_place(sim, site):
		return false  # They wait until it is fixed.
	match site.job():
		Defs.Job.FELL:
			return Woodcutting.find_camp_work(sim, settler, claims, site)
		Defs.Job.COOK:
			return Kitchens.find_kitchen_work(sim, settler, claims, site)
		Defs.Job.FISH:
			return Fishing.find_fishing_work(sim, settler, claims, site)
		Defs.Job.MOVE:
			return Hauling.find_moving_work(sim, settler, claims, site)
		Defs.Job.FARM:
			return Farming.find_farm_work(sim, settler, claims, site)
		Defs.Job.BURY:
			if site.done:
				return Burial.find_work(sim, settler, site)
		Defs.Job.HUNT:
			if site.done:
				return Hunting.find_hunting_work(sim, settler, claims, site)
		Defs.Job.SMOKE:
			return Smoking.find_work(sim, settler, claims, site)
		Defs.Job.COOPER:
			return Coopering.find_work(sim, settler, claims, site)
		Defs.Job.DIG:
			return Mining.find_work(sim, settler, site)
		Defs.Job.SPLIT:
			return Clapboard.find_work(sim, settler, claims, site)
		Defs.Job.BOARD:
			return start_at(sim, settler, Settler.Task.BUILD, site.id)
		Defs.Job.PATROL:
			if site.done:
				return Discipline.find_patrol_work(sim, settler, site)
		Defs.Job.GUARD:
			return Militia.find_guard_work(sim, settler, site)
		Defs.Job.MEND:
			return Repairs.find_work(sim, settler, claims, site)
		Defs.Job.BREW:
			return PublicHouse.find_work(sim, settler, claims, site)
		Defs.Job.TAR:
			return Exports.find_work(sim, settler, claims, site)
		Defs.Job.HERD:
			return Hogs.find_work(sim, settler, site)
		Defs.Job.TEND:
			return Homesteads.find_work(sim, settler, site)
		Defs.Job.PINS:
			return site.done and NinePins.find_work(sim, settler, site)
		Defs.Job.NURSE:
			return false  # They are there, which is all it takes.
		Defs.Job.WATER:
			return WaterHouse.find_work(sim, settler, claims, site)
	if site.kind == Defs.PALISADE:
		return Palisade.find_work(sim, settler, claims, site)
	# All the lumber is carried there first, so that nobody walks over empty-handed and back.
	if Construction.find_timber_for(sim, settler, claims, site):
		return true
	return Crews.stage(sim, site) == Colony.Stage.WORK and start_at(sim, settler, Settler.Task.BUILD, site.id)


## Sends someone to do a job that is done beside a building.
static func start_at(sim: Colony, settler: Settler, task: Settler.Task, id: int) -> bool:
	settler.clear_task()
	settler.task = task
	settler.to_id = id
	return set_off(sim, settler)


## Plans the walk for the current part of a task. Drops the task if there is no
## way there.
static func set_off(sim: Colony, settler: Settler) -> bool:
	var here := settler.cell()
	var goal := settler.target
	match settler.task:
		Settler.Task.HAUL:
			if settler.carrying != B.Good.NONE:
				goal = _cell_beside_building(sim, settler, settler.to_id)
			elif settler.from_id != Settler.FROM_GROUND:
				goal = _cell_beside_building(sim, settler, settler.from_id)
		Settler.Task.BUILD, Settler.Task.COOK, Settler.Task.FISH, Settler.Task.FARM, Settler.Task.SMOKE, Settler.Task.COOPER, Settler.Task.DIG, Settler.Task.SPLIT, Settler.Task.MEND, Settler.Task.BREW, Settler.Task.TAR:
			var place := sim.building_by_id(settler.to_id)
			if place.is_field():
				goal = Farming.cell_in_field(sim, settler, place)
			elif place.kind == Defs.PALISADE and (settler.task == Settler.Task.MEND or place.renewing):
				goal = Repairs.wall_cell(sim, settler, place)
			elif place.kind == Defs.PALISADE:
				goal = Palisade.work_cell(sim, settler, place)
			else:
				goal = _cell_beside_building(sim, settler, settler.to_id)
		Settler.Task.EAT:
			goal = Food.seat(sim, settler, settler.to_id)
	if settler.task == Settler.Task.VISIT:
		goal = Needs.goal(sim, settler)
	if not sim.map.is_walkable(goal) or not sim.map.reachable(here, goal):
		give_up(sim, settler)
		return false
	settler.path = sim.map.find_path(here, goal)
	if settler.task in [Settler.Task.CHOP, Settler.Task.GRUB] and not settler.path.is_empty():
		settler.path.pop_back()  # Stand beside the tree, not under it.
	return true


## Where to stand to use a building. Builders line its border, spaced evenly, several to
## a cell if there are many.
static func _cell_beside_building(sim: Colony, settler: Settler, id: int) -> Vector2i:
	var here := settler.cell()
	var spots: Array[Vector2i] = []
	for spot in sim.map.cells_beside(sim.building_by_id(id).rect()):
		if sim.map.reachable(here, spot):
			spots.append(spot)
	if spots.is_empty():
		return Colony.NOWHERE
	if settler.task == Settler.Task.BUILD:
		var rect := sim.building_by_id(id).rect()
		var middle := Vector2(rect.position) + Vector2(rect.size - Vector2i.ONE) / 2.0
		spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
			return (Vector2(a) - middle).angle() < (Vector2(b) - middle).angle()
		)
		var crew := sim.workers_at(id)
		return spots[maxi(0, crew.find(settler.id)) * spots.size() / maxi(1, crew.size())]
	if settler.task != Settler.Task.HAUL:
		return spots[settler.id % spots.size()]
	var best := spots[0]
	for spot in spots:
		if WorldMap.distance(here, spot) < WorldMap.distance(here, best):
			best = spot
	return best


static func replan(sim: Colony, settler: Settler) -> void:
	if settler.site < 0:
		Exploring.replan(sim, settler)
	elif settler.is_busy():
		set_off(sim, settler)
	else:
		settler.clear_task()


## Drops the task, and puts down whatever was being carried.
## Whether someone stops what they are doing because the Sabbath has begun.
static func _rests_today(sim: Colony, settler: Settler) -> bool:
	if not sim.keeps_sabbath or not Worship.is_sabbath(sim):
		return false
	var site := sim.building_by_id(settler.site)
	return site != null and Worship.rests_from(sim, site)


## Whether they are called out to drill today, and not kept at something that can't wait.
static func _drills_today(sim: Colony, settler: Settler) -> bool:
	if not sim.war.drills or not Militia.is_drill_day(sim) or not Militia.can_drill(sim, settler):
		return false
	var site := sim.building_by_id(settler.site)
	return site != null and site.job() == Defs.Job.GUARD


static func give_up(sim: Colony, settler: Settler) -> void:
	Burial.put_down(sim, settler)
	if settler.carrying != B.Good.NONE:
		if settler.carrying not in [B.Good.WATER, B.Good.STUMP]:  # That just runs away, and nobody else wants a stump.
			Hauling.add_pile(sim, settler.cell(), settler.carrying, settler.load)
		settler.carrying = B.Good.NONE
	settler.clear_task()
	settler.wait = B.RETRY_TICKS


## Where someone idle has their tent: around a storehouse, with as many people at each,
## or at the landing place until there is one.
static func _gathering_place(sim: Colony, settler: Settler) -> Vector2i:
	var counts: Dictionary[int, int] = {}
	for building in sim.buildings:
		if building.done and building.kind == Defs.STOREHOUSE:
			counts[building.id] = 0
	if counts.is_empty():
		settler.gathers_at = 0
		return gathering_cell(sim)
	for other in sim.settlers:
		if other.site == 0 and other.home == 0 and counts.has(other.gathers_at):
			counts[other.gathers_at] += 1
	var quietest: int = counts.keys()[0]
	for id in counts:
		if counts[id] < counts[quietest]:
			quietest = id
	# People only change places to even things out, so they don't mill about.
	if counts.get(settler.gathers_at, counts[quietest] + 2) > counts[quietest] + 1:
		settler.gathers_at = quietest
	var rect := sim.building_by_id(settler.gathers_at).rect()
	return rect.position + rect.size / 2


## A spot of open ground by the landing place: the one inland of it, or another
## beside it once that is built on.
static func gathering_cell(sim: Colony) -> Vector2i:
	var usual := sim.map.start
	if sim.map.is_walkable(usual):
		return usual
	var beside := sim.map.cells_beside(sim.buildings[0].rect())
	return beside[0] if not beside.is_empty() else usual


static func cells_around(sim: Colony, rect: Rect2i, count: int) -> Array[Vector2i]:
	var queue := sim.map.cells_beside(rect)
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in queue:
		seen[cell] = true
	var next := 0
	while queue.size() < count and next < queue.size():
		for step in WorldMap.ORTHOGONAL:
			var beside := queue[next] + step
			if not seen.has(beside) and sim.map.is_walkable(beside):
				seen[beside] = true
				queue.append(beside)
		next += 1
	return queue
