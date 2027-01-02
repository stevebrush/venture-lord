extends RefCounted
## How a fight goes, tick by tick. The governor says what to do, and then watches: see
## Battle.Order. Everything else waits meanwhile, so that no time passes in the colony. Only a
## few arrows out of the grass come while people go on with their work.
##
## They fought as they are said to have in 1607: out of the trees and the long grass, spread
## out, keeping beyond the reach of a musket when they could, and shooting several arrows for
## each shot that came back. When it went badly they were gone into the woods again, with their
## hurt on their backs. The settlers had matchlocks, slow to load, and stood behind whatever
## there was; at the first attack it was the ships' guns that ended it.
##
## A palisade has no platform behind it. Nobody shoots over it but from a bulwark, and nobody outside can see those
## behind it, so that with no bulwarks it only means that they come over a few at a time.

const Training := preload("res://scripts/sim/training.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const B := preload("res://scripts/sim/balance.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Health := preload("res://scripts/sim/health.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Story := preload("res://scripts/sim/story.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Town := preload("res://scripts/sim/town.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const Does := Battle.Does
const Order := Battle.Order
const Weapon := Battle.Weapon

const ROOFS := 8  ## Cells that a building behind a wall can be deep.
const THINKS := 6  ## Ticks between looking for someone to shoot at.
const GROUPS := 6  ## Of the closest buildings, that a great raid spreads out over.
const REROUTES := 30
const RANK := 11  ## How many stand side by side.
const LINE := 6.0  ## How far out they go to meet them,
const GUARDS_FROM := 2.5  ## and how far from what they are after.
const ROUNDABOUT := 2.4  ## Times as many steps as it is cells off, for somewhere that raiders would come from.


## What is looked up over and over in one tick.
class Field:
	var by_id: Dictionary[int, Settler] = {}
	var land: Approach.Lay = null
	var out := 0  ## The part of the land that raiders can walk to without passing a wall.
	var parts: Dictionary[int, int] = {}  ## Which part each of ours is in, by id.
	var hidden: Dictionary[int, bool] = {}  ## Those of ours who are behind a door.
	var houses: Dictionary[int, int] = {}  ## How many of them are in each building that raiders would break into, by its id.
	var torchers: Dictionary[int, bool] = {}  ## Those of them who carry fire.
	var wall: Dictionary[Vector2i, bool] = {}  ## Every cell of any wall that nobody can walk through now.
	var gates: Dictionary[Vector2i, bool] = {}  ## Those that are up, open or shut.
	var over: Array[Battle.Foe] = []  ## Those who are getting over a wall, or have got past it.
	var standing: Array[Battle.Foe] = []  ## Those still in the fight.
	var up: Dictionary[int, bool] = {}  ## Those of them near enough to shoot, by id.
	var taken: Dictionary[Vector2i, int] = {}  ## How many stand in a cell, or are going there, at a great attack.


# --- How it begins -----------------------------------------------------------


## `from` is where they come out of the woods, or near it, or NOWHERE for them to choose.
static func begin(sim: Colony, kind: Battle.Kind, size: int, burns := 0, from := Colony.NOWHERE) -> void:
	var fight := Battle.new()
	fight.kind = kind
	fight.size = size
	fight.burns = burns
	fight.goes_on = sim.picks_work and size < W.WATCHED_FROM and kind in [Battle.Kind.STORES, Battle.Kind.FIELDS]
	if sim.picks_work and fight.is_all_out():
		fight.wall_burns = maxi(1, size / W.WALL_FIRES)
	_choose_target(sim, fight)
	if _goes_house_to_house(sim, fight) and Approach.way_to(sim, fight.place) == Approach.Way.WALK:
		fight.burns = maxi(burns, size / W.HOUSE_FIRES)
	var far := W.SEEN_AT + (W.GUARDS_SEE if not Militia.guards(sim, fight.place).is_empty() else 0.0)
	fight.from = _where_from(sim, fight, far) if from == Colony.NOWHERE else _open_near(sim, from)
	if fight.from == Colony.NOWHERE and from != Colony.NOWHERE:
		fight.from = _ashore(sim, fight, far, from)
		if fight.from == Colony.NOWHERE:
			fight.from = _where_from(sim, fight, far)
	if fight.from == Colony.NOWHERE:
		return
	sim.war.battle = fight
	_bring_on(sim, fight, _all_along(sim, fight) if fight.is_all_out() and not fight.by_water else Tasks.cells_around(sim, Rect2i(fight.from, Vector2i.ONE), 80))
	var helpers := _who_answers(sim, fight)
	for settler: Settler in sim.settlers.duplicate():
		var within := W.CALLED if not fight.goes_on or helpers.has(settler.id) else W.CALLED_NEAR
		if settler.site >= 0 and not Boats.is_afloat(sim, settler) and WorldMap.distance(settler.cell(), fight.place) <= within:
			_call_in(sim, fight, settler)
	if not fight.goes_on:  # What is said of the others stays at the foot of the screen until they are gone.
		sim.tell({"kind": "raid"})
	_give(sim, fight, Order.SHUT)
	sim.revision += 1


## Those who come to a small raid from farther off, by id: the men at the bulwarks, whoever has a gun with him,
## and as many more as there are raiders, if there are matchlocks for them.
static func _who_answers(sim: Colony, fight: Battle) -> Dictionary[int, bool]:
	var found: Dictionary[int, bool] = {}
	if not fight.goes_on:
		return found
	for settler in Militia.guards(sim, fight.place):
		found[settler.id] = true
	var left := mini(fight.size, Militia.arms_free(sim)) if Militia.has_arms_near(sim, fight.place) else 0
	for settler in Militia.fighters(sim):
		if Militia.has_gun(settler):
			found[settler.id] = true
		elif left > 0 and not found.has(settler.id) and WorldMap.distance(settler.cell(), fight.place) <= W.ANSWERS_WITHIN:
			found[settler.id] = true
			left -= 1
	return found


## Whoever goes about their work and comes upon raiders runs to hide.
static func _notice_them(sim: Colony, fight: Battle) -> void:
	var late: Array[Battle.Man] = []
	for settler: Settler in sim.settlers.duplicate():
		if settler.site < 0 or fight.man(settler.id) != null or Boats.is_afloat(sim, settler):
			continue
		if fight.foes.any(func(foe: Battle.Foe) -> bool: return foe.does not in [Does.DOWN, Does.GONE, Does.FLEES] and foe.pos.distance_to(settler.pos) <= W.RUN_INTO):
			_call_in(sim, fight, settler)
			late.append(fight.men[-1])
	_hide(sim, fight, late)


## The middle of the colony: the camp, or wherever most of what they have is by now.
static func middle(sim: Colony) -> Vector2i:
	return Approach.best_place(sim)


## They weigh what there is at a place against how hard it is to get to. So of a town with a wall through the
## middle, they go for the half that they can walk to, unless there is far more in the other.
static func _choose_target(sim: Colony, fight: Battle) -> void:
	fight.place = Approach.best_place(sim, W.EASE) if fight.is_all_out() else middle(sim)
	if fight.kind not in [Battle.Kind.STORES, Battle.Kind.FIELDS]:
		return
	var best := 0
	for each in sim.buildings:
		var worth := 0
		if fight.kind == Battle.Kind.STORES and (each.is_food_store() or each.kind == Defs.OUTPOST):
			worth = each.fresh()
		elif fight.kind == Battle.Kind.FIELDS and each.is_field() and each.crop.state in [Crop.State.GROWING, Crop.State.RIPE]:
			worth = 1 + int(WorldMap.distance(each.cell, fight.place))
		if worth > 0:
			worth = worth * int(W.EASE_TO_ROB[Approach.way_to(sim, Vector2i(each.middle().round()))]) / 100
		if worth > best:
			best = worth
			fight.target = each.id
	if fight.target != 0:
		fight.place = Vector2i(sim.building_by_id(fight.target).middle().round())


## Where they come from: out of the woods, if they can walk to the place, or climb the wall that is in the way.
## If not, over the water. If they can't do that either, they come up to the wall all the same.
static func _where_from(sim: Colony, fight: Battle, far: float) -> Vector2i:
	if Approach.way_to(sim, fight.place) in [Approach.Way.WALK, Approach.Way.CLIMB]:
		var beyond := _out_of_the_woods(sim, fight.place, far)
		if beyond != Colony.NOWHERE:
			return beyond
	var shore := _ashore(sim, fight, far, sim.map.town)
	return shore if shore != Colony.NOWHERE else _out_of_the_woods(sim, fight.place, far)


## Where they would land from canoes, on the side that some place is on, or NOWHERE.
static func _ashore(sim: Colony, fight: Battle, far: float, side: Vector2i) -> Vector2i:
	var toward := Vector2(side - fight.place).normalized()
	var best := Colony.NOWHERE
	var most := -INF
	for cell in Approach.landings(sim, Approach.lay(sim), fight.place, Approach.manned(sim)):
		if not sim.map.reachable(cell, Tasks.gathering_cell(sim)):
			continue
		var worth := Vector2(cell - fight.place).normalized().dot(toward) * 7.0 - absf(WorldMap.distance(cell, fight.place) - far) / 3.0
		if worth > most:
			most = worth
			best = cell
	fight.by_water = best != Colony.NOWHERE
	return best


## The nearest open ground to a place that anyone can get to the camp from.
static func _open_near(sim: Colony, place: Vector2i) -> Vector2i:
	var best := Colony.NOWHERE
	var land := Approach.lay(sim)
	for cell in WorldMap.cells_in(Rect2i(place, Vector2i.ONE).grow(20)):
		if WorldMap.WHOLE.has_point(cell) and sim.map.is_walkable(cell) and not sim.map.is_water(cell) and sim.map.reachable(cell, Tasks.gathering_cell(sim)) and land.part_at(cell) == land.beyond:
			if best == Colony.NOWHERE or WorldMap.distance(cell, place) < WorldMap.distance(best, place):
				best = cell
	return best


## Where they would come from by land: this far off, among trees if there are any, and from the side
## that their town is on. Farther off, if so much is walled in. Across a creek that they would have to go all the way round only if
## there is nowhere else.
static func _out_of_the_woods(sim: Colony, place: Vector2i, far: float, steps: Dictionary[Vector2i, int] = {}) -> Vector2i:
	if sim.picks_work:
		var hidden := _out_of_the_fog(sim, place, far)
		if hidden != Colony.NOWHERE:
			return hidden
	if steps.is_empty():
		steps = _steps_to(sim, place)
	var toward := Vector2(sim.map.town - place).normalized()
	var camp := Tasks.gathering_cell(sim)
	var land := Approach.lay(sim)
	var best := Colony.NOWHERE
	var any := Colony.NOWHERE  ## The same, however far round it is.
	var most := -INF
	var most_of_any := -INF
	var reach := int(far) + 2
	for cell in WorldMap.cells_in(Rect2i(place - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1))):
		var gap := WorldMap.distance(cell, place)
		if gap < far - 2.0 or gap > far + 2.0 or not sim.map.is_walkable(cell) or sim.map.is_water(cell) or not sim.map.reachable(cell, camp) or land.part_at(cell) != land.beyond:
			continue
		var worth := Vector2(cell - place).normalized().dot(toward) * 7.0
		for step in WorldMap.cells_in(Rect2i(cell - Vector2i.ONE, Vector2i.ONE * 3)):
			worth += int(sim.map.trees.has(step))
		if worth > most_of_any:
			most_of_any = worth
			any = cell
		if worth > most and _is_straight(steps, cell, place):
			most = worth
			best = cell
	if best == Colony.NOWHERE and far <= W.FROM_FAR:
		best = _out_of_the_woods(sim, place, far + 5.0, steps)
	return best if best != Colony.NOWHERE else any


## Steps from each cell to a place, as if no wall were in the way, for those that raiders might come from.
static func _steps_to(sim: Colony, place: Vector2i) -> Dictionary[Vector2i, int]:
	var land := Approach.lay(sim)
	var steps: Dictionary[Vector2i, int] = {place: 0}
	var next: Array[Vector2i] = [place]
	var i := 0
	while i < next.size():
		var cell := next[i]
		i += 1
		if steps[cell] > W.FROM_FAR * ROUNDABOUT:
			continue
		for step in WorldMap.ORTHOGONAL:
			var other := cell + step
			if WorldMap.WHOLE.has_point(other) and not steps.has(other) and (sim.map.is_walkable(other) or land.beside.has(other)):
				steps[other] = steps[cell] + 1
				next.append(other)
	return steps


static func _is_straight(steps: Dictionary[Vector2i, int], cell: Vector2i, place: Vector2i) -> bool:
	return steps.has(cell) and steps[cell] <= WorldMap.distance(cell, place) * ROUNDABOUT + 8.0


