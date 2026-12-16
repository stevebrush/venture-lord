extends RefCounted
## The whole colony as plain data, moved forward one fixed tick at a time.
##
## The same seed and the same commands always give the same result. Nothing here
## knows how the game is drawn. The view reads this state and changes it only
## through apply_command().
##
## People are sent to a building site and stay until its work is done. They do
## everything it needs themselves, carrying included. People at a lumber camp
## stay until they are sent somewhere else.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Names := preload("res://scripts/sim/names.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

## What a building needs next. A site moves between TIMBER and WORK as loads
## arrive and are used up. STOCK is the last part of a storehouse: filling it. FELL is a lumber camp
## with trees still to cut.
enum Stage { TREES, TIMBER, WORK, STOCK, FELL, DONE }

const SAVE_VERSION := 1
const NOWHERE := Vector2i(-1, -1)

## Woodcutters go this much further for timber already lying about than for
## another tree to cut.
const LOOSE_TIMBER_PULL := 10.0
const WAITING_REACH := 6.0  ## How far from their site people will stand about.

var rng := RandomNumberGenerator.new()
var tick_count := 0
var map := WorldMap.new()
var weather := Weather.new()
var settlers: Array[Settler] = []
var buildings: Array[Building] = []
## Goods lying on the ground. The key is (x, y, good).
var piles: Dictionary[Vector3i, int] = {}
var axes := B.START_AXES
var trees_felled := 0
## Goes up whenever trees, marks, piles or buildings change, so a view can tell
## when it needs to look again.
var revision := 0

var _next_building_id := 1


## What settlers have already set out to do, so two don't chase the same thing.
## Worked out fresh from the settlers each time, so it can never go stale.
class Claims:
	var trees: Dictionary[Vector2i, bool] = {}
	var piles: Dictionary[Vector3i, int] = {}
	var stock: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.
	var inbound: Dictionary[Vector2i, int] = {}  ## (building id, good) to amount.


func setup(seed_value: int) -> void:
	rng.seed = seed_value
	map.generate(rng)

	var landing := _add_building(Defs.LANDING, map.landing)
	landing.done = true
	landing.add(B.Good.FOOD, B.START_FOOD)
	map.block(landing.rect())

	var spots := _cells_around(landing.rect(), 45)
	var names := Names.pick(rng, B.START_SETTLERS)
	for i in B.START_SETTLERS:
		var settler := Settler.new()
		settler.id = i
		settler.name = names[i]
		settler.pos = Vector2(spots[i % spots.size()])
		settler.wait = rng.randi_range(0, 200)
		settlers.append(settler)
	for skill: int in B.START_SKILLS:
		var left: int = B.START_SKILLS[skill]
		while left > 0:
			var settler := settlers[rng.randi_range(0, settlers.size() - 1)]
			if settler.skill == B.Skill.NONE:
				settler.skill = skill as B.Skill
				left -= 1
	weather.setup(rng)


func tick() -> void:
	tick_count += 1
	weather.tick(rng)
	for settler in settlers:
		_update(settler)


# --- Reading the state -------------------------------------------------------


func day() -> int:
	return tick_count / B.TICKS_PER_DAY


func total_stored(good: int) -> int:
	var total := 0
	for building in buildings:
		total += building.amount(good)
	return total


func total_on_ground(good: int) -> int:
	var total := 0
	for key in piles:
		if key.z == good:
			total += piles[key]
	return total