## The nearest ground that nobody can see just now, at least about this far off, and sooner on the side that their town
## is on, or NOWHERE. Nobody is to see them come out of nothing.
static func _out_of_the_fog(sim: Colony, place: Vector2i, far: float) -> Vector2i:
	var toward := Vector2(sim.map.town - place).normalized()
	var camp := Tasks.gathering_cell(sim)
	var land := Approach.lay(sim)
	var seen := Sight.all_seen(sim)
	var steps := _steps_to(sim, place)
	var found: Array[Array] = []
	for cell in WorldMap.cells_in(Rect2i(place, Vector2i.ONE).grow(int(W.FROM_FAR))):
		var gap := WorldMap.distance(cell, place)
		if seen.has(cell) or gap < far - 2.0 or gap > W.FROM_FAR or not WorldMap.WHOLE.has_point(cell) or not sim.map.is_walkable(cell) or sim.map.is_water(cell):
			continue
		if sim.map.reachable(cell, camp) and land.part_at(cell) == land.beyond:
			found.append([gap - Vector2(cell - place).normalized().dot(toward) * 4.0, cell])
	found.sort()
	for each in found:
		var cell: Vector2i = each[1]
		if _is_straight(steps, cell, place):
			return cell
	return Colony.NOWHERE


## The edge of the woods on every side that so many can come from at once. They creep round
## beforehand to where there is no water in their way.
static func _all_along(sim: Colony, fight: Battle) -> Array[Vector2i]:
	var land := Approach.lay(sim)
	var far := WorldMap.distance(fight.from, fight.place)
	var steps: Dictionary[Vector2i, int] = {fight.place: 0}
	var next: Array[Vector2i] = [fight.place]
	var cells: Array[Vector2i] = []
	var unseen: Array[Vector2i] = []
	var seen := Sight.all_seen(sim) if sim.picks_work else ({} as Dictionary[Vector2i, bool])
	var farthest := far + (W.FOG_WITHIN if sim.picks_work else 4.0)
	var i := 0
	while i < next.size():
		var cell := next[i]
		i += 1
		var gap := WorldMap.distance(cell, fight.place)
		if gap >= far - 1.0 and not sim.map.is_water(cell) and land.part_at(cell) == land.beyond:
			if gap <= far + 5.0:
				cells.append(cell)
			if sim.picks_work and not seen.has(cell):
				unseen.append(cell)
		if gap > farthest or steps[cell] > far * 1.7:
			continue
		for step in WorldMap.ORTHOGONAL:
			if WorldMap.WHOLE.has_point(cell + step) and not steps.has(cell + step) and sim.map.is_walkable(cell + step):
				steps[cell + step] = steps[cell] + 1
				next.append(cell + step)
	if unseen.size() >= 40:
		cells = unseen
	if not Palisade.standing(sim).is_empty():  # Not on the far side of it.
		var way := Vector2(fight.from - fight.place)
		cells = cells.filter(func(cell: Vector2i) -> bool: return absf(way.angle_to(Vector2(cell - fight.place))) <= W.CRESCENT_AT_A_WALL)
	return cells if cells.size() >= 40 else Tasks.cells_around(sim, Rect2i(fight.from, Vector2i.ONE), 80)


static func _bring_on(sim: Colony, fight: Battle, cells: Array[Vector2i]) -> void:
	for i in fight.size:
		var foe := Battle.Foe.new()
		foe.id = i
		foe.pos = Vector2(cells[i * 7 % cells.size()])
		foe.load = sim.rng.randi_range(0, W.BOW_LOADS.y)
		fight.foes.append(foe)


static func _call_in(sim: Colony, fight: Battle, settler: Settler) -> void:
	var man := Battle.Man.new()
	man.id = settler.id
	man.post = settler.cell()
	fight.men.append(man)
	if settler.site >= 0:
		Tasks.give_up(sim, settler)
	settler.path.clear()
	settler.task = Settler.Task.SHELTER


## A handful of them creep up on someone who is working a long way out.
static func begin_sniping(sim: Colony) -> void:
	var out := sim.settlers.filter(func(each: Settler) -> bool:
		return each.site > 0 and each.is_working() and not Boats.is_afloat(sim, each) and Ambush.is_open(sim, each.cell())
	)
	if out.is_empty():
		return
	creep_up(sim, out[sim.rng.randi_range(0, out.size() - 1)])


static func creep_up(sim: Colony, unlucky: Settler, on_water := false) -> void:
	var fight := Battle.new()
	fight.kind = Battle.Kind.SNIPE
	fight.on_water = on_water
	fight.order = Order.SHUT
	fight.size = sim.rng.randi_range(W.SNIPE_SIZE.x, W.SNIPE_SIZE.y)
	fight.place = unlucky.cell()
	fight.from = _out_of_the_woods(sim, fight.place, W.BOW_RANGE.y + 1.0)
	if fight.from == Colony.NOWHERE:
		return
	sim.war.battle = fight
	var cells := Tasks.cells_around(sim, Rect2i(fight.from, Vector2i.ONE), 12)
	if sim.picks_work:
		var seen := Sight.all_seen(sim)
		cells = cells.filter(func(cell: Vector2i) -> bool: return not seen.has(cell))
		if cells.is_empty():
			cells = [fight.from]
		fight.is_creeping = true
	_bring_on(sim, fight, cells)
	if not fight.is_creeping:
		_spring(sim, fight)


## They go for whoever is closest to where they saw someone, until one of them is near enough to shoot. Everyone works on
## until then. If there is nobody out there any more, they go home again.
static func _creep(sim: Colony, fight: Battle) -> void:
	if fight.tick % THINKS == 1:
		var cells: Array[Vector2i] = []
		for settler in sim.settlers:
			if settler.site >= 0 and not Boats.is_afloat(sim, settler):
				cells.append(settler.cell())
		cells = Ambush.open_part(sim, cells)
		var mark := Colony.NOWHERE
		for cell in cells:
			if fight.foes.any(func(foe: Battle.Foe) -> bool: return foe.pos.distance_to(Vector2(cell)) <= W.BOW_RANGE.y):
				fight.place = cell
				_spring(sim, fight)
				return
			if mark == Colony.NOWHERE or WorldMap.distance(cell, fight.place) < WorldMap.distance(mark, fight.place):
				mark = cell
		if mark == Colony.NOWHERE or WorldMap.distance(mark, fight.place) > W.LOSES_SIGHT or fight.tick > W.CREEPS_FOR:
			sim.war.battle = null
			sim.war.leaving = fight
			for foe in fight.foes:
				_run(sim, fight, foe)
			return
		var has_moved := mark != fight.place
		fight.place = mark
		for foe in fight.foes:
			if foe.path.is_empty() or has_moved:
				foe.path = sim.map.find_path(Vector2i(foe.pos.round()), mark)
	for foe in fight.foes:
		foe.pos = sim.map.walk(foe.pos, foe.path, W.FOE_RUNS)


## They begin to shoot. Those close by take cover, and some shoot back.
static func _spring(sim: Colony, fight: Battle) -> void:
	fight.is_creeping = false
	fight.tick = 0
	for foe in fight.foes:
		foe.path.clear()
	var on_water := fight.on_water
	var bold := _who_shoots_back(sim, fight) if sim.picks_work and not on_water else ([] as Array[Settler])
	for settler: Settler in sim.settlers.duplicate():
		if settler.site >= 0 and not Boats.is_afloat(sim, settler) and (bold.has(settler) or WorldMap.distance(settler.cell(), fight.place) <= W.BOW_RANGE.y):
			_call_in(sim, fight, settler)
	var spots := Tasks.cells_around(sim, Rect2i(fight.place, Vector2i.ONE), maxi(1, bold.size()))
	for settler in bold:
		var man := fight.man(settler.id)
		man.weapon = Weapon.MUSKET
		man.load = sim.rng.randi_range(W.MATCH_LIT.x, W.MATCH_LIT.y)
		settler.task = Settler.Task.FIGHT
		_send(sim, [man] as Array[Battle.Man], [spots[bold.find(settler) % spots.size()]] as Array[Vector2i])
	sim.revision += 1


## The closest men to a few who shoot out of the grass, as many as there are of those, if there are matchlocks for them.
static func _who_shoots_back(sim: Colony, fight: Battle) -> Array[Settler]:
	var near := Militia.fighters(sim).filter(func(each: Settler) -> bool:
		return not Boats.is_afloat(sim, each) and WorldMap.distance(each.cell(), fight.place) <= W.CALLED_NEAR and sim.map.reachable(each.cell(), fight.place)
	)
	near.sort_custom(func(a: Settler, b: Settler) -> bool:
		return [a.cell().distance_squared_to(fight.place), a.id] < [b.cell().distance_squared_to(fight.place), b.id]
	)
	var found: Array[Settler] = []
	for settler: Settler in near:
		if found.size() >= mini(fight.size, Militia.arms_free(sim)):
			break
		if sim.map.find_path(settler.cell(), fight.place).size() <= W.CALLED_NEAR * 1.5:  # Not all the way round by a gate or a creek.
			found.append(settler)
	return found


## The party stands before their town, and they come out to meet it.
static func begin_at_town(sim: Colony, party: Expedition, _barrels: int) -> void:
	var fight := Battle.new()
	fight.kind = Battle.Kind.TOWN
	fight.size = Town.defenders(sim)
	fight.burns_town = party.aim == Expedition.Aim.BURN
	fight.place = sim.map.town
	fight.from = sim.map.town
	for id in party.members:
		var settler := sim.settler_by_id(id)
		if settler != null:
			_call_in(sim, fight, settler)
	if fight.men.is_empty():
		return
	if party.by_boat:
		_land(sim, fight)
	var toward := Vector2(sim.map.town) - sim.settler_by_id(fight.men[0].id).pos
	var most := -INF
	for cell in WorldMap.cells_in(Rect2i(sim.map.town - Vector2i.ONE * 12, Vector2i.ONE * 25)):
		var worth := Vector2(cell - sim.map.town).dot(toward.normalized())
		if worth > most and sim.map.is_walkable(cell) and sim.map.reachable(cell, sim.map.town):
			most = worth
			fight.from = cell
	sim.war.battle = fight
	_bring_on(sim, fight, Tasks.cells_around(sim, Rect2i(sim.map.town, Vector2i.ONE), 30))
	if party.aim == Expedition.Aim.SEIZE:
		choose(sim, Order.STORM)
	sim.revision += 1


## They get out on the bank that is closest to the town.
static func _land(sim: Colony, fight: Battle) -> void:
	var from := sim.settler_by_id(fight.men[0].id).cell()
	var bank := sim.map.town
	for cell in WorldMap.cells_in(Rect2i(from - Vector2i.ONE * 12, Vector2i.ONE * 25)):
		if sim.map.is_walkable(cell) and not sim.map.is_water(cell) and sim.map.reachable(cell, sim.map.town):
			if WorldMap.distance(cell, from) < WorldMap.distance(bank, from):
				bank = cell
	var spots := Tasks.cells_around(sim, Rect2i(bank, Vector2i.ONE), fight.men.size())
	for i in fight.men.size():
		fight.men[i].post = spots[i % spots.size()]
		sim.settler_by_id(fight.men[i].id).pos = Vector2(fight.men[i].post)


# --- What the governor can do ------------------------------------------------


static func choices(sim: Colony) -> Array[Order]:
	var fight := sim.war.battle
	if fight == null or fight.order != Order.WAITING:
		return []
	if fight.kind == Battle.Kind.TOWN:
		return [Order.STORM, Order.LEAVE]
	return []


static func problem(sim: Colony, order: Order) -> String:
	return "" if choices(sim).has(order) else "It's too late for that."


static func choose(sim: Colony, order: Order) -> String:
	var wrong := problem(sim, order)
	if wrong != "":
		return wrong
	_give(sim, sim.war.battle, order)
	return ""


static func _give(sim: Colony, fight: Battle, order: Order) -> void:
	fight.order = order
	fight.tick = 0
	fight.shut_by = W.SHUTS_AFTER
	match order:
		Order.LEAVE:
			if fight.burns_town:
				War.turned_back(sim)
			_finish(sim, fight)
			return
		Order.STORM:
			War.stormed(sim)
	_deploy(sim, fight)


## Those who would, the best first: whoever has a gun or can be given one, and a few with
## halberds to push people off a wall. The men at the bulwarks have a gun each, and stay there.
static func _who_fights(sim: Colony) -> Array[Settler]:
	var fight := sim.war.battle
	var there: Dictionary[int, bool] = {}
	for man in fight.men:
		there[man.id] = not man.is_hurt
	var fit: Array[Settler] = []
	if fight.kind == Battle.Kind.TOWN:
		for man in fight.men:
			fit.append(sim.settler_by_id(man.id))
		return fit.slice(0, sim.war.arms + W.HALBERDS)
	fit = Militia.fighters(sim).filter(func(each: Settler) -> bool: return there.get(each.id, false))
	var guards := Militia.guards(sim)
	var arms := Militia.arms_free(sim) if Militia.has_arms_near(sim, fight.place) else 0
	var halberds := W.HALBERDS if arms > 0 and guarded(sim) != Approach.Way.WALK else 0
	var found: Array[Settler] = []
	for each in fit:
		if guards.has(each) or Militia.has_gun(each):
			found.append(each)
		elif arms > 0:
			arms -= 1
			found.append(each)
		elif halberds > 0:
			halberds -= 1
			found.append(each)
	return found