func total_carried(good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.carrying == good:
			total += settler.load
	return total


func settler_by_id(id: int) -> Settler:
	for settler in settlers:
		if settler.id == id:
			return settler
	return null


func idle_count() -> int:
	return workers_at(0).size()


## The ids of everyone sent to a building. Use 0 for the idle.
func workers_at(building_id: int) -> Array[int]:
	var ids: Array[int] = []
	for settler in settlers:
		if settler.site == building_id:
			ids.append(settler.id)
	return ids


## How many of the people at a building are doing what.
func work_under_way(building: Building) -> Dictionary:
	var counts := {"building": 0, "felling trees": 0, "carrying": 0, "waiting": 0}
	for settler in settlers:
		if settler.site != building.id:
			continue
		match settler.task:
			Settler.Task.BUILD:
				counts["building"] += 1
			Settler.Task.CHOP:
				counts["felling trees"] += 1
			Settler.Task.HAUL:
				counts["carrying"] += 1
			_:
				counts["waiting"] += 1
	return counts


## How much of something people are bringing here now.
func on_the_way(building: Building, good: int) -> int:
	var total := 0
	for settler in settlers:
		if settler.task == Settler.Task.HAUL and settler.to_id == building.id and settler.good == good:
			total += settler.load
	return total


func building_by_id(id: int) -> Building:
	for building in buildings:
		if building.id == id:
			return building
	return null


func building_at(cell: Vector2i) -> Building:
	for building in buildings:
		if building.rect().has_point(cell):
			return building
	return null


func stage(building: Building) -> Stage:
	if building.done:
		if building.stocking:
			return Stage.STOCK
		return Stage.FELL if marked_count(building.id) > 0 else Stage.DONE
	if trees_on(building) > 0:
		return Stage.TREES
	return Stage.WORK if building.work < building.work_allowed() else Stage.TIMBER


## How many trees a building's people still have to cut.
func marked_count(building_id: int) -> int:
	var count := 0
	for cell in map.marked:
		if map.marked[cell] == building_id:
			count += 1
	return count


## Trees standing where a building is to go.
func trees_on(building: Building) -> int:
	var count := 0
	for cell in WorldMap.cells_in(building.rect()):
		if map.trees.has(cell):
			count += 1
	return count


## The most people that can be sent to a building now. Everyone at a lumber camp
## needs an axe. Anyone in `chosen` who already has one brings it along.
func workers_max(building: Building, chosen: Array[int] = []) -> int:
	var most: int = building.def()["workers_max"]
	if building.kind != Defs.LUMBER_CAMP:
		return most
	return clampi(axes_free(building, chosen), 0, most)


## Axes that aren't held at a lumber camp. Those held at `camp`, or by anyone in
## `chosen`, count as free.
func axes_free(camp: Building = null, chosen: Array[int] = []) -> int:
	var free := axes
	for other in buildings:
		if other.kind == Defs.LUMBER_CAMP and other != camp:
			for id in workers_at(other.id):
				free -= int(not chosen.has(id))
	return free


## Whether people are standing about at a lumber camp with nothing to cut.
func needs_trees(building: Building) -> bool:
	return (
		building.kind == Defs.LUMBER_CAMP
		and marked_count(building.id) == 0
		and not workers_at(building.id).is_empty()
	)


## How many more people it takes before building can go on.
func people_short(building: Building) -> int:
	if building.done:
		return 0
	return maxi(0, building.workers_min() - workers_at(building.id).size())


## Whether there is work here and not enough people to do it.
func needs_people(building: Building) -> bool:
	if not building.takes_workers():
		return false
	if not building.done:
		return people_short(building) > 0
	return workers_at(building.id).is_empty() and stage(building) != Stage.DONE


## Everyone, with those the player is likeliest to want for a building first:
## the people there now, then the idle, then those busy elsewhere. Within each,
## the right skill comes first and people skilled at something else come last.
func candidates(building: Building) -> Array[int]:
	var right := B.Skill.CARPENTER
	if building.kind == Defs.LUMBER_CAMP:
		right = B.Skill.WOODSMAN
	var order := []
	for settler in settlers:
		var place := 1 if settler.site == 0 else 2
		if settler.site == building.id:
			place = 0
		var fit := 1 if settler.skill == B.Skill.NONE else 2
		if settler.skill == right:
			fit = 0
		order.append([place, fit, settler.name, settler.id])
	order.sort()
	var ids: Array[int] = []
	for entry: Array in order:
		ids.append(entry[3])
	return ids


## The best people for a building who wouldn't have to leave other work, as many
## as there is room for.
func suggest_workers(building: Building) -> Array[int]:
	var free := candidates(building).filter(func(id: int) -> bool:
		return settler_by_id(id).site in [0, building.id]
	)
	return free.slice(0, workers_max(building))


## Days of building left if this many people without the skill did it.
func days_for(building: Building, count: int) -> float:
	return float(int(building.def()["work"]) - building.work) / (count * B.TICKS_PER_DAY)


## Days of building left if these people did it, not counting clearing trees or
## fetching timber. Returns -1 for nobody.
func days_to_build(building: Building, workers: Array[int]) -> float:
	var rate := 0
	for settler in settlers:
		if workers.has(settler.id):
			rate += settler.build_rate()
	if rate == 0:
		return -1.0
	return days_for(building, rate)


## Timber can't be brought in until there is somewhere to bring it.
func has_lumber_camp() -> bool:
	for building in buildings:
		if building.keeps(B.Good.TIMBER):
			return true
	return false


## How many people the finished cottages can house.
func homes() -> int:
	var total := 0
	for building in buildings:
		if building.done:
			total += int(building.def()["homes"])
	return total


## Why a building can't go here, or "" if it can.
func placement_problem(kind: String, cell: Vector2i) -> String:
	if not Defs.CAN_BUILD.has(kind):
		return "That can't be built."
	var rect := Rect2i(cell, Defs.DEFS[kind]["size"])
	var planned: Array[Rect2i] = []
	for building in buildings:
		if building.rect().intersects(rect):
			return "Something is already there."
		if not building.done:
			planned.append(building.rect())
	for spot in WorldMap.cells_in(rect):
		if not map.in_bounds(spot):
			return "That's off the edge of the map."
		if map.is_water(spot):
			return "Can't build on water."
		if map.terrain_at(spot) == WorldMap.Terrain.MARSH:
			return "The ground is too wet."
		if kind == Defs.LUMBER_CAMP and map.trees.has(spot):
			return "A lumber camp needs open ground."
	if map.would_cut_off(_gathering_cell(), rect, planned):
		return "That would block the way through."
	return ""


## Trees in an area that a lumber camp could cut. Leaves out those that another
## camp has, or that a building site is about to clear.
func trees_for(camp: Building, area: Rect2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for cell in WorldMap.cells_in(area):
		if map.trees.has(cell) and map.marked.get(cell, camp.id) == camp.id:
			found.append(cell)
	return found


## Why a lumber camp can't have any trees in an area, or "" if it can.
func trees_problem(camp: Building, area: Rect2i) -> String:
	if not trees_for(camp, area).is_empty():
		return ""
	for cell in WorldMap.cells_in(area):
		if map.trees.has(cell):
			var owner := building_by_id(map.marked[cell])
			return "Those trees are already marked for the %s." % owner.title().to_lower()
	return "No trees there to mark."


## A building as it would be if it were placed here. It isn't in the colony yet.
func plan_building(kind: String, cell: Vector2i) -> Building:
	var building := Building.new()
	building.kind = kind
	building.cell = cell
	for other in buildings:
		if other.kind == kind:
			building.number = maxi(building.number, other.number + 1)
	return building


## Why these people can't be sent to a building, or "" if they can.
func workers_problem(building: Building, workers: Array[int]) -> String:
	if workers.size() < building.workers_min():
		if building.workers_min() == 1:
			return "Choose someone to work here."
		return "Choose at least %d people to work here." % building.workers_min()
	if workers.size() > int(building.def()["workers_max"]):
		return "There's only room for %d people." % building.def()["workers_max"]
	if workers.size() > workers_max(building, workers):
		return "There aren't enough axes for everyone."
	return ""


## Why a planned building can't be started with these people and, for a lumber
## camp, these trees. Returns "" if it can. Doesn't check the ground it is on.
func start_problem(plan: Building, workers: Array[int], trees: Array[Vector2i]) -> String:
	var problem := workers_problem(plan, workers)
	if problem != "" or plan.kind != Defs.LUMBER_CAMP:
		return problem
	if trees.is_empty():
		return "Choose some trees for this camp to cut."
	for cell in trees:
		if trees_for(plan, Rect2i(cell, Vector2i.ONE)).is_empty():
			return "Some of those trees can't be cut."
	return ""


# --- Commands ----------------------------------------------------------------


## The only way for the player to change anything. Returns "" if it worked, or
## the reason it didn't. Commands:
##   {"type": "place_building", "kind": String, "cell": Vector2i,
##       "workers": Array[int], "trees": Array[Vector2i]}  trees are for a camp
##   {"type": "cancel_building", "id": int}
##   {"type": "send_workers", "id": int, "workers": Array[int]}  everyone there
##   {"type": "mark_trees", "camp": int, "rect": Rect2i, "marked": bool}
## And for testing, from the dev panel:
##   {"type": "dev_weather", "hold": Weather.Hold}
##   {"type": "dev_bring_rain"}  it comes in a day
##   {"type": "dev_stock", "good": B.Good, "count": int}  less than 0 takes away
##   {"type": "dev_axes", "count": int}  the same
##   {"type": "dev_finish", "id": int}  or 0 for every site
func apply_command(command: Dictionary) -> String:
	match command["type"]:
		"place_building":
			return _place_building(
				command["kind"], command["cell"], command["workers"], command["trees"]
			)
		"cancel_building":
			return _cancel_building(command["id"])
		"send_workers":
			return _send_workers(command["id"], command["workers"])
		"mark_trees":
			return _mark_trees(command["camp"], command["rect"], command["marked"])
		"dev_weather":
			weather.set_hold(command["hold"], rng)
			return ""
		"dev_bring_rain":
			weather.bring_rain()
			return ""
		"dev_stock":
			return _dev_stock(command["good"], command["count"])
		"dev_axes":
			axes = maxi(axes - axes_free(), axes + int(command["count"]))
			return ""
		"dev_finish":
			return _dev_finish(command["id"])
	return "Unknown command."


func _place_building(
	kind: String, cell: Vector2i, workers: Array[int], trees: Array[Vector2i]
) -> String:
	var problem := placement_problem(kind, cell)
	if problem == "":
		problem = start_problem(plan_building(kind, cell), workers, trees)
	if problem != "":
		return problem
	var building := _add_building(kind, cell)
	var to_fell := trees
	if kind != Defs.LUMBER_CAMP:
		to_fell = WorldMap.cells_in(building.rect())
	for spot in to_fell:
		if map.trees.has(spot):
			map.marked[spot] = building.id
	_stop_wrong_felling()
	_use_timber_on_site(building)
	return _send_workers(building.id, workers)


func _cancel_building(id: int) -> String:
	var building := building_by_id(id)
	if building == null or (building.done and not building.stocking):
		return "Only unfinished buildings can be cancelled."
	if building.stocking:  # It stays. Its people just stop filling it.
		building.stocking = false
		_release(building)
		return ""
	buildings.erase(building)
	for cell: Vector2i in map.marked.keys():
		if map.marked[cell] == id:
			map.marked.erase(cell)
	if building.delivered > 0:
		_add_pile(building.cell, B.Good.TIMBER, building.delivered)
	revision += 1
	for settler in settlers:
		if settler.to_id == id and settler.is_busy():
			_give_up(settler)
	_release(building)
	return ""


## Sets exactly who is at a building. Anyone sent from another site leaves it.
func _send_workers(id: int, workers: Array[int]) -> String:
	var building := building_by_id(id)
	if building == null or not building.takes_workers():
		return "There's no work to do there."
	if not workers.is_empty():
		var problem := workers_problem(building, workers)
		if problem != "":
			return problem
	for settler in settlers:
		var wanted := workers.has(settler.id)
		if settler.site == id and not wanted:
			_send_home(settler)
		elif settler.site != id and wanted:
			_send_home(settler)
			settler.site = id
	_stop_short_handed_work()
	revision += 1
	return ""


func _mark_trees(camp_id: int, rect: Rect2i, want_marked: bool) -> String:
	var camp := building_by_id(camp_id)
	if camp == null or camp.kind != Defs.LUMBER_CAMP:
		return "Trees are marked for a lumber camp."
	var cells := trees_for(camp, rect)
	if want_marked:
		if cells.is_empty():
			return trees_problem(camp, rect)
		for cell in cells:
			map.marked[cell] = camp_id
	else:
		cells = cells.filter(func(cell: Vector2i) -> bool: return map.marked.has(cell))
		if cells.is_empty():
			return "None of this camp's trees there."
		for cell in cells:
			map.marked.erase(cell)
	revision += 1
	_stop_wrong_felling()
	return ""


## Adds to the first building that keeps these goods, or takes away from any
## that has some nobody is on their way to fetch.
func _dev_stock(good: B.Good, count: int) -> String:
	var claims := _claims()
	for building in buildings:
		if not building.keeps(good):
			continue
		if count >= 0:
			building.add(good, count)
			return ""
		var spare: int = building.amount(good) - claims.stock.get(Vector2i(building.id, good), 0)
		var taken := mini(spare, -count)
		building.add(good, -taken)
		count += taken
		if count == 0:
			return ""
	if count > 0:
		return "Finish a lumber camp first, to have somewhere to put it."
	return ""


func _dev_finish(id: int) -> String:
	var sites := buildings.filter(func(site: Building) -> bool:
		return not site.done and (id == 0 or site.id == id)
	)
	if sites.is_empty():
		return "There's nothing to finish."
	for site: Building in sites:
		for cell in WorldMap.cells_in(site.rect()):
			if map.trees.has(cell):
				map.fell_tree(cell)
		for settler in settlers:  # They may be bringing timber it no longer needs.
			if settler.to_id == site.id and settler.task == Settler.Task.HAUL:
				_give_up(settler)
		site.delivered = int(site.def()["timber"])
		site.work = int(site.def()["work"])
		_finish(site)
	_stop_wrong_felling()
	return ""


# --- People and sites --------------------------------------------------------


## Takes someone off their site. If they are carrying something or fetching it,
## they finish that first.
func _send_home(settler: Settler) -> void:
	settler.site = 0
	if settler.task != Settler.Task.HAUL:
		settler.clear_task()


## Lets everyone at a building go.
func _release(building: Building) -> void:
	for settler in settlers:
		if settler.site == building.id:
			_send_home(settler)


## Stops the building wherever there are no longer enough people for it.
func _stop_short_handed_work() -> void:
	for settler in settlers:
		if settler.task == Settler.Task.BUILD and people_short(building_by_id(settler.to_id)) > 0:
			settler.clear_task()


## Stops anyone cutting a tree that is no longer theirs to cut.
func _stop_wrong_felling() -> void:
	for settler in settlers:
		if settler.task == Settler.Task.CHOP and map.marked.get(settler.target, 0) != settler.site:
			settler.clear_task()


func _update(settler: Settler) -> void:
	if not settler.path.is_empty():
		_walk(settler)
		return
	match settler.task:
		Settler.Task.CHOP:
			_chop(settler)
		Settler.Task.HAUL:
			_haul(settler)
		Settler.Task.BUILD:
			_build(settler)
		_:
			_look_for_work(settler)


func _walk(settler: Settler) -> void:
	var effort := B.WALK_SPEED
	while effort > 0.0 and not settler.path.is_empty():
		var next := Vector2(settler.path[0])
		var cost := map.move_cost(settler.path[0])
		var gap := settler.pos.distance_to(next)
		if gap * cost <= effort:
			settler.pos = next
			settler.path.remove_at(0)
			effort -= gap * cost
		else:
			settler.pos = settler.pos.move_toward(next, effort / cost)
			effort = 0.0


func _look_for_work(settler: Settler) -> void:
	if settler.wait > 0:
		settler.wait -= 1
		return
	var site := building_by_id(settler.site)
	if site != null and _find_work_at(settler, site):
		return
	settler.clear_task()
	if site == null:
		# The idle drift about near where they landed.
		settler.wait = rng.randi_range(80, 400)
		_stroll(settler, _gathering_cell(), 5)
	else:
		settler.wait = B.RETRY_TICKS
		# Those with nothing to do for now wait by their own site.
		if _is_crowded(settler) or WorldMap.distance(settler.cell(), site.cell) > WAITING_REACH:
			_stroll(settler, site.cell, 3)


func _is_crowded(settler: Settler) -> bool:
	for other in settlers:
		if other != settler and other.pos == settler.pos:
			return true
	return false


func _stroll(settler: Settler, around: Vector2i, reach: int) -> void:
	var offset := Vector2i(rng.randi_range(-reach, reach), rng.randi_range(-reach, reach))
	var spot := around + offset
	if map.is_walkable(spot) and map.reachable(settler.cell(), spot):
		settler.task = Settler.Task.WANDER
		settler.path = map.find_path(settler.cell(), spot)


func _find_work_at(settler: Settler, site: Building) -> bool:
	var claims := _claims()
	if site.keeps(B.Good.TIMBER):
		return _find_camp_work(settler, claims, site)
	match stage(site):
		Stage.TREES:
			if _go_and_fell(settler, _nearest_tree(settler, claims, site)):
				return true
		Stage.WORK:
			if people_short(site) == 0 and not weather.stops_building():
				return _start_building(settler, site.id)
		Stage.STOCK:
			return _find_food_for(settler, claims, site)
	return _find_timber_for(settler, claims, site)


## Woodcutters bring in timber lying about, then fell more of their camp's
## trees. When both run out, they wait at the camp for more.
func _find_camp_work(settler: Settler, claims: Claims, camp: Building) -> bool:
	var here := settler.cell()
	var tree := _nearest_tree(settler, claims, camp)
	var pile := _nearest_timber(settler, claims)
	if pile != NOWHERE:
		var pull := WorldMap.distance(here, pile) - LOOSE_TIMBER_PULL
		if tree == NOWHERE or pull < WorldMap.distance(here, tree):
			var store := _nearest_camp(pile)
			var key := Vector3i(pile.x, pile.y, B.Good.TIMBER)
			var count: int = piles[key] - claims.piles.get(key, 0)
			return _start_haul(
				settler, B.Good.TIMBER, count, pile, Settler.FROM_GROUND, store.id
			)
	return _go_and_fell(settler, tree)


## The closest tree marked for this building that nobody is cutting yet.
func _nearest_tree(settler: Settler, claims: Claims, owner: Building) -> Vector2i:
	var here := settler.cell()
	var best := NOWHERE
	var best_gap := INF
	for cell in map.marked:
		if map.marked[cell] != owner.id or claims.trees.has(cell):
			continue
		var gap := WorldMap.distance(here, cell)
		if gap < best_gap or (gap == best_gap and cell < best):
			if map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


func _go_and_fell(settler: Settler, tree: Vector2i) -> bool:
	if tree == NOWHERE:
		return false
	settler.clear_task()
	settler.task = Settler.Task.CHOP
	settler.target = tree
	return _set_off(settler)


## The closest pile of timber that nobody is fetching yet.
func _nearest_timber(settler: Settler, claims: Claims) -> Vector2i:
	var here := settler.cell()
	var best := NOWHERE
	var best_gap := INF
	for key in piles:
		if key.z != B.Good.TIMBER or piles[key] <= claims.piles.get(key, 0):
			continue
		var cell := Vector2i(key.x, key.y)
		var gap := WorldMap.distance(here, cell)
		if gap < best_gap or (gap == best_gap and cell < best):
			if map.reachable(here, cell):
				best = cell
				best_gap = gap
	return best


func _nearest_camp(from: Vector2i) -> Building:
	var best: Building = null
	for camp in buildings:
		if camp.keeps(B.Good.TIMBER):
			if best == null or WorldMap.distance(from, camp.cell) < WorldMap.distance(from, best.cell):
				best = camp
	return best


## Timber for a building site, from the handiest lumber camp that has some.
func _find_timber_for(settler: Settler, claims: Claims, site: Building) -> bool:
	# Leave room for what the trees still standing on the site will give.
	var expected: int = claims.inbound.get(Vector2i(site.id, B.Good.TIMBER), 0)
	expected += trees_on(site) * B.TIMBER_PER_TREE
	if site.timber_missing() - expected <= 0:
		return false
	var best: Building = null
	var best_score := INF
	for camp in buildings:
		var claimed: int = claims.stock.get(Vector2i(camp.id, B.Good.TIMBER), 0)
		if not camp.keeps(B.Good.TIMBER) or camp.amount(B.Good.TIMBER) <= claimed:
			continue
		var score := WorldMap.distance(settler.cell(), camp.cell)
		score += WorldMap.distance(camp.cell, site.cell)
		if score < best_score:
			best = camp
			best_score = score
	if best == null:
		return false
	return _start_haul(settler, B.Good.TIMBER, 1, best.cell, best.id, site.id)


## Whoever built a storehouse fills it from the beach. Once there is nothing
## left to bring, or no room for it, they are done.
func _find_food_for(settler: Settler, claims: Claims, site: Building) -> bool:
	var room: int = int(site.def()["food_capacity"]) - site.amount(B.Good.FOOD)
	room -= claims.inbound.get(Vector2i(site.id, B.Good.FOOD), 0)
	for source in buildings:
		if source.kind != Defs.LANDING:
			continue
		var claimed: int = claims.stock.get(Vector2i(source.id, B.Good.FOOD), 0)
		var count := mini(source.amount(B.Good.FOOD) - claimed, room)
		if count > 0:
			return _start_haul(settler, B.Good.FOOD, count, source.cell, source.id, site.id)
	site.stocking = false
	_release(site)
	return false


## Sends someone to fetch up to `count`, or as much as one person can carry.
func _start_haul(
	settler: Settler, good: int, count: int, from: Vector2i, from_id: int, to_id: int
) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.HAUL
	settler.good = good as B.Good
	settler.load = mini(count, B.LOAD[good])
	settler.target = from
	settler.from_id = from_id
	settler.to_id = to_id
	return _set_off(settler)


func _start_building(settler: Settler, id: int) -> bool:
	settler.clear_task()
	settler.task = Settler.Task.BUILD
	settler.to_id = id
	return _set_off(settler)


## Plans the walk for the current part of a task. Drops the task if there is no
## way there.
func _set_off(settler: Settler) -> bool:
	var here := settler.cell()
	var goal := settler.target
	match settler.task:
		Settler.Task.HAUL:
			if settler.carrying != B.Good.NONE:
				goal = _cell_beside_building(settler, settler.to_id)
			elif settler.from_id != Settler.FROM_GROUND:
				goal = _cell_beside_building(settler, settler.from_id)
		Settler.Task.BUILD:
			goal = _cell_beside_building(settler, settler.to_id)
	if not map.is_walkable(goal) or not map.reachable(here, goal):
		_give_up(settler)
		return false
	settler.path = map.find_path(here, goal)
	if settler.task == Settler.Task.CHOP and not settler.path.is_empty():
		settler.path.pop_back()  # Stand beside the tree, not under it.
	return true


## Where to stand to use a building. Builders spread out around it.
func _cell_beside_building(settler: Settler, id: int) -> Vector2i:
	var here := settler.cell()
	var spots: Array[Vector2i] = []
	for spot in map.cells_beside(building_by_id(id).rect()):
		if map.reachable(here, spot):
			spots.append(spot)
	if spots.is_empty():
		return NOWHERE
	if settler.task == Settler.Task.BUILD:
		return spots[settler.id % spots.size()]
	var best := spots[0]
	for spot in spots:
		if WorldMap.distance(here, spot) < WorldMap.distance(here, best):
			best = spot
	return best


func _chop(settler: Settler) -> void:
	var cuts: int = map.cuts.get(settler.target, 0) + settler.chop_rate()
	map.cuts[settler.target] = cuts
	if cuts < B.CHOP_TICKS:
		return
	map.fell_tree(settler.target)
	_add_pile(settler.target, B.Good.TIMBER, B.TIMBER_PER_TREE)
	trees_felled += 1
	var site := building_at(settler.target)
	if site != null:
		_use_timber_on_site(site)
	settler.clear_task()


## Called on reaching either end of a haul.
func _haul(settler: Settler) -> void:
	if settler.carrying == B.Good.NONE:
		if settler.from_id == Settler.FROM_GROUND:
			_take_from_pile(Vector3i(settler.target.x, settler.target.y, settler.good), settler.load)
		else:
			building_by_id(settler.from_id).add(settler.good, -settler.load)
		settler.carrying = settler.good
		_set_off(settler)
		return
	var building := building_by_id(settler.to_id)
	if building.done:
		building.add(settler.carrying, settler.load)
	else:
		building.delivered += settler.load
	settler.carrying = B.Good.NONE
	settler.clear_task()


func _build(settler: Settler) -> void:
	var site := building_by_id(settler.to_id)
	if site.work >= site.work_allowed() or weather.stops_building():
		settler.clear_task()
		return
	site.work = mini(site.work + settler.build_rate(), site.work_allowed())
	if site.work >= int(site.def()["work"]):
		_finish(site)


func _finish(site: Building) -> void:
	site.done = true
	map.block(site.rect())
	revision += 1
	for settler in settlers:
		if settler.task == Settler.Task.BUILD and settler.to_id == site.id:
			settler.clear_task()
	if site.keeps(B.Good.FOOD):
		site.stocking = true  # Its builders see to this before they go.
	elif not site.keeps(B.Good.TIMBER):  # A camp's people stay to cut trees.
		_release(site)
	_move_piles_off(site)

	var beside := map.cells_beside(site.rect())
	for settler in settlers:
		if not map.is_walkable(settler.cell()):
			var here := settler.cell()
			var out := beside[0]
			for spot in beside:
				if WorldMap.distance(here, spot) < WorldMap.distance(here, out):
					out = spot
			settler.pos = Vector2(out)
			_replan(settler)
		else:
			for step in settler.path:
				if not map.is_walkable(step):
					_replan(settler)
					break


func _replan(settler: Settler) -> void:
	if settler.is_busy():
		_set_off(settler)
	else:
		settler.clear_task()


## Drops the task, and puts down whatever was being carried.
func _give_up(settler: Settler) -> void:
	if settler.carrying != B.Good.NONE:
		_add_pile(settler.cell(), settler.carrying, settler.load)
		settler.carrying = B.Good.NONE
	settler.clear_task()
	settler.wait = B.RETRY_TICKS


func _claims() -> Claims:
	var claims := Claims.new()
	for settler in settlers:
		match settler.task:
			Settler.Task.CHOP:
				claims.trees[settler.target] = true
			Settler.Task.HAUL:
				var going := Vector2i(settler.to_id, settler.good)
				claims.inbound[going] = claims.inbound.get(going, 0) + settler.load
				if settler.carrying != B.Good.NONE:
					continue
				if settler.from_id == Settler.FROM_GROUND:
					var pile := Vector3i(settler.target.x, settler.target.y, settler.good)
					claims.piles[pile] = claims.piles.get(pile, 0) + settler.load
				else:
					var store := Vector2i(settler.from_id, settler.good)
					claims.stock[store] = claims.stock.get(store, 0) + settler.load
	return claims


# --- Goods and buildings -----------------------------------------------------


func _add_building(kind: String, cell: Vector2i) -> Building:
	var building := plan_building(kind, cell)
	building.id = _next_building_id
	_next_building_id += 1
	buildings.append(building)
	revision += 1
	return building


## Timber already lying on a site counts as delivered. Nobody has to carry it.
## Any more than it needs is moved out of the way.
func _use_timber_on_site(site: Building) -> void:
	for cell in WorldMap.cells_in(site.rect()):
		var key := Vector3i(cell.x, cell.y, B.Good.TIMBER)
		var used := mini(piles.get(key, 0), site.timber_missing())
		if used <= 0:
			continue
		site.delivered += used
		piles[key] -= used
		if piles[key] == 0:
			piles.erase(key)
		revision += 1
		_call_off_fetching(key)
	_move_piles_off(site)


## Nothing left on a site may be shut in under the building.
func _move_piles_off(site: Building) -> void:
	for key: Vector3i in piles.keys():
		if not site.rect().has_point(Vector2i(key.x, key.y)):
			continue
		var beside := map.cells_beside(site.rect())
		var to := beside[0]
		for spot in beside:
			if building_at(spot) == null:
				to = spot
				break
		var count := piles[key]
		piles.erase(key)
		_add_pile(to, key.z, count)
		_call_off_fetching(key)


## Anyone on their way to fetch from this pile needs something else to do.
func _call_off_fetching(key: Vector3i) -> void:
	for settler in settlers:
		if (
			settler.task == Settler.Task.HAUL
			and settler.carrying == B.Good.NONE
			and settler.from_id == Settler.FROM_GROUND
			and settler.target == Vector2i(key.x, key.y)
			and settler.good == key.z
		):
			_give_up(settler)


func _add_pile(cell: Vector2i, good: int, count: int) -> void:
	var key := Vector3i(cell.x, cell.y, good)
	piles[key] = piles.get(key, 0) + count
	revision += 1


func _take_from_pile(key: Vector3i, count: int) -> void:
	piles[key] -= count
	if piles[key] <= 0:
		piles.erase(key)
	revision += 1


## A spot by the landing place that is always open ground.
func _gathering_cell() -> Vector2i:
	return map.landing + Vector2i(-1, 0)


func _cells_around(rect: Rect2i, count: int) -> Array[Vector2i]:
	var queue := map.cells_beside(rect)
	var seen: Dictionary[Vector2i, bool] = {}
	for cell in queue:
		seen[cell] = true
	var next := 0
	while queue.size() < count and next < queue.size():
		for step in WorldMap.ORTHOGONAL:
			var beside := queue[next] + step
			if not seen.has(beside) and map.is_walkable(beside):
				seen[beside] = true
				queue.append(beside)
		next += 1
	return queue


# --- Saving ------------------------------------------------------------------


func to_json() -> String:
	return JSON.stringify(to_dict(), "", true, true)


func to_dict() -> Dictionary:
	var settler_list := []
	for settler in settlers:
		settler_list.append(settler.to_dict())
	var building_list := []
	for building in buildings:
		building_list.append(building.to_dict())
	var pile_keys := piles.keys()
	pile_keys.sort()
	var pile_list := []
	for key: Vector3i in pile_keys:
		pile_list.append([key.x, key.y, key.z, piles[key]])
	return {
		"version": SAVE_VERSION,
		# 64-bit numbers don't survive JSON, so these are kept as text.
		"rng_seed": str(rng.seed),
		"rng_state": str(rng.state),
		"tick_count": tick_count,
		"axes": axes,
		"trees_felled": trees_felled,
		"next_building_id": _next_building_id,
		"map": map.to_dict(),
		"weather": weather.to_dict(),
		"settlers": settler_list,
		"buildings": building_list,
		"piles": pile_list,
	}


func from_dict(data: Dictionary) -> void:
	rng.seed = String(data["rng_seed"]).to_int()
	rng.state = String(data["rng_state"]).to_int()
	tick_count = int(data["tick_count"])
	axes = int(data["axes"])
	trees_felled = int(data["trees_felled"])
	_next_building_id = int(data["next_building_id"])
	map.from_dict(data["map"])
	weather.from_dict(data["weather"])
	settlers.clear()
	for entry: Dictionary in data["settlers"]:
		var settler := Settler.new()
		settler.from_dict(entry)
		settlers.append(settler)
	buildings.clear()
	for entry: Dictionary in data["buildings"]:
		var building := Building.new()
		building.from_dict(entry)
		buildings.append(building)
	piles.clear()
	for entry: Array in data["piles"]:
		piles[Vector3i(int(entry[0]), int(entry[1]), int(entry[2]))] = int(entry[3])
	revision += 1