## Whether a wall is between them and what they are after: WALK if there is none, CLIMB if they could get over it,
## or HELD.
static func guarded(sim: Colony) -> Approach.Way:
	var fight := sim.war.battle
	var land := Approach.lay(sim)
	return Approach.way_over(sim, land.part_at(fight.from), land.part_at(fight.place))


## Whether men would go to keep them off it. It may be too far from everyone else.
static func can_help(sim: Colony) -> bool:
	return WorldMap.distance(sim.war.battle.place, middle(sim)) <= W.HELPS_WITHIN


## How an old soldier would put it, before their town: 0 is hopeless, 1 is doubtful, 2 is fair and 3 is good. He
## goes by numbers and training.
static func outlook(sim: Colony) -> int:
	var fight := sim.war.battle
	var those := _who_fights(sim)
	var count := those.size()
	var guns := mini(count, sim.war.arms + those.filter(Militia.has_gun).size())
	var ours := guns * (1.0 + Militia.average_skill(sim, those) / 80.0) + (count - guns) * 0.6
	var odds := ours * 0.9 / (minf(fight.size, W.ENGAGED + fight.size * 0.1) * 0.7)
	return 0 if odds < 0.55 else (1 if odds < 0.95 else (2 if odds < 1.6 else 3))


## Gives out the guns, and sends everyone where they should be. The guards have theirs by them, and
## so do hunters and the watch.
static func _deploy(sim: Colony, fight: Battle) -> void:
	var guards: Array[Settler] = []
	if fight.kind != Battle.Kind.TOWN:
		guards = Militia.guards(sim)
	var arms := sim.war.arms if fight.kind == Battle.Kind.TOWN else Militia.arms_free(sim)
	var who := _who_fights(sim)
	for settler in guards:  # They keep to their places whatever the others do.
		if not who.has(settler) and fight.man(settler.id) != null:
			who.append(settler)
	for settler in who:
		var man := fight.man(settler.id)
		var is_guard := guards.has(settler)
		if is_guard and not fight.lit.has(settler.site):
			man.bulwark = sim.building_by_id(settler.site).cell
		var has_own := is_guard or fight.kind != Battle.Kind.TOWN and Militia.has_gun(settler)
		man.weapon = Weapon.MUSKET if has_own or arms > 0 else Weapon.HALBERD
		arms -= int(not has_own)
		man.load = sim.rng.randi_range(0, 25)
		if fight.kind != Battle.Kind.TOWN and not has_own:
			man.load += W.ARMING if not fight.goes_on else W.ARMING_AT_WORK
		settler.task = Settler.Task.FIGHT
		settler.path.clear()
	_send_to_posts(sim, fight)


## Everyone to his place: the guards to their bulwarks, the others with guns and halberds to where they fight, and the rest under cover.
static func _send_to_posts(sim: Colony, fight: Battle) -> void:
	var armed: Array[Battle.Man] = []
	var others: Array[Battle.Man] = []
	for man in fight.men:
		if man.bulwark != Battle.NOWHERE and not man.is_hurt:
			var place := Militia.place_at(sim, man.bulwark)
			_send(sim, [man] as Array[Battle.Man], [place if place != Colony.NOWHERE else man.post] as Array[Vector2i])
		elif not man.is_hurt:
			(armed if man.weapon != Weapon.NONE else others).append(man)
	armed.sort_custom(func(a: Battle.Man, b: Battle.Man) -> bool: return [int(a.weapon), a.id] < [int(b.weapon), b.id])
	_send(sim, armed, _posts(sim, fight, armed.size()))
	if fight.kind == Battle.Kind.TOWN:
		_send(sim, others, Tasks.cells_around(sim, Rect2i(middle(sim), Vector2i.ONE), 60))
	else:
		_hide(sim, fight, others)


static func _send(sim: Colony, men: Array[Battle.Man], places: Array[Vector2i]) -> void:
	for i in men.size():
		var settler := sim.settler_by_id(men[i].id)
		if settler != null:
			men[i].post = places[i % places.size()]
			men[i].path = sim.map.find_path(settler.cell(), men[i].post)


# --- Hiding ------------------------------------------------------------------


## Whether people could shut themselves in there.
static func _can_hide_in(fight: Battle, building: Building) -> bool:
	return building.done and building.def()["covered"] and not Palisade.is_part(building) and not fight.lit.has(building.id)


## Those with no gun run for the nearest roof that they would get to before the raiders, and sooner for one
## that raiders can't walk to. No arrow gets through a door, but the thatch burns. When there is no more
## room, they crowd together behind a wall, or by the stores.
static func _hide(sim: Colony, fight: Battle, men: Array[Battle.Man]) -> void:
	if men.is_empty():
		return
	var land := Approach.lay(sim)
	var out := land.part_at(fight.from)
	var room: Dictionary[int, int] = {}
	var gaps: Dictionary[int, float] = {}  ## How far the nearest of them is from each.
	var roofs: Array[Building] = []
	for each in sim.buildings:
		if _can_hide_in(fight, each):
			roofs.append(each)
			room[each.id] = maxi(W.HIDES_IN, int(each.def()["homes"]))
			gaps[each.id] = INF
			for foe in fight.foes:
				if foe.does not in [Does.DOWN, Does.GONE, Does.FLEES]:
					gaps[each.id] = minf(gaps[each.id], foe.pos.distance_to(each.middle()))
	for man in fight.men:
		if man.hides != 0 and not men.has(man) and room.has(man.hides):
			room[man.hides] -= 1
	var crowd := _where_to_crowd(sim, fight)
	var is_walled := land.part_at(crowd[0]) != out
	for i in men.size():
		var settler := sim.settler_by_id(men[i].id)
		if settler == null:
			continue
		var here := settler.cell()
		var spot := crowd[i % crowd.size()]
		var least := settler.pos.distance_to(Vector2(spot)) + W.NO_ROOF if is_walled and sim.map.reachable(here, spot) else INF
		men[i].hides = 0
		for each in roofs:
			var far := settler.pos.distance_to(each.middle())
			var is_open := land.part_at(Approach.place_by(sim, each)) == out
			if room[each.id] <= 0 or is_open and far > gaps[each.id]:
				continue
			far += W.OPEN_DOOR if is_open else 0.0
			if far >= least:
				continue
			var doors := sim.map.cells_beside(each.rect()).filter(func(cell: Vector2i) -> bool: return sim.map.reachable(here, cell))
			if not doors.is_empty():
				least = far
				men[i].hides = each.id
				spot = doors[0]
				for door: Vector2i in doors:
					if WorldMap.distance(door, here) < WorldMap.distance(spot, here):
						spot = door
		if men[i].hides != 0:
			room[men[i].hides] -= 1
		men[i].post = spot
		men[i].path = sim.map.find_path(here, spot)


## Whether someone is in a building with the door shut, where nobody can see him.
static func is_hidden(sim: Colony, man: Battle.Man) -> bool:
	if man.hides == 0 or man.is_hurt or not man.path.is_empty():
		return false
	var house := sim.building_by_id(man.hides)
	var settler := sim.settler_by_id(man.id)
	return house != null and settler != null and house.rect().grow(1).has_point(settler.cell())


## For those who find no roof: the middle of the colony, if a wall is in the way of getting there, or else behind the stores.
static func _where_to_crowd(sim: Colony, fight: Battle) -> Array[Vector2i]:
	var land := Approach.lay(sim)
	var heart := middle(sim)
	if land.part_at(heart) == land.part_at(fight.from):
		heart = Tasks.gathering_cell(sim)
	var is_walled := land.part_at(heart) != land.part_at(fight.from)
	var part := land.part_at(heart)
	var cells := Tasks.cells_around(sim, Rect2i(heart, Vector2i.ONE) if is_walled else sim.buildings[0].rect(), 60)
	var dry := cells.filter(func(cell: Vector2i) -> bool: return not sim.map.is_water(cell) and (not is_walled or land.part_at(cell) == part))
	return dry if not dry.is_empty() else [Tasks.gathering_cell(sim)] as Array[Vector2i]


## Those who were hiding in a building that is burning run for another.
static func _drive_out(sim: Colony, fight: Battle, house: int) -> void:
	var those := fight.men.filter(func(man: Battle.Man) -> bool: return man.hides == house and not man.is_hurt)
	for man: Battle.Man in those:
		man.hides = 0
	_hide(sim, fight, those)
	var tower := sim.building_by_id(house)
	if tower.kind not in [Defs.WATCHTOWER, Defs.BULWARK]:
		return
	var down := fight.men.filter(func(man: Battle.Man) -> bool: return man.bulwark == tower.cell and not man.is_hurt)
	for man: Battle.Man in down:  # They go on fighting from the ground.
		man.bulwark = Battle.NOWHERE
	if not down.is_empty():
		_send(sim, down, _posts(sim, fight, down.size()))


# --- From house to house -----------------------------------------------------


## Whether they break into the buildings that people hide in, and not only shoot at whoever is outside.
static func _goes_house_to_house(sim: Colony, fight: Battle) -> bool:
	return sim.picks_work and fight.is_all_out()


## By the door of one of the closest buildings with people in it that he can walk to, or NOWHERE. They don't all go to the same.
static func _house_to_break_into(sim: Colony, field: Field, foe: Battle.Foe, part: int) -> Vector2i:
	var near: Array[Array] = []
	for id in field.houses:
		var house := sim.building_by_id(id)
		if house != null and field.land.part_at(Approach.place_by(sim, house)) == part:
			near.append([foe.pos.distance_to(house.middle()), id])
	if near.is_empty():
		return Colony.NOWHERE
	near.sort()
	var doors := sim.map.cells_beside(sim.building_by_id(near[foe.id % mini(near.size(), GROUPS)][1]).rect())
	return doors[foe.id % doors.size()] if not doors.is_empty() else Colony.NOWHERE


## Enough of them at a door get in after a while. They kill some of those inside, drive out the rest, and burn the place if
## they have fire left, but no food.
static func _break_into_houses(sim: Colony, fight: Battle, field: Field) -> void:
	if field.houses.is_empty() or fight.is_over or fight.tick % W.LOOKS_AT_DOORS != 0:
		return
	for id: int in field.houses.keys():
		var house := sim.building_by_id(id)
		if house == null:
			continue
		var part := field.land.part_at(Approach.place_by(sim, house))
		var reach := Rect2(house.rect()).grow(W.AT_THE_DOOR)
		var there := 0
		for foe in field.standing:
			there += int(foe.does in [Does.COMES, Does.SHOOTS] and reach.has_point(foe.pos) and field.land.part_at(Vector2i(foe.pos.round())) == part)
		if there < W.BREAK_IN:
			continue
		fight.doors[id] = fight.doors.get(id, 0) + W.LOOKS_AT_DOORS
		if fight.doors[id] < W.BREAKING_IN:
			continue
		fight.doors.erase(id)
		fight.sacked += 1
		for man: Battle.Man in fight.men.duplicate():
			if man.hides == id and field.hidden.has(man.id) and sim.rng.randi_range(1, 100) <= W.BREAK_IN_KILLS:
				_kill(sim, fight, field, man.id)
		if fight.burns > 0 and Fire.can_burn(house) and not house.is_food_store() and (Repairs.wears(house) or house.kind == Defs.HOMESTEAD) and not house.broken and not fight.lit.has(id):
			fight.lit.append(id)
			fight.burns -= 1
		_drive_out(sim, fight, id)
		sim.revision += 1


# --- Where those with guns stand ---------------------------------------------


## At the wall that is in the raiders' way, by what they are after if there is none, or out in the open.
static func _posts(sim: Colony, fight: Battle, count: int) -> Array[Vector2i]:
	var land := Approach.lay(sim)
	var target := sim.building_by_id(fight.target)
	var base := middle(sim)
	var into := land.part_at(base)
	if can_help(sim):
		base = fight.place if target == null else Approach.place_by(sim, target)
		into = land.part_at(fight.place) if land.part_at(fight.place) != Approach.NO_LAND else land.part_at(base)
	var wall := land.between(land.part_at(fight.from), into)
	var spots: Array[Vector2i] = []
	match fight.order:
		Order.STORM:
			for man in fight.men:
				spots.append(man.post)
		_:
			if not wall.is_empty():
				return _along_the_wall(sim, fight, wall, base, count)
			for each in sim.buildings:
				if each.done and not each.is_open() and WorldMap.distance(each.cell, base) <= 12.0:
					spots.append_array(sim.map.cells_beside(each.rect()).filter(func(cell: Vector2i) -> bool: return land.part_at(cell) == into))
			spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return WorldMap.distance(a, fight.from) < WorldMap.distance(b, fight.from)
			)
			spots = spots.slice(0, maxi(10, count))
	return spots if not spots.is_empty() else Tasks.cells_around(sim, Rect2i(base, Vector2i.ONE), maxi(4, count))


## Places at a wall for those with no bulwark, where nobody else protects it: some men where they are
## coming, and the rest spread out along it.
static func _along_the_wall(sim: Colony, fight: Battle, wall: Dictionary[Vector2i, Array], base: Vector2i, count: int) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	var open := Palisade.bare(sim).filter(func(cell: Vector2i) -> bool: return wall.has(cell))
	for post: Vector2i in open if not open.is_empty() else wall.keys():
		var beside := wall[post]
		if sim.map.is_walkable(beside[0]) and sim.map.reachable(base, beside[0]) and not steps.has(beside[0]):
			steps.append(beside[0])
	if steps.is_empty():
		return Tasks.cells_around(sim, Rect2i(base, Vector2i.ONE), maxi(4, count))
	steps.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return WorldMap.distance(a, fight.from) < WorldMap.distance(b, fight.from))
	var spots := steps.slice(0, mini(steps.size(), ceili(count * W.WHERE_THEY_COME / 100.0)))
	var gaps: Dictionary[Vector2i, float] = {}
	for step in steps:
		gaps[step] = 1000.0
		for spot in spots:
			gaps[step] = minf(gaps[step], WorldMap.distance(step, spot))
	while spots.size() < count:
		var best := steps[0]
		for step in steps:
			if gaps[step] > gaps[best]:
				best = step
		if gaps[best] < 1.0:  # Someone is everywhere already.
			spots.append(steps[spots.size() % steps.size()])
			continue
		spots.append(best)
		for step in steps:
			gaps[step] = minf(gaps[step], WorldMap.distance(step, best))
	return spots


# --- One tick ----------------------------------------------------------------


static func fight(sim: Colony) -> void:
	var fight := sim.war.battle
	fight.tick += 1
	if fight.order == Order.WAITING:
		if fight.tick >= W.WAITS:  # There is nobody to ask.
			choose(sim, Order.LEAVE if fight.kind == Battle.Kind.TOWN else Order.SHUT)
		return
	if fight.is_creeping:
		_creep(sim, fight)
		return
	if fight.is_small() and sim.picks_work and not fight.is_over and fight.tick % W.LOOKS_UP == 0:
		_notice_them(sim, fight)
	var field := _look_over(sim, fight)
	_see_to_gates(sim, fight, field)
	if fight.gates_shut and not field.wall.is_empty() and not fight.is_over:
		if fight.tick % W.LOOKS_FOR_WAY == 0:
			_look_for_a_way(sim, fight, field)
		if fight.tick % W.CLIMBS_EVERY == 0:
			_send_over(sim, fight, field)
	_look_for_something_to_burn(sim, fight, field)
	_break_into_houses(sim, fight, field)
	for man: Battle.Man in fight.men.duplicate():
		if field.by_id.has(man.id):
			_man_acts(sim, fight, field, man, field.by_id[man.id])
	for foe in fight.foes:
		_foe_acts(sim, fight, field, foe)
	_fire_the_guns(sim, fight, field)
	_fire_the_cannon(sim, fight, field)
	if not fight.is_over:
		_lose_heart(sim, fight, field)
	if sim.war.battle != fight:
		return
	var is_done := fight.foes.all(func(each: Battle.Foe) -> bool: return each.does in [Does.GONE, Does.DOWN] or each.does == Does.FLEES and fight.kind != Battle.Kind.TOWN)
	if is_done or fight.tick >= W.TOO_LONG or fight.men_broke and fight.kind == Battle.Kind.TOWN and fight.tick >= W.LASTS[fight.kind]:
		_finish(sim, fight)


## Those who broke run on until they are out of sight, while everyone else goes back to work.
static func see_off(sim: Colony) -> void:
	var fight := sim.war.leaving
	if fight == null:
		return
	fight.tick += 1
	for foe in fight.foes:
		if foe.does == Does.FLEES:
			_flee(sim, fight, foe)
	if fight.tick >= W.TOO_LONG * 2 or not fight.foes.any(func(each: Battle.Foe) -> bool: return each.does == Does.FLEES):
		sim.war.leaving = null


static func _look_over(sim: Colony, fight: Battle) -> Field:
	var field := Field.new()
	for settler in sim.settlers:
		field.by_id[settler.id] = settler
	field.land = Approach.lay(sim)
	field.out = field.land.part_at(fight.from)
	for man in fight.men:
		if field.by_id.has(man.id):
			field.parts[man.id] = field.land.part_at(field.by_id[man.id].cell())
			if is_hidden(sim, man):
				field.hidden[man.id] = true
				if _goes_house_to_house(sim, fight):
					field.houses[man.hides] = field.houses.get(man.hides, 0) + 1
	for made in Palisade.standing(sim):
		for cell in made.up:
			if not sim.map.is_walkable(cell):
				field.wall[cell] = true
			if Palisade.is_up(made, cell, Palisade.Part.GATE):
				field.gates[cell] = true
	for foe in fight.foes:
		if fight.is_all_out() and foe.does in [Does.COMES, Does.SHOOTS]:
			var there := foe.path[-1] if not foe.path.is_empty() else Vector2i(foe.pos.round())
			field.taken[there] = field.taken.get(there, 0) + 1
		if foe.does in [Does.COMES, Does.SHOOTS]:
			var is_in := _is_in(field, foe)
			if is_in:
				field.over.append(foe)
				field.up[foe.id] = true
			elif foe.over == Battle.NOWHERE and (fight.is_all_out() or field.up.size() < mini(W.ENGAGED, maxi(4, fight.size / 2))) and not _robs(sim, fight, field, foe):
				field.up[foe.id] = true
			field.standing.append(foe)
		elif foe.does in [Does.LOOTS, Does.CLIMBS, Does.TORCHES]:
			if foe.does == Does.CLIMBS or _is_in(field, foe):
				field.over.append(foe)
			field.standing.append(foe)
	if fight.torch != 0:
		var is_wall := _is_bulwark(sim, fight.torch)
		for foe in field.standing:
			if field.torchers.size() < W.TORCHERS and not _is_looter(fight, foe) and foe.over == Battle.NOWHERE and (not is_wall or not _is_in(field, foe)):
				field.torchers[foe.id] = true
	return field


## Whether one of them has got past a wall.
static func _is_in(field: Field, foe: Battle.Foe) -> bool:
	return foe.is_in or field.land.part_at(Vector2i(foe.pos.round())) not in [field.out, Approach.NO_LAND]


## Whether one of them goes for what they came to rob, and not for the people. If it is behind a
## wall, it is whoever gets over.
static func _robs(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> bool:
	if fight.target == 0 or sim.building_by_id(fight.target) == null:
		return false
	var there := field.land.part_at(fight.place)
	if fight.men.is_empty() or there in [field.out, Approach.NO_LAND]:
		return _is_looter(fight, foe)
	return field.land.part_at(Vector2i(foe.pos.round())) == there


## Six in ten of those who come to rob go straight for what they came for.
static func _is_looter(fight: Battle, foe: Battle.Foe) -> bool:
	return fight.target != 0 and foe.id % 5 < 3


## A gate is shut once nobody else is coming in by it, or when raiders are close, or when it can't wait any longer.
## One in a wall farther in is shut only if raiders get over the wall before it.
static func _see_to_gates(sim: Colony, fight: Battle, field: Field) -> void:
	if fight.kind in [Battle.Kind.SNIPE, Battle.Kind.TOWN] or fight.order != Order.SHUT or fight.is_over or fight.men.is_empty():
		return
	var shutting: Array[Vector2i] = []
	var is_open := false
	for gate in field.gates:
		if field.wall.has(gate) or fight.broken.has(gate):
			continue
		var is_front := field.land.beside[gate].has(field.out)
		var is_close := field.standing.any(func(foe: Battle.Foe) -> bool:
			return foe.pos.distance_to(Vector2(gate)) <= W.GATE_NEAR and (is_front or _is_in(field, foe))
		)
		var is_used := fight.men.any(func(man: Battle.Man) -> bool: return not man.is_hurt and man.path.has(gate))
		if is_close or is_front and (not is_used or fight.tick >= fight.shut_by):
			shutting.append(gate)
		elif is_front:
			is_open = true
	fight.gates_shut = not is_open
	if not shutting.is_empty():
		_shut(sim, fight, field, shutting)


static func _shut(sim: Colony, fight: Battle, field: Field, gates: Array[Vector2i]) -> void:
	for foe in fight.foes:  # Whoever is in the way is pushed back out.
		var cell := Vector2i(foe.pos.round())
		if gates.has(cell):
			foe.pos = Vector2(field.land.beside[cell].get(field.out, _beside(sim, cell, fight.from)))
			foe.path.clear()
	for man in fight.men:
		if field.by_id.has(man.id) and gates.has(field.by_id[man.id].cell()):
			field.by_id[man.id].pos = Vector2(_beside(sim, field.by_id[man.id].cell(), man.post))
	fight.shut.append_array(gates)
	Palisade.shut(sim, gates, true)
	for cell in gates:
		field.wall[cell] = true
	var late: Array[Battle.Man] = []
	for man in fight.men:  # Whoever is too late has to hide where they can.
		if man.is_hurt or not field.by_id.has(man.id) or not gates.any(man.path.has):
			continue
		man.path = sim.map.find_path(field.by_id[man.id].cell(), man.post)
		if man.path.is_empty() and field.by_id[man.id].cell() != man.post:
			man.is_out = true
			man.bulwark = Battle.NOWHERE
			late.append(man)
	_hide(sim, fight, late)


## The cell beside this one that is closest to somewhere.
static func _beside(sim: Colony, cell: Vector2i, toward: Vector2i) -> Vector2i:
	var best := cell
	for step in WorldMap.ORTHOGONAL:
		if sim.map.is_walkable(cell + step) and (best == cell or WorldMap.distance(cell + step, toward) < WorldMap.distance(best, toward)):
			best = cell + step
	return best


# --- Over the wall -----------------------------------------------------------


## The best way to get at people behind a wall. They go round it if that isn't too far. If it
## is, they climb over wherever nobody at a bulwark could stop them, or break in a gate there.
## Only a great many would climb where they are shot at.
static func _look_for_a_way(sim: Colony, fight: Battle, field: Field) -> void:
	var lead: Battle.Foe = null
	for foe in field.standing:
		if not _is_in(field, foe) and (lead == null or foe.pos.distance_squared_to(Vector2(fight.place)) < lead.pos.distance_squared_to(Vector2(fight.place))):
			lead = foe
	if lead == null:
		return
	var here := Vector2i(lead.pos.round())
	var target := sim.building_by_id(fight.target)
	var goal := fight.place
	var near := _closest_man(fight, field, lead.pos, 200.0, field.out)
	if target != null:
		goal = Approach.place_by(sim, target)
	elif near >= 0:
		goal = field.by_id[near].cell()
	elif field.land.part_at(goal) == field.out:  # They have the place, and nobody is about. They see who is behind a wall.
		near = _closest_man(fight, field, lead.pos, W.CALLED)
		goal = field.by_id[near].cell() if near >= 0 and fight.torch == 0 else goal
	if _is_short(sim, here, goal):
		fight.way = Battle.Way.ROUND
		return
	var bare: Dictionary[Vector2i, bool] = {}
	var is_rushed := {}
	for made in Palisade.standing(sim):
		var covered := Palisade.cover(made, func(cell: Vector2i) -> float: return Palisade.reach_of(_men_at(fight, field, cell)))
		for cell in made.up:
			if not covered.has(cell) and not Palisade.is_up(made, cell, Palisade.Part.BULWARK):
				bare[cell] = true
			elif Palisade.is_up(made, cell, Palisade.Part.POST):  # Nobody could stand at a gate to break it in there.
				is_rushed[cell] = true
	if _go_for(sim, fight, field, here, goal, bare.keys()):
		fight.way = Battle.Way.FORCE if fight.shut.has(fight.into) else Battle.Way.CLIMB
		return
	fight.way = Battle.Way.NONE
	if field.standing.size() < W.RUSH_FROM or not _go_for(sim, fight, field, here, goal, is_rushed.keys()):
		return
	var most := 0  # Those who would be shooting at them.
	for man in fight.men:
		if man.bulwark != Battle.NOWHERE and not man.is_hurt and WorldMap.distance(man.bulwark, fight.into) <= W.BULWARK_REACH:
			most += 1
	if field.standing.size() >= most * W.RUSH_ODDS:
		fight.way = Battle.Way.RUSH


## Picks the part of a wall that is least out of their way, of these. Returns false if none would do.
static func _go_for(sim: Colony, fight: Battle, field: Field, here: Vector2i, goal: Vector2i, those: Array) -> bool:
	var least := INF
	var spare := INF
	fight.into = Battle.NOWHERE
	for cell: Vector2i in those:
		if not field.wall.has(cell):
			continue
		var made := Palisade.wall_at(sim, cell)
		var angle := deg_to_rad(made.up[cell][Palisade.Up.ANGLE])
		var across := Vector2.from_angle(angle).orthogonal()
		var side := 1.0 if (Vector2(here - cell)).dot(across) >= 0.0 else -1.0
		var out := _on_side(sim, field, cell, across * side)
		var inside := _on_side(sim, field, cell, across * -side)
		if inside == Battle.NOWHERE:
			inside = _over_the_roof(sim, field, cell, across * -side)
		if out == Battle.NOWHERE or inside == Battle.NOWHERE or not sim.map.reachable(here, out):
			continue
		var far := WorldMap.distance(here, out) + WorldMap.distance(inside, goal) - (6.0 if fight.shut.has(cell) else 0.0)
		if not sim.map.reachable(inside, goal):  # Another wall is behind it.
			far += 60.0
			if sim.map.reachable(inside, out):
				continue
		elif sim.map.reachable(here, goal) and not _is_short(sim, inside, goal):
			continue
		if far < least:
			least = far
			spare = far
			fight.into = cell
			fight.into_out = out
			fight.into_in = inside
	return spare < INF


static func _on_side(sim: Colony, field: Field, cell: Vector2i, way: Vector2) -> Vector2i:
	var best := Battle.NOWHERE
	var most := 0.3
	for step in Approach.ROUND:
		var straight := Vector2(step).normalized().dot(way)
		if straight > most and WorldMap.WHOLE.has_point(cell + step) and sim.map.is_walkable(cell + step) and not field.wall.has(cell + step):
			most = straight
			best = cell + step
	return best


## Where someone gets down who climbs over with a building right behind the wall.
static func _over_the_roof(sim: Colony, field: Field, cell: Vector2i, way: Vector2) -> Vector2i:
	for far in range(2, ROOFS + 1):
		var spot := Vector2i((Vector2(cell) + way * far).round())
		if WorldMap.WHOLE.has_point(spot) and sim.map.is_walkable(spot) and not field.wall.has(spot):
			return spot
	return Battle.NOWHERE


## Whether there is a way between two places that isn't far out of the straight line.
static func _is_short(sim: Colony, from: Vector2i, to: Vector2i) -> bool:
	if from == to:
		return true
	return sim.map.reachable(from, to) and sim.map.find_path(from, to).size() <= WorldMap.distance(from, to) + W.WAY_ROUND


## How many are at a bulwark and still on their feet.
static func _men_at(fight: Battle, field: Field, bulwark: Vector2i) -> int:
	return fight.men.filter(func(man: Battle.Man) -> bool:
		return man.bulwark == bulwark and not man.is_hurt and field.by_id.has(man.id) and field.by_id[man.id].pos.distance_to(Vector2(bulwark)) <= 3.0
	).size()


## Whether any of ours is up on a bulwark, and on his feet. Nobody else can shoot over a wall.
static func _shoots_from_the_wall(fight: Battle) -> bool:
	return fight.men.any(func(man: Battle.Man) -> bool: return man.bulwark != Battle.NOWHERE and not man.is_hurt)


## Now and then some of them try it.
static func _send_over(sim: Colony, fight: Battle, field: Field) -> void:
	if fight.way not in [Battle.Way.CLIMB, Battle.Way.FORCE, Battle.Way.RUSH] or fight.into == Battle.NOWHERE:
		return
	var near := field.standing.filter(func(foe: Battle.Foe) -> bool:
		return foe.does in [Does.COMES, Does.SHOOTS] and foe.over == Battle.NOWHERE and not _is_in(field, foe)
	)
	near.sort_custom(func(a: Battle.Foe, b: Battle.Foe) -> bool: return [a.pos.distance_squared_to(Vector2(fight.into_out)), a.id] < [b.pos.distance_squared_to(Vector2(fight.into_out)), b.id])
	var most := W.RUSHERS if fight.way == Battle.Way.RUSH else clampi(fight.size / 3, 3, W.CLIMBERS)
	if fight.is_all_out() and fight.way == Battle.Way.CLIMB and not _shoots_from_the_wall(fight):
		most = W.SWARMS
	for foe: Battle.Foe in near.slice(0, most):
		foe.does = Does.COMES
		foe.over = fight.into
		foe.onto = fight.into_in
		foe.path = sim.map.find_path(Vector2i(foe.pos.round()), fight.into_out)


## How far it is to the nearest of ours with something to fight with, and on his feet.
static func _nearest_guard(fight: Battle, field: Field, from: Vector2) -> float:
	var least := 1000.0
	for man in fight.men:
		if man.weapon != Weapon.NONE and not man.is_hurt and not man.is_out and field.by_id.has(man.id):
			least = minf(least, from.distance_to(field.by_id[man.id].pos))
	return least


## Up and over. Nobody inside can reach him until he is down, as there is nothing behind the logs to stand on.
static func _climb(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	if not field.wall.has(foe.over):  # Someone has broken it in already.
		_give_up_climbing(foe)
		return
	foe.load -= 1
	if foe.load <= 0:
		if fight.shut.has(foe.over):
			fight.shut.erase(foe.over)
			fight.broken.append(foe.over)
			field.wall.erase(foe.over)
			Palisade.shut(sim, [foe.over] as Array[Vector2i], false)
			fight.way = Battle.Way.ROUND
			fight.broke_in += 1
			_give_up_climbing(foe)
			return
		foe.pos = Vector2(foe.onto)
		foe.path.clear()
		foe.is_in = true
		_give_up_climbing(foe)
		foe.load = sim.rng.randi_range(W.BOW_LOADS.x, W.BOW_LOADS.y)
		fight.got_over += 1


static func _give_up_climbing(foe: Battle.Foe) -> void:
	foe.does = Does.COMES
	foe.over = Battle.NOWHERE
	foe.onto = Battle.NOWHERE


# --- Ours --------------------------------------------------------------------


static func _man_acts(sim: Colony, fight: Battle, field: Field, man: Battle.Man, settler: Settler) -> void:
	if man.is_hurt:
		return
	man.load = maxi(0, man.load - 1)
	if not man.path.is_empty():
		settler.pos = sim.map.walk(settler.pos, man.path, W.RUNS * (B.SICK_WALKS if settler.sick > 0 else 100) / 100)
		return
	if man.weapon == Weapon.NONE or fight.is_over:
		return
	var keeps := man.bulwark != Battle.NOWHERE
	var goes_out := (fight.order == Order.STORM or fight.kind == Battle.Kind.SNIPE) and not keeps
	var is_at_hand := man.weapon == Weapon.HALBERD or goes_out or not field.over.is_empty()
	if is_at_hand:
		var close := _closest_foe(field, settler.pos, W.REACH)
		if close != null:
			if (fight.tick + man.id) % W.BLOW_EVERY == 0:
				var did_hit := sim.rng.randi_range(1, 100) <= (W.HALBERDS_HIT if man.weapon == Weapon.HALBERD else W.BUTTS_HIT)
				fight.shoot(Battle.Shot.BLOW, settler.pos, close.pos, did_hit)
				man.at = close.id
				if did_hit:
					_bring_down(sim, fight, close)
			return
	if (fight.tick + man.id) % THINKS != 0:
		return
	if man.weapon == Weapon.MUSKET:
		var reach := W.BULWARK_SHOOTS if keeps else W.MUSKET_RANGE
		var seen := _with_fire(field, settler.pos, reach) if keeps else null
		if seen == null:
			seen = _closest_foe(field, settler.pos, reach, keeps or fight.kind == Battle.Kind.SNIPE)  # Over a wall too, as their arrows come.
		if seen != null:
			man.at = seen.id
			if man.load == 0:
				_fire(sim, fight, man, settler, seen, reach)
			return
	if keeps:
		if settler.cell() != man.post:
			man.path = sim.map.find_path(settler.cell(), man.post)
		return
	if fight.gates_shut and not field.wall.is_empty() and not man.is_out:
		_mind_the_wall(sim, field, man, settler)
		return
	if goes_out:
		var seen := _closest_foe(field, settler.pos, 60.0)
		if seen != null:
			var gap := 1.0 if man.weapon == Weapon.HALBERD else W.MUSKET_RANGE - 3.0
			var spot := _spot(sim, settler.cell(), Vector2i(seen.pos.round()), gap)
			if spot != Colony.NOWHERE:
				man.path = sim.map.find_path(settler.cell(), spot).slice(0, 3)


## Whoever has nobody to shoot at runs to where they are getting over, and afterward back to his place.
static func _mind_the_wall(sim: Colony, field: Field, man: Battle.Man, settler: Settler) -> void:
	var to := man.post
	var least := W.RUSHES
	for foe in field.over:
		var at := foe.pos if foe.does != Does.CLIMBS else Vector2(foe.onto)
		if settler.pos.distance_to(at) < least:
			least = settler.pos.distance_to(at)
			to = Vector2i(at.round())
	if settler.cell() != to:
		man.path = sim.map.find_path(settler.cell(), to).slice(0, 5)


static func _fire(sim: Colony, fight: Battle, man: Battle.Man, settler: Settler, foe: Battle.Foe, reach: float) -> void:
	var skill := Training.skill_of(sim, settler)
	man.load = W.MUSKET_LOADS - W.TRAINING_SAVES * skill / 100 + sim.rng.randi_range(0, 10)
	man.fired = fight.tick
	var cover := W.COVER_TREE if sim.map.trees.has(Vector2i(foe.pos.round())) else 0
	var odds := W.MUSKET_HITS * (70 + skill * 6 / 10) / 100
	var did_hit := _hits(sim, odds, settler.pos.distance_to(foe.pos), reach, cover)
	fight.shoot(Battle.Shot.MUSKET, settler.pos, foe.pos, did_hit)
	if did_hit:
		_bring_down(sim, fight, foe)


## `odds` are in 1,000, for a shot from close to.
static func _hits(sim: Colony, odds: int, gap: float, reach: float, cover: int) -> bool:
	return sim.rng.randi_range(1, 1000) <= int(odds * (1.0 - 0.6 * minf(1.0, gap / reach)) * (100 - cover) / 100.0)


static func _bring_down(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	foe.does = Does.DOWN
	foe.path.clear()
	foe.is_dead = sim.rng.randi_range(1, 100) <= W.FOE_KILLS
	fight.down += 1
	fight.foe_dead += int(foe.is_dead)


## With `is_up`, he is on a bulwark or a tower, and sees over any wall.
static func _closest_foe(field: Field, from: Vector2, reach: float, is_up := false) -> Battle.Foe:
	var best: Battle.Foe = null
	var least := reach * reach
	for foe in field.standing:
		var gap := from.distance_squared_to(foe.pos)
		if gap <= least and foe.does != Does.DOWN and (is_up or not _is_walled_off(field, foe.pos, from)):
			least = gap
			best = foe
	return best


## Whoever is setting something alight. The men up on a bulwark shoot at him before anyone else.
static func _with_fire(field: Field, from: Vector2, reach: float) -> Battle.Foe:
	for foe in field.standing:
		if foe.does == Does.TORCHES and from.distance_to(foe.pos) <= reach:
			return foe
	return null


## The ship that brought them has cannon. At the first attack one of its shots brought a bough
## down among them.
static func _fire_the_guns(sim: Colony, fight: Battle, field: Field) -> void:
	if fight.kind != Battle.Kind.ATTACK or fight.is_over or sim.ship.at != Ship.At.HERE:
		return
	var often := W.GUNS_AT_THE_FORT if Fort.is_told(sim) else Vector2i(W.GUNS_FROM, W.GUNS_EVERY)
	if fight.tick < often.x or (fight.tick - often.x) % often.y != 0:
		return
	var ship := Vector2(sim.map.landing + sim.map.seaward * 3)
	var there := field.standing.filter(func(foe: Battle.Foe) -> bool:
		return foe.pos.distance_to(ship) <= W.GUN_REACH and not fight.men.any(func(man: Battle.Man) -> bool:
			return field.by_id.has(man.id) and field.by_id[man.id].pos.distance_to(foe.pos) < 3.0
		)
	)
	if there.is_empty():
		return
	var at: Vector2 = there[sim.rng.randi_range(0, there.size() - 1)].pos
	fight.guns += 1
	fight.shoot(Battle.Shot.CANNON, ship, at, true)
	for foe in field.standing:
		if foe.does != Does.DOWN and foe.pos.distance_to(at) <= W.GUN_BURST and sim.rng.randi_range(1, 100) <= 35:
			_bring_down(sim, fight, foe)
	for cell in WorldMap.cells_in(Rect2i(Vector2i(at.round()) - Vector2i.ONE, Vector2i.ONE * 3)):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
			sim.revision += 1
			break


## The one on a bulwark is fired into the thick of them, as long as there are enough men at it.
static func _fire_the_cannon(sim: Colony, fight: Battle, field: Field) -> void:
	if not sim.picks_work or fight.is_over or fight.kind == Battle.Kind.TOWN or fight.tick % W.CANNON_EVERY != 0:
		return
	for bulwark in Militia.on_walls(sim):
		if not bulwark.fitted or Fittings.is_cannon_moving(sim, bulwark) or _men_at(fight, field, bulwark.cell) < W.CANNON_CREW:
			continue
		var best: Battle.Foe = null
		var most := 0
		for foe in field.standing:
			var far := foe.pos.distance_to(Vector2(bulwark.cell))
			if far > W.CANNON_REACH or far < W.CANNON_NEAREST or _is_in(field, foe):
				continue
			var beside := field.standing.filter(func(each: Battle.Foe) -> bool: return each.pos.distance_to(foe.pos) <= W.GUN_BURST).size()
			if beside > most:
				most = beside
				best = foe
		if best == null:
			continue
		var at := best.pos
		fight.shoot(Battle.Shot.CANNON, Vector2(bulwark.cell), at, true)
		for foe in field.standing:
			if foe.does != Does.DOWN and foe.pos.distance_to(at) <= W.GUN_BURST and sim.rng.randi_range(1, 100) <= W.CANNON_HITS:
				_bring_down(sim, fight, foe)


# --- Theirs ------------------------------------------------------------------


static func _foe_acts(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	match foe.does:
		Does.COMES:
			_come_on(sim, fight, field, foe)
		Does.SHOOTS:
			_shoot(sim, fight, field, foe)
		Does.LOOTS:
			_loot(sim, fight, foe)
		Does.CLIMBS:
			_climb(sim, fight, field, foe)
		Does.TORCHES:
			_set_alight(sim, fight, field, foe)
		Does.FLEES:
			_flee(sim, fight, foe)


static func _come_on(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	var here := Vector2i(foe.pos.round())
	var is_time := (fight.tick + foe.id) % THINKS == 0
	# Until the gates are shut they come no nearer than the walls. Nobody runs in through an open gate.
	var is_open := field.wall.is_empty() or fight.gates_shut and fight.way == Battle.Way.ROUND or _is_in(field, foe) or fight.men.is_empty()
	if foe.over != Battle.NOWHERE:
		if not field.wall.has(foe.over):
			_give_up_climbing(foe)
		elif foe.path.is_empty() and foe.pos.distance_to(Vector2(foe.over)) <= 1.6:
			foe.does = Does.CLIMBS
			foe.load = (W.FORCES if fight.shut.has(foe.over) else W.CLIMB) * Repairs.works(Palisade.wall_at(sim, foe.over)) / 100
			return
		elif foe.path.is_empty():  # There is no way to it.
			_give_up_climbing(foe)
	elif _is_torcher(field, foe) and not _is_met(sim, fight, field, foe, W.PEOPLE_FIRST):
		var target := sim.building_by_id(fight.torch)
		if target != null and not foe.path.is_empty() and not _is_at(target, foe.path[-1]):
			foe.path.clear()
		if target != null and foe.path.is_empty() and is_time:
			if _is_at(target, here):
				foe.does = Does.TORCHES
				foe.load = W.TORCHING if target.kind != Defs.BULWARK else W.WALL_TORCHING + W.MAN_DOUSES * _men_at(fight, field, target.cell)
			else:
				var beside: Array = target.sown.keys() if target.is_farm() else sim.map.cells_beside(target.rect()) if target.kind != Defs.BULWARK else _outside(sim, field, target.cell)
				if not beside.is_empty():  # Otherwise his path stays empty, as it is here.
					foe.path = sim.map.find_path(here, beside[foe.id % beside.size()])
				if foe.path.is_empty():
					fight.torch = 0
	elif _robs(sim, fight, field, foe):
		if foe.path.is_empty() and is_time:
			var target := sim.building_by_id(fight.target)
			if target == null:
				_run(sim, fight, foe)
			elif target.rect().grow(1).has_point(here) or target.land.has(here):
				foe.does = Does.LOOTS
				foe.load = W.LOOTING
			else:
				var beside: Array = target.sown.keys() if not target.sown.is_empty() else WorldMap.cells_in(target.rect()) if target.kind == Defs.FIELD else sim.map.cells_beside(target.rect())
				var spot: Vector2i = beside[foe.id * (7 if target.is_farm() else 1) % beside.size()] if not beside.is_empty() else here
				if is_open or _is_short(sim, here, spot):
					foe.path = sim.map.find_path(here, spot)
					if foe.path.is_empty():
						_run(sim, fight, foe)
				else:
					foe.path = _as_far_as_the_wall(sim, field, here, spot, 1.0)
	elif field.up.has(foe.id):
		if is_time:
			var near := _closest_man(fight, field, foe.pos, _range_of(fight, foe), Approach.NO_LAND, Battle.NOWHERE, true)
			var is_crowded: bool = fight.is_all_out() and not foe.path.is_empty() and field.taken.get(here, 0) >= W.SIDE_BY_SIDE
			if near >= 0 and not is_crowded and not _passes_by(fight, field, foe, near) and not (is_open and _is_walled_off(field, foe.pos, field.by_id[near].pos)):
				foe.path.clear()
				foe.at = near
				foe.does = Does.SHOOTS
				return
		if foe.path.is_empty() and is_time or (fight.tick + foe.id) % REROUTES == 0:
			var part := field.land.part_at(here)
			var near := _closest_man(fight, field, foe.pos, 80.0, part)
			if near < 0 and field.land.part_at(fight.place) != part:  # Not anyone they could walk to.
				near = _closest_man(fight, field, foe.pos, 80.0)
			var to := field.by_id[near].cell() if near >= 0 else fight.place
			var house := _house_to_break_into(sim, field, foe, part)
			if house != Colony.NOWHERE and (near < 0 or WorldMap.distance(here, house) < WorldMap.distance(here, to)):
				foe.path = sim.map.find_path(here, house)
				to = here
			if to == here:
				pass
			elif not is_open:
				foe.path = _as_far_as_the_wall(sim, field, here, to, _range_of(fight, foe) - 0.8)
			elif field.wall.is_empty():
				var spot := _room_to_shoot(sim, field, here, to, _range_of(fight, foe) - 0.8) if fight.is_all_out() else _spot(sim, here, to, _range_of(fight, foe) - 0.8)
				if spot != Colony.NOWHERE:
					field.taken[spot] = field.taken.get(spot, 0) + 1
					foe.path = sim.map.find_path(here, spot)
			else:
				foe.path = _round_to(sim, field, here, to, _range_of(fight, foe) - 0.8)
	elif foe.path.is_empty() and is_time and foe.pos.distance_to(Vector2(fight.place)) > W.HANGS_BACK + foe.id % 8 + 1.0:
		# Spread out among the trees, not in a crowd.
		var side := Vector2(fight.from - fight.place).rotated((foe.id * 7 % 23 - 11) * 0.085).normalized()
		var spot := fight.place + Vector2i((side * (W.HANGS_BACK + foe.id % 8)).round())
		foe.path = _as_far_as_the_wall(sim, field, here, spot, 0.0)
	if _is_stopped(fight, field, foe):
		foe.path.clear()
	foe.pos = sim.map.walk(foe.pos, foe.path, W.FOE_RUNS)
	foe.load = maxi(0, foe.load - 1)


## Whether the next step would take him through a gate that is shut, or that is still open for ours to
## get in by. He may have set out for somewhere beyond it before it shut.
static func _is_stopped(fight: Battle, field: Field, foe: Battle.Foe) -> bool:
	var is_held := fight.order == Order.SHUT and not fight.gates_shut and not fight.men.is_empty()
	for i in mini(2, foe.path.size()):
		if field.wall.has(foe.path[i]) or is_held and field.gates.has(foe.path[i]):
			return true
	return false


## Somewhere this far from whoever he means to shoot, where not too many stand already.
static func _room_to_shoot(sim: Colony, field: Field, from: Vector2i, to: Vector2i, gap: float) -> Vector2i:
	var way := Vector2(from - to).normalized()
	var best := Colony.NOWHERE
	var least := INF
	for i in W.LOOKS_ROUND:
		var turn := (i / 2 + i % 2) * (0.17 if i % 2 == 0 else -0.17)
		var spot := Vector2i((Vector2(to) + way.rotated(turn) * gap).round())
		if not WorldMap.WHOLE.has_point(spot) or not sim.map.is_walkable(spot) or sim.map.is_water(spot):
			continue
		var worth: float = WorldMap.distance(from, spot) + field.taken.get(spot, 0) * 5.0
		if worth < least and sim.map.reachable(from, spot):
			least = worth
			best = spot
	return best if best != Colony.NOWHERE else _spot(sim, from, to, gap)


## The way toward somewhere, until they are this close to it or come up against a wall.
static func _as_far_as_the_wall(sim: Colony, field: Field, from: Vector2i, to: Vector2i, gap: float) -> Array[Vector2i]:
	var way := Vector2(to - from)
	var far := way.length() - gap
	var best := from
	var out := 1.0
	while out <= far:
		var cell := Vector2i((Vector2(from) + way.normalized() * out).round())
		if not WorldMap.WHOLE.has_point(cell) or field.wall.has(cell):
			break
		if sim.map.is_walkable(cell) and sim.map.reachable(from, cell):
			best = cell
		out += 0.7
	var path := sim.map.find_path(from, best)
	for i in path.size():  # Not through a gate on the way there.
		if field.gates.has(path[i]):
			return path.slice(0, i)
	return path


## The way to somewhere, round any walls, until they are this close to it with no wall between.
static func _round_to(sim: Colony, field: Field, from: Vector2i, to: Vector2i, gap: float) -> Array[Vector2i]:
	var path := sim.map.find_path(from, to)
	for i in path.size():
		if WorldMap.distance(path[i], to) <= gap and not _is_walled_off(field, Vector2(path[i]), Vector2(to)):
			return path.slice(0, i + 1)
	return path


## Whether there is a wall between two places.
static func _is_walled_off(field: Field, from: Vector2, to: Vector2) -> bool:
	if field.wall.is_empty():
		return false
	var steps := maxi(1, ceili(from.distance_to(to) * 2.0))
	for i in steps + 1:
		if field.wall.has(Vector2i(from.lerp(to, i / float(steps)).round())):
			return true
	return false


# --- Fire --------------------------------------------------------------------


## The nearest building that they can get at, now and then, while they have any burning to do. Never
## one with the stores in it: they come to take food, and a colony that lost all of its own would be done for.
## When there are a great many of them they go for any watchtower first. It has no wall before it, and its men can't
## shoot at all of them.
static func _look_for_something_to_burn(sim: Colony, fight: Battle, field: Field) -> void:
	var goes_for_towers := fight.size >= W.TOWERS_BURN_FROM and fight.kind != Battle.Kind.TOWN
	if fight.burns <= 0 and not goes_for_towers or fight.is_over or fight.torch != 0 or fight.tick % W.LOOKS_FOR_WAY != 0:
		return
	var lead: Battle.Foe = null
	for foe in field.standing:
		if foe.id % 5 >= 3 and foe.does in [Does.COMES, Does.SHOOTS] and (lead == null or foe.pos.distance_squared_to(Vector2(fight.place)) < lead.pos.distance_squared_to(Vector2(fight.place))):
			lead = foe
	if lead == null:
		return
	var here := Vector2i(lead.pos.round())
	if fight.wall_burns > 0 and _go_burn_a_bulwark(sim, fight, field, here):
		return
	var is_open := field.wall.is_empty() or fight.gates_shut
	var near := sim.buildings.filter(func(each: Building) -> bool:
		if fight.lit.has(each.id) or WorldMap.distance(each.cell, here) > W.TORCH_WITHIN:
			return false
		if each.kind == Defs.WATCHTOWER:
			return goes_for_towers and each.done and not field.land.is_behind(each.cell)
		if Farms.can_burn(each):  # What grows there, and never the shed.
			return fight.burns > 0
		return fight.burns > 0 and Fire.can_burn(each) and not each.is_food_store() and (not sim.picks_work or (Repairs.wears(each) or each.kind == Defs.HOMESTEAD) and not each.broken)
	)
	near.sort_custom(func(a: Building, b: Building) -> bool:
		return [a.kind != Defs.WATCHTOWER, WorldMap.distance(a.cell, here), a.id] < [b.kind != Defs.WATCHTOWER, WorldMap.distance(b.cell, here), b.id])
	for each: Building in near:
		var beside: Array = each.sown.keys() if each.is_farm() else sim.map.cells_beside(each.rect())
		var is_shut_in := not is_open and field.land.is_behind(each.cell)
		if not beside.is_empty() and not is_shut_in and _is_short(sim, here, beside[0]):
			_make_for(fight, field, each.id)
			return


## Whether someone who stands there can put fire to a building, or to the crop of a farm.
static func _is_at(target: Building, cell: Vector2i) -> bool:
	return target.sown.has(cell) if target.is_farm() else target.rect().grow(1).has_point(cell)


static func _make_for(fight: Battle, field: Field, id: int) -> void:
	fight.torch = id
	for foe in field.standing:
		if foe.does == Does.COMES and foe.over == Battle.NOWHERE and _is_torcher(field, foe):
			foe.path.clear()


## If a wall is between them and what they came for, they go for the bulwark that keeps them off the most of it, though
## men are shooting from it. One that is empty is no use to them, as they can climb beside it already.
static func _go_burn_a_bulwark(sim: Colony, fight: Battle, field: Field, here: Vector2i) -> bool:
	if not fight.gates_shut or field.land.part_at(fight.place) in [field.out, Approach.NO_LAND] or _is_short(sim, here, fight.place):
		return false
	var best: Building = null
	var most := -INF
	for made in Palisade.standing(sim):
		var held: Dictionary[Vector2i, float] = {}
		for cell in made.bulwarks:
			held[cell] = Palisade.reach_of(_men_at(fight, field, cell))
		var covered := Palisade.cover(made, func(cell: Vector2i) -> float: return held.get(cell, 0.0)).size()
		for cell in made.bulwarks:
			var bulwark := Palisade.bulwark_at(sim, cell)
			if held[cell] <= 0.0 or bulwark == null:
				continue
			var beside := _outside(sim, field, cell)
			if beside.is_empty() or not sim.map.reachable(here, beside[0]):
				continue
			var opens := covered - Palisade.cover(made, func(each: Vector2i) -> float: return held.get(each, 0.0) if each != cell else 0.0).size()
			var worth := opens + (W.CANNON_DRAWS if bulwark.fitted else 0) - (WorldMap.distance(here, cell) + WorldMap.distance(cell, fight.place)) / 2.0
			if worth > most:
				most = worth
				best = bulwark
	if best == null:
		return false
	_make_for(fight, field, best.id)
	return true


## The cells beside part of a wall that are on the raiders' side of it.
static func _outside(sim: Colony, field: Field, cell: Vector2i) -> Array[Vector2i]:
	return sim.map.cells_beside(Rect2i(cell, Vector2i.ONE)).filter(func(each: Vector2i) -> bool: return field.land.part_at(each) == field.out)


static func _is_bulwark(sim: Colony, id: int) -> bool:
	var what := sim.building_by_id(id)
	return what != null and what.kind == Defs.BULWARK


## Its men are driven out, and it is shut from then on. See Repairs.burn().
static func _burn_bulwark(sim: Colony, fight: Battle, bulwark: Building) -> void:
	fight.bulwarks += 1
	fight.wall_burns -= 1
	_drive_out(sim, fight, bulwark.id)
	Repairs.burn(sim, bulwark)
	for man in fight.men:  # They have left that post, but not the fight.
		var settler := sim.settler_by_id(man.id)
		if settler != null and not man.is_hurt and settler.task == Settler.Task.NONE:
			settler.task = Settler.Task.FIGHT


## Whether he leaves someone be who is behind a wall, as what they are after is on this side of it and he is on his way there.
static func _passes_by(fight: Battle, field: Field, foe: Battle.Foe, id: int) -> bool:
	var part := field.land.part_at(Vector2i(foe.pos.round()))
	return not foe.path.is_empty() and field.land.part_at(fight.place) == part and field.parts[id] not in [part, Approach.NO_LAND]


## Whether he carries fire. A few of those who didn't come to rob do.
static func _is_torcher(field: Field, foe: Battle.Foe) -> bool:
	return field.torchers.has(foe.id)


## Whether anyone stands in the way of someone with fire, and not only behind a wall, or up in the tower that he is
## about to burn.
static func _is_met(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe, reach: float) -> bool:
	var goal := sim.building_by_id(fight.torch)
	var above := goal.cell if goal != null and goal.kind in [Defs.WATCHTOWER, Defs.BULWARK] else Battle.NOWHERE
	return _closest_man(fight, field, foe.pos, reach, field.land.part_at(Vector2i(foe.pos.round())), above) >= 0


static func _set_alight(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	if fight.torch == 0 or sim.building_by_id(fight.torch) == null or _is_met(sim, fight, field, foe, W.PEOPLE_FIRST / 2.0):
		foe.does = Does.COMES
		return
	foe.load -= 1
	if foe.load <= 0 and _is_bulwark(sim, fight.torch):
		_burn_bulwark(sim, fight, sim.building_by_id(fight.torch))
		fight.torch = 0
		foe.does = Does.COMES
	elif foe.load <= 0 and sim.building_by_id(fight.torch).is_farm():
		Farms.light(sim, sim.building_by_id(fight.torch), Vector2i(foe.pos.round()), W.TORCH_SPREADS)
		fight.crops += 1
		fight.burns -= 1
		fight.torch = 0
		foe.does = Does.COMES
	elif foe.load <= 0:
		fight.lit.append(fight.torch)
		if sim.building_by_id(fight.torch).kind != Defs.WATCHTOWER:
			fight.burns -= 1
		_drive_out(sim, fight, fight.torch)
		fight.torch = 0
		foe.does = Does.COMES
		sim.revision += 1


static func _range_of(fight: Battle, foe: Battle.Foe) -> float:
	if fight.is_all_out():
		return lerpf(W.BOW_RANGE.x, W.REAR_RANKS, foe.id % 13 / 12.0)
	return lerpf(W.BOW_RANGE.x, W.BOW_RANGE.y, foe.id % 7 / 6.0)


static func _shoot(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	if _is_torcher(field, foe) and not _is_met(sim, fight, field, foe, W.PEOPLE_FIRST):
		foe.does = Does.COMES
		return
	foe.load -= 1
	if (fight.tick + foe.id) % W.BLOW_EVERY == 0:
		var close := _closest_man(fight, field, foe.pos, W.REACH, Approach.NO_LAND, Battle.NOWHERE, true)
		if close >= 0:
			var did_hit := sim.rng.randi_range(1, 1000) <= W.CLUBS_HIT * _steady(sim, close) / 10
			fight.shoot(Battle.Shot.BLOW, foe.pos, field.by_id[close].pos, did_hit)
			if did_hit:
				_hurt(sim, fight, field, close, _is_overrun(fight, field, foe, field.by_id[close]))
			return
	if foe.load > 0:
		return
	var at := _closest_man(fight, field, foe.pos, _range_of(fight, foe) + 1.5, Approach.NO_LAND, Battle.NOWHERE, true)
	if at < 0:
		foe.does = Does.COMES
		return
	foe.at = at
	foe.load = sim.rng.randi_range(W.BOW_LOADS.x, W.BOW_LOADS.y)
	foe.shots += 1
	var mark := field.by_id[at]
	var in_the_open := _is_overrun(fight, field, foe, mark)
	var as_many := W.HIT_IN_THE_OPEN if in_the_open else W.HIT_AS_MANY
	var aimed := W.ARROW_HITS * (W.AMBUSH_HITS if fight.on_water else 100) / 100 * mini(100, 100 * as_many / maxi(1, field.up.size())) / 100
	var did_hit := _hits(sim, aimed * _steady(sim, at) / 100, foe.pos.distance_to(mark.pos), W.BOW_RANGE.y, _cover_of(sim, fight, field, foe, mark))
	fight.shoot(Battle.Shot.ARROW, foe.pos, mark.pos, did_hit)
	if did_hit:
		_hurt(sim, fight, field, at, in_the_open)
	if fight.kind == Battle.Kind.SNIPE and foe.shots >= (W.SNIPES_EACH if fight.men.any(func(man: Battle.Man) -> bool: return man.weapon != Weapon.NONE) else 2) + foe.id % 2:
		_run(sim, fight, foe)
	elif foe.shots % 4 == 0:  # They don't stand still for long.
		var beside := sim.map.cells_beside(Rect2i(Vector2i(foe.pos.round()), Vector2i.ONE))
		if not beside.is_empty():
			foe.path = [beside[sim.rng.randi_range(0, beside.size() - 1)]] as Array[Vector2i]
			foe.does = Does.COMES


## Whether hundreds of them are all round someone, with no wall between. Then there is nowhere to fall back to, and
## nobody to drag the hurt away.
static func _is_overrun(fight: Battle, field: Field, foe: Battle.Foe, settler: Settler) -> bool:
	return fight.is_all_out() and not _is_walled_off(field, foe.pos, settler.pos)


## How easily someone is hit, as a percentage: less if he is trained.
static func _steady(sim: Colony, id: int) -> int:
	return 100 - W.TRAINING_STEADIES * Training.skill_of(sim, sim.settler_by_id(id)) / 100


## What someone has to stand behind, as a percentage of arrows stopped.
static func _cover_of(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe, settler: Settler) -> int:
	var man := fight.man(settler.id)
	var is_at_post := man != null and man.bulwark != Battle.NOWHERE and settler.cell() == man.post
	if is_at_post and Militia.bulwark_at(sim, man.bulwark) == null and not _is_walled_off(field, foe.pos, settler.pos):
		return W.COVER_TOWER  # A rail, and no more.
	if is_at_post or _is_walled_off(field, foe.pos, settler.pos):
		return W.COVER_WALL
	if fight.near_houses.is_empty():
		for each in sim.buildings:
			if each.done and not each.is_open():
				for cell in sim.map.cells_beside(each.rect()):
					fight.near_houses[cell] = true
		for wall in Palisade.standing(sim):
			for post in wall.up:
				for step in WorldMap.ORTHOGONAL:
					fight.near_houses[post + step] = true
		for house in sim.map.houses:
			for cell in sim.map.cells_beside(house):
				fight.near_houses[cell] = true
	if fight.near_houses.has(settler.cell()):
		return W.COVER_HOUSES
	return W.COVER_TREE if sim.map.trees.has(settler.cell()) else 0


## The id of the nearest of ours who is still on his feet and can be seen, or -1. Those with guns draw more of it.
## With `part`, only of those in that part of the land, and never those in the tower at `above`. With `in_sight`, nobody
## on the other side of a wall, but for the men up on a bulwark or a tower.
static func _closest_man(fight: Battle, field: Field, from: Vector2, reach: float, part := Approach.NO_LAND, above := Battle.NOWHERE, in_sight := false) -> int:
	var best := -1
	var least := reach * reach
	for man in fight.men:
		if man.is_hurt or not field.by_id.has(man.id) or part != Approach.NO_LAND and field.parts[man.id] != part:
			continue
		if man.hides != 0 and field.hidden.has(man.id) or above != Battle.NOWHERE and man.bulwark == above:
			continue
		var gap := from.distance_squared_to(field.by_id[man.id].pos)
		if gap <= reach * reach and gap * (1.0 if man.weapon != Weapon.NONE or man.is_out else 2.5) <= least:
			if in_sight and man.bulwark == Battle.NOWHERE and _is_walled_off(field, from, field.by_id[man.id].pos):
				continue
			least = gap
			best = man.id
	return best


static func _hurt(sim: Colony, fight: Battle, field: Field, id: int, in_the_open := false) -> void:
	var settler := field.by_id[id]
	var man := fight.man(id)
	if sim.rng.randi_range(1, 100) > (W.AMBUSH_KILLS if fight.on_water else W.KILLS_IN_THE_OPEN if in_the_open else W.KILLS) or Story.is_spared(sim, settler):
		fight.hurt += 1
		man.is_hurt = true
		man.path.clear()
		Health.fall_sick(sim, settler, Settler.Cause.WOUND, W.WOUND_DAYS)
		settler.task = Settler.Task.SHELTER
		return
	_kill(sim, fight, field, id)


static func _kill(sim: Colony, fight: Battle, field: Field, id: int) -> void:
	var settler := field.by_id[id]
	var man := fight.man(id)
	fight.dead.append(settler.name)
	fight.men.erase(man)
	field.by_id.erase(id)
	sim.war.lost += 1
	if settler.site >= 0:
		Health.die(sim, settler, "fighting")
		return
	# Those who fall at the town are left there.
	var party := Exploring.party_of(sim, settler)
	Tools.drop(sim, settler)
	sim.settlers.erase(settler)
	party.members.erase(id)
	party.lost.append(settler.name)
	sim.dead.append({"name": settler.name, "day": sim.day(), "of": "fighting"})
	Health.mourn(sim, settler)
	sim.revision += 1


static func _loot(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	foe.load -= 1
	if foe.load > 0:
		return
	var target := sim.building_by_id(fight.target)
	if target != null and target.is_farm():
		Farms.light(sim, target, Vector2i(foe.pos.round()), W.EACH_BURNS)
		fight.crops += 1
	elif target != null and target.is_field():
		var share := 100 / maxi(1, fight.size * 3 / 5)
		fight.trampled = mini(80, fight.trampled + share)
		target.crop.trample(share)
		sim.revision += 1
	elif target != null:
		for good in B.FRESH:
			var some := mini(W.EACH_TAKES - foe.barrels, target.amount(good))
			if some > 0:
				target.add(good, -some)
				foe.barrels += some
				fight.barrels += some
	_run(sim, fight, foe)


static func _run(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	foe.does = Does.FLEES
	foe.over = Battle.NOWHERE
	foe.path = _way_off(sim, fight, foe, Vector2i(foe.pos.round()))


## They scatter. Each makes for some place of his own among the trees, or for the canoes, and nobody runs past
## those he is running from.
static func _way_off(sim: Colony, fight: Battle, foe: Battle.Foe, here: Vector2i) -> Array[Vector2i]:
	if fight.hides.is_empty():
		fight.hides = _hides(sim, fight)
	var best := fight.from
	var least := INF
	var away := Vector2(here - fight.place).normalized()
	var apart := maxi(1, fight.hides.size() / 40)
	for i in range(foe.id % apart, fight.hides.size(), apart):  # Each knows of others.
		var hide := fight.hides[i]
		var way := Vector2(hide - here)
		var worth := way.length() + (1.0 - way.normalized().dot(away)) * 12.0
		if worth < least and sim.map.reachable(here, hide):
			least = worth
			best = hide
	return sim.map.find_path(here, best)


static func _hides(sim: Colony, fight: Battle) -> Array[Vector2i]:
	var land := Approach.lay(sim)
	var out := land.part_at(fight.from)
	var woods: Array[Vector2i] = []
	var others: Array[Vector2i] = []
	var middle := fight.from if fight.by_water else fight.place
	var seen := Sight.all_seen(sim) if sim.picks_work else ({} as Dictionary[Vector2i, bool])
	for cell in WorldMap.cells_in(Rect2i(middle, Vector2i.ONE).grow(9 if fight.by_water else int(W.HIDES.y))):
		if not WorldMap.WHOLE.has_point(cell) or not sim.map.is_walkable(cell) or sim.map.is_water(cell) or land.part_at(cell) != out:
			continue
		if fight.by_water:
			if WorldMap.ORTHOGONAL.any(func(step: Vector2i) -> bool: return WorldMap.WHOLE.has_point(cell + step) and sim.map.is_water(cell + step)):
				woods.append(cell)
		elif not seen.has(cell) if sim.picks_work else WorldMap.distance(cell, middle) >= W.HIDES.x:
			(woods if sim.map.trees.has(cell) else others).append(cell)
	return woods if woods.size() >= (1 if fight.by_water else 20) else woods + others


static func _flee(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	foe.pos = sim.map.walk(foe.pos, foe.path, W.FLEES_AT * (60 if foe.barrels > 0 else 100) / 100)
	if foe.path.is_empty() and Approach.lay(sim).part_at(Vector2i(foe.pos.round())) not in [Approach.lay(sim).part_at(fight.from), Approach.NO_LAND] and not fight.men.is_empty():
		_climb_out(sim, fight, foe)
	elif foe.path.is_empty():
		foe.does = Does.GONE


## Back over the nearest stretch of the wall, one wall at a time.
static func _climb_out(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	if foe.over != Battle.NOWHERE:
		foe.load -= 1
		if foe.load <= 0:
			foe.pos = Vector2(foe.onto)
			foe.over = Battle.NOWHERE
			foe.path = _way_off(sim, fight, foe, foe.onto)
		return
	var here := Vector2i(foe.pos.round())
	var land := Approach.lay(sim)
	var out := land.part_at(fight.from)
	var mine := land.part_at(here)
	var best := Battle.NOWHERE
	var least := INF
	for post in land.beside:
		var beside := land.beside[post]
		if not beside.has(mine) or beside.size() < 2 or not sim.map.reachable(here, beside[mine]):
			continue
		var onto: Vector2i = beside[out] if beside.has(out) else beside.values().filter(func(cell: Vector2i) -> bool: return cell != beside[mine])[0]
		var far := WorldMap.distance(post, here) + (0.0 if beside.has(out) else 1000.0)  # Over a wall within another, if he has to.
		if far < least and sim.map.is_walkable(onto):
			least = far
			best = post
			foe.onto = onto
	if best == Battle.NOWHERE:
		foe.does = Does.GONE
		return
	foe.over = best
	foe.load = W.CLIMB / 3
	foe.path = sim.map.find_path(here, land.beside[best][mine])


# --- How it ends -------------------------------------------------------------


static func _lose_heart(sim: Colony, fight: Battle, field: Field) -> void:
	var fear := (fight.down + fight.guns * W.GUN_SCARES) * 100
	var have_it := fight.target != 0 and not fight.foes.any(func(foe: Battle.Foe) -> bool:
		return _robs(sim, fight, field, foe) and foe.does in [Does.COMES, Does.LOOTS] or foe.over != Battle.NOWHERE and foe.does != Does.FLEES
	) and (fight.torch == 0 or fight.burns <= 0) and (field.land.part_at(fight.place) in [field.out, Approach.NO_LAND] or fight.barrels + fight.trampled + fight.crops > 0)
	if fear >= fight.size * _breaks_at(fight, field) or have_it or fight.tick >= _lasts(fight):
		if fight.kind == Battle.Kind.TOWN and fear < fight.size * _breaks_at(fight, field):
			fight.men_broke = true
		_break_off(sim, fight)
		return
	if fight.men_broke or fight.order != Order.STORM:
		return
	var armed := fight.men.filter(func(man: Battle.Man) -> bool: return man.weapon != Weapon.NONE)
	var fallen := armed.filter(func(man: Battle.Man) -> bool: return man.is_hurt).size() + fight.dead.size()
	if fallen * 100 < (armed.size() + fight.dead.size()) * W.MEN_BREAK:
		return
	fight.men_broke = true
	_break_off(sim, fight)


## Percent of them down when they give up. They hold on longest to their own homes.
static func _breaks_at(fight: Battle, field: Field) -> int:
	if fight.is_all_out() and (field.wall.is_empty() or not _shoots_from_the_wall(fight)):  # They can see that they are winning.
		return W.BREAKS_IN_THE_OPEN
	return W.BREAKS_FOR_HOME if fight.burns_town else W.BREAKS[fight.kind]


static func _lasts(fight: Battle) -> int:
	var has_nothing := fight.kind in [Battle.Kind.STORES, Battle.Kind.FIELDS] and fight.torch == 0 and (fight.target == 0 or fight.way == Battle.Way.NONE)
	if fight.kind == Battle.Kind.SNIPE and fight.men.any(func(man: Battle.Man) -> bool: return man.weapon != Weapon.NONE):
		return W.SKIRMISH_LASTS
	return W.NOTHING_FOR_THEM if has_nothing else W.LASTS[fight.kind]


## Once they run it is over, and everyone goes back to what they were doing. Before their town it isn't until they are gone.
static func _break_off(sim: Colony, fight: Battle) -> void:
	fight.is_over = true
	for foe in fight.foes:
		if foe.does in [Does.COMES, Does.SHOOTS, Does.LOOTS, Does.CLIMBS, Does.TORCHES]:
			_run(sim, fight, foe)
	if fight.kind != Battle.Kind.TOWN:
		_finish(sim, fight)


static func _finish(sim: Colony, fight: Battle) -> void:
	var war := sim.war
	if not fight.shut.is_empty():
		Palisade.shut(sim, fight.shut, false)
	for man in fight.men:
		var settler := sim.settler_by_id(man.id)
		if settler == null:
			continue
		settler.clear_task()
		if settler.site < 0 and fight.kind == Battle.Kind.TOWN:
			settler.task = Settler.Task.MARCH
	war.battle = null
	if fight.foes.any(func(foe: Battle.Foe) -> bool: return foe.does == Does.FLEES):
		war.leaving = fight
	war.killed += fight.foe_dead
	if not fight.is_revenge:
		Town.lose(sim, fight.down, fight.size)
	sim.revision += 1
	if fight.kind == Battle.Kind.SNIPE:
		sim.tell({"kind": "sniped", "hurt": fight.hurt, "dead": fight.dead.size(), "on_water": fight.on_water})
		_think_of_towers(sim)
		return
	var burned := false
	if fight.kind == Battle.Kind.TOWN:
		var party := Exploring.party_to(sim, Expedition.Goal.TOWN)
		if party != null and party.by_boat:
			Boats.board_again(party, sim.settlers.filter(func(each: Settler) -> bool: return each.site == party.site()))
		if party != null and fight.order == Order.STORM and not fight.men_broke:
			War.sack(sim, party)
			fight.barrels = party.bought
			burned = fight.burns_town
	elif fight.kind != Battle.Kind.ATTACK:  # They have had something for what was done to them.
		war.blood = maxi(War.comes_at(sim) if War.is_at_war(sim) else 0, war.blood * 60 / 100)  # But only peace ends a war.
	war.blood += fight.foe_dead / 2
	var lit := fight.lit.filter(func(id: int) -> bool: return sim.building_by_id(id) != null)
	if not lit.is_empty() and not Fire.is_burning(sim):
		Fire.start_raid(sim, Array(lit, TYPE_INT, "", null))
	var towers := lit.filter(func(id: int) -> bool: return sim.building_by_id(id).kind == Defs.WATCHTOWER).size()
	var had_their_way := fight.barrels + fight.trampled + fight.crops > 0 or not lit.is_empty()
	var took_from := sim.building_by_id(fight.target)
	var hogs := Hogs.raid(sim) if had_their_way and fight.kind != Battle.Kind.TOWN else 0
	var result := {
		"hogs": hogs, "quiet": fight.goes_on or Story.is_opening(sim), "bulwarks": fight.bulwarks, "from": took_from.title() if took_from != null else "",
		"fight": fight.kind, "order": fight.order, "size": fight.size, "down": fight.down, "dead": fight.dead.duplicate(),
		"hurt": fight.hurt, "barrels": fight.barrels, "trampled": fight.trampled, "crops": fight.crops,
		"guns": fight.guns, "broke": fight.men_broke, "sacked": fight.sacked, "over": fight.got_over, "lit": lit.size() - towers, "towers": towers, "forced": fight.broke_in, "by_water": fight.by_water, "barred": fight.way == Battle.Way.NONE, "target": fight.target,
		"burned": burned, "came_to_burn": fight.burns_town, "left": burned and Town.would_leave(sim), "revenge": fight.is_revenge,
	}
	war.notice(WarState.Notice.RESULT, sim.day(), result)
	if fight.goes_on:
		sim.tell({"kind": "raided", "result": result})
		_think_of_walls(sim)
	if fight.kind in [Battle.Kind.STORES, Battle.Kind.FIELDS] and (not sim.picks_work or war.attacks > 1):  # A palisade is enough for one day.
		_think_of_towers(sim)
	if burned:
		Town.burn(sim)
	War.think_of_peace(sim)


## After the first raid that nobody saw coming, somebody says that there should be a wall.
static func _think_of_walls(sim: Colony) -> void:
	if Ranks.rank(sim) < Ranks.Rank.TOWN and Palisade.standing(sim).is_empty() and not sim.war.notices.any(func(given: Dictionary) -> bool: return given["kind"] == WarState.Notice.WALL):
		sim.war.notice(WarState.Notice.WALL, sim.day(), {"cause": War.main_cause(sim)})


## After the first of the smaller raids, somebody says that a lookout would have helped.
static func _think_of_towers(sim: Colony) -> void:
	if not sim.picks_work and not War.knows_towers(sim):
		sim.war.notice(WarState.Notice.TOWER, sim.day())


# --- Getting about -----------------------------------------------------------


## Somewhere that can be got to about this far from a place, on this side of it.
static func _spot(sim: Colony, from: Vector2i, to: Vector2i, gap: float, walker := Colony.NOWHERE) -> Vector2i:
	var feet := from if walker == Colony.NOWHERE else walker
	var way := Vector2(from - to)
	var far := way.length()
	if far < 0.01:
		return from
	way /= far
	var out := minf(gap, far)
	while out <= far + 0.5:
		var spot := Vector2i((Vector2(to) + way * out).round())
		for step: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if WorldMap.WHOLE.has_point(spot + step) and sim.map.is_walkable(spot + step) and sim.map.reachable(feet, spot + step):
				return spot + step
		out += 1.0
	return Colony.NOWHERE
