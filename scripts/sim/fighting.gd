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

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Health := preload("res://scripts/sim/health.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const Does := Battle.Does
const Order := Battle.Order
const Weapon := Battle.Weapon

const THINKS := 6  ## Ticks between looking for someone to shoot at.
const REROUTES := 30
const RANK := 11  ## How many stand side by side.
const LINE := 6.0  ## How far out they go to meet them,
const GUARDS_FROM := 2.5  ## and how far from what they are after.


## What is looked up over and over in one tick.
class Field:
	var by_id: Dictionary[int, Settler] = {}
	var wall: Building = null  ## Only while its gates are shut.
	var standing: Array[Battle.Foe] = []  ## Those still in the fight.
	var up: Dictionary[int, bool] = {}  ## Those of them near enough to shoot, by id.


# --- How it begins -----------------------------------------------------------


static func begin(sim: Colony, kind: Battle.Kind, size: int) -> void:
	var fight := Battle.new()
	fight.kind = kind
	fight.size = size
	_choose_target(sim, fight)
	var far := W.SEEN_AT + (W.GUARDS_SEE if not Militia.guards(sim).is_empty() else 0.0)
	fight.from = _out_of_the_woods(sim, fight.place, far)
	if fight.from == Colony.NOWHERE:
		return
	sim.war.battle = fight
	_bring_on(sim, fight, Tasks.cells_around(sim, Rect2i(fight.from, Vector2i.ONE), 80))
	for settler: Settler in sim.settlers.duplicate():
		if settler.site >= 0 and not Boats.is_afloat(sim, settler) and WorldMap.distance(settler.cell(), fight.place) <= W.CALLED:
			_call_in(sim, fight, settler)
	sim.revision += 1


## The middle of the camp, or of whatever the palisade goes round.
static func middle(sim: Colony) -> Vector2i:
	var wall := Palisade.finished(sim)
	if wall == null:
		return Tasks.gathering_cell(sim)
	var best := wall.gates[0]
	for cell in Palisade.ground(sim, wall):
		if WorldMap.distance(cell, wall.ring.get_center()) < WorldMap.distance(best, wall.ring.get_center()):
			best = cell
	return best


## They go for what stands outside the wall, and most of all where there is most to be had.
static func _choose_target(sim: Colony, fight: Battle) -> void:
	fight.place = middle(sim)
	if fight.kind not in [Battle.Kind.STORES, Battle.Kind.FIELDS]:
		return
	var wall := Palisade.finished(sim)
	var best := 0
	for each in sim.buildings:
		if wall != null and wall.ring.encloses(each.rect()):
			continue
		var worth := 0
		if fight.kind == Battle.Kind.STORES and (each.is_food_store() or each.kind == Defs.OUTPOST):
			worth = each.fresh()
		elif fight.kind == Battle.Kind.FIELDS and each.is_field() and each.crop.state in [Crop.State.GROWING, Crop.State.RIPE]:
			worth = 1 + int(WorldMap.distance(each.cell, fight.place))
		if worth > best:
			best = worth
			fight.target = each.id
	if fight.target != 0:
		fight.place = Vector2i(sim.building_by_id(fight.target).middle().round())


## Where they would come from: this far off, among trees if there are any, and from the side
## that their town is on.
static func _out_of_the_woods(sim: Colony, place: Vector2i, far: float) -> Vector2i:
	var toward := Vector2(sim.map.town - place).normalized()
	var camp := Tasks.gathering_cell(sim)
	var best := Colony.NOWHERE
	var most := -INF
	var reach := int(far) + 2
	for cell in WorldMap.cells_in(Rect2i(place - Vector2i.ONE * reach, Vector2i.ONE * (reach * 2 + 1))):
		var gap := WorldMap.distance(cell, place)
		if gap < far - 2.0 or gap > far + 2.0 or not sim.map.is_walkable(cell) or sim.map.is_water(cell) or not sim.map.reachable(cell, camp):
			continue
		var worth := Vector2(cell - place).normalized().dot(toward) * 7.0
		for step in WorldMap.cells_in(Rect2i(cell - Vector2i.ONE, Vector2i.ONE * 3)):
			worth += int(sim.map.trees.has(step))
		if worth > most:
			most = worth
			best = cell
	return best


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
	var home := middle(sim)
	var wall := Palisade.finished(sim)
	var out := sim.settlers.filter(func(each: Settler) -> bool:
		return (
			each.site > 0 and each.is_working() and not Boats.is_afloat(sim, each) and WorldMap.distance(each.cell(), home) >= W.SNIPE_FAR
			and (wall == null or not Palisade.holds(wall, each.cell()))
		)
	)
	if out.is_empty():
		return
	var unlucky: Settler = out[sim.rng.randi_range(0, out.size() - 1)]
	var fight := Battle.new()
	fight.kind = Battle.Kind.SNIPE
	fight.order = Order.SHUT
	fight.size = sim.rng.randi_range(W.SNIPE_SIZE.x, W.SNIPE_SIZE.y)
	fight.place = unlucky.cell()
	fight.from = _out_of_the_woods(sim, fight.place, W.BOW_RANGE.y + 1.0)
	if fight.from == Colony.NOWHERE:
		return
	sim.war.battle = fight
	_bring_on(sim, fight, Tasks.cells_around(sim, Rect2i(fight.from, Vector2i.ONE), 12))
	for settler: Settler in sim.settlers.duplicate():
		if settler.site >= 0 and not Boats.is_afloat(sim, settler) and WorldMap.distance(settler.cell(), fight.place) <= W.BOW_RANGE.y:
			_call_in(sim, fight, settler)
	sim.revision += 1


## The party stands before their town, and they come out to meet it.
static func begin_at_town(sim: Colony, party: Expedition, _barrels: int) -> void:
	var fight := Battle.new()
	fight.kind = Battle.Kind.TOWN
	fight.size = sim.rng.randi_range(W.DEFENDERS.x, W.DEFENDERS.y)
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
	return [Order.SHUT, Order.MEET, Order.PAY]


## Pieces of copper that might send them home.
static func price(fight: Battle) -> int:
	return clampi(fight.size / 3, 8, 40)


static func problem(sim: Colony, order: Order) -> String:
	if not choices(sim).has(order):
		return "It's too late for that."
	if order == Order.PAY and sim.copper < price(sim.war.battle):
		return "You don't have enough copper."
	if order == Order.MEET and _how_many_fight(sim, order) == 0:
		return "Nobody is fit to fight."
	return ""


static func choose(sim: Colony, order: Order) -> String:
	var wrong := problem(sim, order)
	if wrong != "":
		return wrong
	var fight := sim.war.battle
	fight.order = order
	fight.tick = 0
	fight.shut_by = W.SHUTS_AFTER
	match order:
		Order.PAY:
			var odds := 15 if fight.kind == Battle.Kind.ATTACK else 45 + sim.neighbors.regard / 2
			if sim.rng.randi_range(1, 100) <= odds:
				fight.paid = price(fight)
				sim.copper -= fight.paid
				sim.war.paid += 1
			else:
				fight.was_refused = true
				fight.order = Order.SHUT
		Order.LEAVE:
			_finish(sim, fight)
			return ""
		Order.STORM:
			preload("res://scripts/sim/war.gd").stormed(sim)
	_deploy(sim, fight)
	if fight.paid > 0:
		_break_off(sim, fight)
	return ""


static func _how_many_fight(sim: Colony, order: Order) -> int:
	var fight := sim.war.battle
	var fit := Militia.fighters(sim).size()
	if fight.kind == Battle.Kind.TOWN:
		fit = fight.men.size()
	return mini(fit, sim.war.arms + (W.HALBERDS if order in [Order.MEET, Order.STORM] else 0))


## How an old soldier would put it: 0 is hopeless, 1 is doubtful, 2 is fair and 3 is good. He
## goes by numbers, drill, and what there is to stand behind.
static func outlook(sim: Colony, order: Order) -> int:
	var fight := sim.war.battle
	var count := _how_many_fight(sim, order)
	var guns := mini(count, sim.war.arms)
	var ours := guns * (1.0 + Militia.average_skill(sim) / 80.0) + (count - guns) * 0.6
	match order:
		Order.SHUT:
			ours *= 3.0 if Palisade.finished(sim) != null else 1.6
		Order.STORM:
			ours *= 0.9
		Order.MEET:
			ours *= 0.7
	if fight.kind == Battle.Kind.ATTACK and sim.ship.at == Ship.At.HERE:
		ours *= 1.6
	var theirs := minf(fight.size, W.ENGAGED + fight.size * 0.1) * 0.7
	var odds := ours / theirs
	return 0 if odds < 0.55 else (1 if odds < 0.95 else (2 if odds < 1.6 else 3))


## Gives out the guns, and sends everyone where they should be.
static func _deploy(sim: Colony, fight: Battle) -> void:
	var guards := Militia.guards(sim)
	var ranks: Array[Settler] = []
	if fight.kind == Battle.Kind.TOWN:
		for man in fight.men:
			ranks.append(sim.settler_by_id(man.id))
	else:
		ranks = Militia.fighters(sim).filter(func(each: Settler) -> bool: return fight.man(each.id) != null)
	ranks = ranks.slice(0, _how_many_fight(sim, fight.order))
	var posts := _posts(sim, fight, ranks.size())
	for i in ranks.size():
		var man := fight.man(ranks[i].id)
		man.weapon = Weapon.MUSKET if i < sim.war.arms else Weapon.HALBERD
		man.load = sim.rng.randi_range(0, 25)
		if fight.kind != Battle.Kind.TOWN and not guards.has(ranks[i]):
			man.load += W.ARMING
		man.post = posts[i % posts.size()]
		ranks[i].task = Settler.Task.FIGHT
		ranks[i].path.clear()
		man.path = sim.map.find_path(ranks[i].cell(), man.post)
	var wall := Palisade.finished(sim)
	var inside := _shelters(sim, fight, wall)
	for i in fight.men.size():
		var man := fight.men[i]
		if man.weapon == Weapon.NONE:
			var settler := sim.settler_by_id(man.id)
			man.post = inside[i % inside.size()]
			man.path = sim.map.find_path(settler.cell(), man.post)


## Where those with no gun keep out of the way.
static func _shelters(sim: Colony, fight: Battle, wall: Building) -> Array[Vector2i]:
	var cells := Tasks.cells_around(sim, Rect2i(middle(sim), Vector2i.ONE), 60)
	if wall != null:
		cells = Palisade.ground(sim, wall)
	elif fight.kind not in [Battle.Kind.SNIPE, Battle.Kind.TOWN]:
		cells = Tasks.cells_around(sim, sim.buildings[0].rect(), 60)
	var dry := cells.filter(func(cell: Vector2i) -> bool: return not sim.map.is_water(cell))
	return dry if not dry.is_empty() else cells


## Where those with guns stand: at the wall, by the houses, or out in the open.
static func _posts(sim: Colony, fight: Battle, count: int) -> Array[Vector2i]:
	var wall := Palisade.finished(sim)
	var spots: Array[Vector2i] = []
	var base := middle(sim)
	match fight.order:
		Order.MEET:
			var way := Vector2(fight.from - base).normalized()
			var front := Vector2(base) + way * LINE
			if fight.target != 0:  # Between them and what they are after.
				front = Vector2(fight.place) + Vector2(fight.from - fight.place).normalized() * GUARDS_FROM
			elif wall != null:  # Outside the gate that is nearest to them.
				var gate := wall.gates[0]
				for each in wall.gates:
					if WorldMap.distance(each, fight.from) < WorldMap.distance(gate, fight.from):
						gate = each
				front = Vector2(gate) + Vector2(Palisade.outward(wall.ring, gate)) * 1.0
			var across := way.orthogonal()
			for i in count * 3:  # In ranks, one behind the other.
				var place := i % RANK
				var spot := Vector2i((front - way * (i / RANK) + across * ((place + 1) / 2) * (1.0 if place % 2 == 0 else -1.0)).round())
				if not spots.has(spot) and sim.map.is_walkable(spot) and sim.map.reachable(base, spot) and not sim.map.is_water(spot) and spots.size() < maxi(8, count):
					spots.append(spot)
		Order.STORM:
			for man in fight.men:
				spots.append(man.post)
		_:
			if wall != null:
				spots = Palisade.firing_steps(sim, wall)
			else:
				for each in sim.buildings:
					if each.done and not each.is_open() and WorldMap.distance(each.cell, base) <= 12.0:
						spots.append_array(sim.map.cells_beside(each.rect()))
			spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
				return WorldMap.distance(a, fight.from) < WorldMap.distance(b, fight.from)
			)
			spots = spots.slice(0, maxi(10, count))
	return spots if not spots.is_empty() else Tasks.cells_around(sim, Rect2i(base, Vector2i.ONE), maxi(4, count))


# --- One tick ----------------------------------------------------------------


static func fight(sim: Colony) -> void:
	var fight := sim.war.battle
	fight.tick += 1
	if fight.order == Order.WAITING:
		if fight.tick >= W.WAITS:  # There is nobody to ask.
			choose(sim, Order.LEAVE if fight.kind == Battle.Kind.TOWN else Order.SHUT)
		return
	var field := _look_over(sim, fight)
	_see_to_gates(sim, fight, field)
	for man: Battle.Man in fight.men.duplicate():
		if field.by_id.has(man.id):
			_man_acts(sim, fight, field, man, field.by_id[man.id])
	for foe in fight.foes:
		_foe_acts(sim, fight, field, foe)
	_fire_the_guns(sim, fight, field)
	if not fight.is_over:
		_lose_heart(sim, fight, field)
	var is_done := fight.foes.all(func(each: Battle.Foe) -> bool: return each.does in [Does.GONE, Does.DOWN])
	if is_done or fight.tick >= W.TOO_LONG or fight.men_broke and fight.kind == Battle.Kind.TOWN and fight.tick >= W.LASTS[fight.kind]:
		_finish(sim, fight)


static func _look_over(sim: Colony, fight: Battle) -> Field:
	var field := Field.new()
	for settler in sim.settlers:
		field.by_id[settler.id] = settler
	if fight.gates_shut:
		field.wall = Palisade.finished(sim)
	for foe in fight.foes:
		if foe.does in [Does.COMES, Does.SHOOTS]:
			if field.up.size() < mini(W.ENGAGED, maxi(4, fight.size / 2)) and not _is_looter(fight, foe):
				field.up[foe.id] = true
			field.standing.append(foe)
		elif foe.does == Does.LOOTS:
			field.standing.append(foe)
	return field


## Six in ten of those who come to rob go straight for what they came for.
static func _is_looter(fight: Battle, foe: Battle.Foe) -> bool:
	return fight.target != 0 and foe.id % 5 < 3


static func _see_to_gates(sim: Colony, fight: Battle, field: Field) -> void:
	var wall := Palisade.finished(sim)
	if wall == null or fight.kind in [Battle.Kind.SNIPE, Battle.Kind.TOWN]:
		return
	if fight.gates_shut:
		if fight.is_over and fight.foes.any(func(each: Battle.Foe) -> bool: return each.does == Does.FLEES and Palisade.holds(wall, Vector2i(each.pos.round()))):
			fight.gates_shut = false
			Palisade.shut_gates(sim, wall, false)
		return
	if fight.order != Order.SHUT or fight.is_over:
		return
	var out := fight.men.filter(func(man: Battle.Man) -> bool:
		return not man.is_hurt and field.by_id.has(man.id) and not Palisade.holds(wall, field.by_id[man.id].cell())
	).size()
	var is_close := field.standing.any(func(foe: Battle.Foe) -> bool:
		return wall.gates.any(func(gate: Vector2i) -> bool: return foe.pos.distance_to(Vector2(gate)) <= W.GATE_NEAR)
	)
	if out > 0 and not (is_close and out * 5 <= fight.men.size()) and fight.tick < fight.shut_by:
		return
	for foe in fight.foes:  # Whoever is in the way is pushed back out.
		var cell := Vector2i(foe.pos.round())
		if wall.gates.has(cell):
			foe.pos = Vector2(cell + Palisade.outward(wall.ring, cell))
			foe.path.clear()
	fight.gates_shut = true
	field.wall = wall
	for man in fight.men:
		if not field.by_id.has(man.id):
			continue
		var settler := field.by_id[man.id]
		if wall.gates.has(settler.cell()):
			settler.pos = Vector2(settler.cell() - Palisade.outward(wall.ring, settler.cell()))
			man.path.clear()
	Palisade.shut_gates(sim, wall, true)
	for man in fight.men:  # The rest are too late, and have to hide where they can.
		if field.by_id.has(man.id) and not Palisade.holds(wall, field.by_id[man.id].cell()):
			man.is_out = true
			man.path.clear()
			var here := field.by_id[man.id].cell()
			if sim.map.reachable(here, sim.map.landing) or sim.map.cells_beside(sim.buildings[0].rect()).any(func(cell: Vector2i) -> bool: return sim.map.reachable(here, cell)):
				var beside := sim.map.cells_beside(sim.buildings[0].rect())
				man.path = sim.map.find_path(here, beside[man.id % beside.size()])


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
	var goes_out := fight.order in [Order.MEET, Order.STORM]
	if man.weapon == Weapon.HALBERD or goes_out:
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
		var seen := _closest_foe(field, settler.pos, W.MUSKET_RANGE)
		if seen != null:
			man.at = seen.id
			if man.load == 0:
				_fire(sim, fight, man, settler, seen)
			return
	if goes_out:
		var seen := _closest_foe(field, settler.pos, 60.0 if fight.order == Order.STORM else 13.0)
		if seen != null:
			var gap := 1.0 if man.weapon == Weapon.HALBERD else W.MUSKET_RANGE - 3.0
			var spot := _spot(sim, settler.cell(), Vector2i(seen.pos.round()), gap)
			if spot != Colony.NOWHERE:
				man.path = sim.map.find_path(settler.cell(), spot).slice(0, 3)


static func _fire(sim: Colony, fight: Battle, man: Battle.Man, settler: Settler, foe: Battle.Foe) -> void:
	var drill := sim.war.skill_of(man.id)
	man.load = W.MUSKET_LOADS - W.DRILL_SAVES * drill / 100 + sim.rng.randi_range(0, 10)
	man.fired = fight.tick
	var cover := W.COVER_TREE if sim.map.trees.has(Vector2i(foe.pos.round())) else 0
	var odds := W.MUSKET_HITS * (70 + drill * 6 / 10) / 100
	var did_hit := _hits(sim, odds, settler.pos.distance_to(foe.pos), W.MUSKET_RANGE, cover)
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


static func _closest_foe(field: Field, from: Vector2, reach: float) -> Battle.Foe:
	var best: Battle.Foe = null
	var least := reach * reach
	for foe in field.standing:
		var gap := from.distance_squared_to(foe.pos)
		if gap <= least and foe.does != Does.DOWN:
			least = gap
			best = foe
	return best


## The ship that brought them has cannon. At the first attack one of its shots brought a bough
## down among them.
static func _fire_the_guns(sim: Colony, fight: Battle, field: Field) -> void:
	if fight.kind != Battle.Kind.ATTACK or fight.is_over or sim.ship.at != Ship.At.HERE:
		return
	if fight.tick < W.GUNS_FROM or (fight.tick - W.GUNS_FROM) % W.GUNS_EVERY != 0:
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


# --- Theirs ------------------------------------------------------------------


static func _foe_acts(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	match foe.does:
		Does.COMES:
			_come_on(sim, fight, field, foe)
		Does.SHOOTS:
			_shoot(sim, fight, field, foe)
		Does.LOOTS:
			_loot(sim, fight, foe)
		Does.FLEES:
			_flee(sim, fight, foe)


static func _come_on(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	var here := Vector2i(foe.pos.round())
	var is_time := (fight.tick + foe.id) % THINKS == 0
	if _is_looter(fight, foe):
		if foe.path.is_empty() and is_time:
			var target := sim.building_by_id(fight.target)
			if target == null:
				_run(sim, fight, foe)
			elif target.rect().grow(1).has_point(here):
				foe.does = Does.LOOTS
				foe.load = W.LOOTING
			else:
				var beside := WorldMap.cells_in(target.rect()) if target.is_field() else sim.map.cells_beside(target.rect())
				var spot: Vector2i = beside[foe.id % beside.size()] if not beside.is_empty() else here
				foe.path = _way_round(sim, here, spot)
				if foe.path.is_empty():
					_run(sim, fight, foe)
	elif field.up.has(foe.id):
		if is_time:
			var near := _closest_man(fight, field, foe.pos, _range_of(foe))
			if near >= 0:
				foe.path.clear()
				foe.at = near
				foe.does = Does.SHOOTS
				return
		if foe.path.is_empty() and is_time or (fight.tick + foe.id) % REROUTES == 0:
			var near := _closest_man(fight, field, foe.pos, 80.0)
			var to := field.by_id[near].cell() if near >= 0 else fight.place
			var spot := _spot(sim, here, to, _range_of(foe) - 0.8)
			if spot != Colony.NOWHERE:
				foe.path = _way_round(sim, here, spot)
	elif foe.path.is_empty() and is_time and foe.pos.distance_to(Vector2(fight.place)) > W.HANGS_BACK + foe.id % 8 + 1.0:
		# Spread out among the trees, not in a crowd.
		var side := Vector2(fight.from - fight.place).rotated((foe.id * 7 % 23 - 11) * 0.085).normalized()
		var spot := _spot(sim, fight.place + Vector2i((side * 60.0).round()), fight.place, W.HANGS_BACK + foe.id % 8, here)
		if spot != Colony.NOWHERE:
			foe.path = _way_round(sim, here, spot)
	foe.pos = sim.map.walk(foe.pos, foe.path, W.FOE_RUNS)
	foe.load = maxi(0, foe.load - 1)


## The way to somewhere, but only as far as the wall. Nobody runs in through an open gate.
static func _way_round(sim: Colony, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var way := sim.map.find_path(from, to)
	var wall := Palisade.finished(sim)
	if wall == null:
		return way
	for i in way.size():
		if wall.gates.has(way[i]) or Palisade.holds(wall, way[i]):
			return way.slice(0, i)
	return way


static func _range_of(foe: Battle.Foe) -> float:
	return lerpf(W.BOW_RANGE.x, W.BOW_RANGE.y, foe.id % 7 / 6.0)


static func _shoot(sim: Colony, fight: Battle, field: Field, foe: Battle.Foe) -> void:
	foe.load -= 1
	if (fight.tick + foe.id) % W.BLOW_EVERY == 0:
		var close := _closest_man(fight, field, foe.pos, W.REACH)
		if close >= 0:
			var did_hit := sim.rng.randi_range(1, 1000) <= W.CLUBS_HIT * _steady(sim, close) / 10
			fight.shoot(Battle.Shot.BLOW, foe.pos, field.by_id[close].pos, did_hit)
			if did_hit:
				_hurt(sim, fight, field, close)
			return
	if foe.load > 0:
		return
	var at := _closest_man(fight, field, foe.pos, _range_of(foe) + 1.5)
	if at < 0:
		foe.does = Does.COMES
		return
	foe.at = at
	foe.load = sim.rng.randi_range(W.BOW_LOADS.x, W.BOW_LOADS.y)
	foe.shots += 1
	var mark := field.by_id[at]
	var did_hit := _hits(sim, W.ARROW_HITS * _steady(sim, at) / 100, foe.pos.distance_to(mark.pos), W.BOW_RANGE.y, _cover_of(sim, fight, field, mark))
	fight.shoot(Battle.Shot.ARROW, foe.pos, mark.pos, did_hit)
	if did_hit:
		_hurt(sim, fight, field, at)
	if fight.kind == Battle.Kind.SNIPE and foe.shots >= 2 + foe.id % 2:
		_run(sim, fight, foe)
	elif foe.shots % 4 == 0:  # They don't stand still for long.
		var beside := sim.map.cells_beside(Rect2i(Vector2i(foe.pos.round()), Vector2i.ONE))
		if not beside.is_empty():
			foe.path = [beside[sim.rng.randi_range(0, beside.size() - 1)]] as Array[Vector2i]
			foe.does = Does.COMES


## How easily someone is hit, as a percentage: less if he is drilled.
static func _steady(sim: Colony, id: int) -> int:
	return 100 - W.DRILL_STEADIES * sim.war.skill_of(id) / 100


## What someone has to stand behind, as a percentage of arrows stopped.
static func _cover_of(sim: Colony, fight: Battle, field: Field, settler: Settler) -> int:
	if field.wall != null and Palisade.holds(field.wall, settler.cell()):
		return W.COVER_WALL
	if fight.near_houses.is_empty():
		for each in sim.buildings:
			if each.done and not each.is_open():
				for cell in sim.map.cells_beside(each.rect()):
					fight.near_houses[cell] = true
		var wall := Palisade.finished(sim)
		for post in wall.posts if wall != null else ([] as Array[Vector2i]):
			for step in WorldMap.ORTHOGONAL:
				fight.near_houses[post + step] = true
		for house in sim.map.houses:
			for cell in sim.map.cells_beside(house):
				fight.near_houses[cell] = true
	if fight.near_houses.has(settler.cell()):
		return W.COVER_HOUSES
	return W.COVER_TREE if sim.map.trees.has(settler.cell()) else 0


## The id of the nearest of ours who is still on his feet, or -1. Those with guns draw more of it.
static func _closest_man(fight: Battle, field: Field, from: Vector2, reach: float) -> int:
	var best := -1
	var least := reach * reach
	for man in fight.men:
		if man.is_hurt or not field.by_id.has(man.id):
			continue
		var gap := from.distance_squared_to(field.by_id[man.id].pos)
		if gap <= reach * reach and gap * (1.0 if man.weapon != Weapon.NONE or man.is_out else 2.5) <= least:
			least = gap
			best = man.id
	return best


static func _hurt(sim: Colony, fight: Battle, field: Field, id: int) -> void:
	var settler := field.by_id[id]
	var man := fight.man(id)
	if sim.rng.randi_range(1, 100) > W.KILLS:
		fight.hurt += 1
		man.is_hurt = true
		man.path.clear()
		Health.fall_sick(sim, settler, Settler.Cause.WOUND, W.WOUND_DAYS)
		settler.task = Settler.Task.SHELTER
		return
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
	if target != null and target.is_field():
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
	foe.path = sim.map.find_path(Vector2i(foe.pos.round()), fight.from)


static func _flee(sim: Colony, fight: Battle, foe: Battle.Foe) -> void:
	foe.pos = sim.map.walk(foe.pos, foe.path, W.FLEES_AT * (60 if foe.carries >= 0 or foe.barrels > 0 else 100) / 100)
	if foe.carries < 0 and foe.barrels == 0:
		for other in fight.foes:  # They leave nobody behind if they can help it.
			if other.does == Does.DOWN and other.at != -2 and other.pos.distance_to(foe.pos) < 2.5:
				foe.carries = other.id
				other.at = -2  ## Someone has him.
				break
	if foe.carries >= 0:
		fight.foes[foe.carries].pos = foe.pos
	if foe.path.is_empty():
		foe.does = Does.GONE
		if foe.carries >= 0:
			fight.foes[foe.carries].does = Does.GONE


# --- How it ends -------------------------------------------------------------


static func _lose_heart(sim: Colony, fight: Battle, field: Field) -> void:
	var fear := (fight.down + fight.guns * W.GUN_SCARES) * 100
	var have_it := fight.target != 0 and not fight.foes.any(func(foe: Battle.Foe) -> bool:
		return _is_looter(fight, foe) and foe.does in [Does.COMES, Does.LOOTS]
	)
	if fear >= fight.size * W.BREAKS[fight.kind] or have_it or fight.tick >= _lasts(fight):
		if fight.kind == Battle.Kind.TOWN and fear < fight.size * W.BREAKS[fight.kind]:
			fight.men_broke = true
		_break_off(sim, fight)
		return
	if fight.men_broke or fight.order not in [Order.MEET, Order.STORM]:
		return
	var armed := fight.men.filter(func(man: Battle.Man) -> bool: return man.weapon != Weapon.NONE)
	var fallen := armed.filter(func(man: Battle.Man) -> bool: return man.is_hurt).size() + fight.dead.size()
	if fallen * 100 < (armed.size() + fight.dead.size()) * W.MEN_BREAK:
		return
	fight.men_broke = true
	if fight.kind == Battle.Kind.TOWN:
		_break_off(sim, fight)
		return
	fight.order = Order.SHUT  # Back behind whatever there is.
	fight.shut_by = fight.tick + W.GETS_BACK
	var posts := _posts(sim, fight, armed.size())
	for i in armed.size():
		if field.by_id.has(armed[i].id):
			armed[i].path = sim.map.find_path(field.by_id[armed[i].id].cell(), posts[i % posts.size()])


static func _lasts(fight: Battle) -> int:
	var has_nothing := fight.target == 0 and fight.kind in [Battle.Kind.STORES, Battle.Kind.FIELDS]
	return W.NOTHING_FOR_THEM if has_nothing else W.LASTS[fight.kind]


static func _break_off(sim: Colony, fight: Battle) -> void:
	fight.is_over = true
	for foe in fight.foes:
		if foe.does in [Does.COMES, Does.SHOOTS, Does.LOOTS]:
			_run(sim, fight, foe)


static func _finish(sim: Colony, fight: Battle) -> void:
	var war := sim.war
	if fight.gates_shut:
		Palisade.shut_gates(sim, Palisade.finished(sim), false)
	for man in fight.men:
		var settler := sim.settler_by_id(man.id)
		if settler == null:
			continue
		settler.clear_task()
		if settler.site < 0 and fight.kind == Battle.Kind.TOWN:
			settler.task = Settler.Task.MARCH
	war.battle = null
	war.killed += fight.foe_dead
	sim.revision += 1
	if fight.kind == Battle.Kind.SNIPE:
		sim.tell({"kind": "sniped", "hurt": fight.hurt, "dead": fight.dead.size()})
		return
	if fight.kind == Battle.Kind.TOWN:
		var party := Exploring.party_to(sim, Expedition.Goal.TOWN)
		if party != null and party.by_boat:
			Boats.board_again(party, sim.settlers.filter(func(each: Settler) -> bool: return each.site == party.site()))
		if party != null and fight.order == Order.STORM and not fight.men_broke:
			preload("res://scripts/sim/war.gd").sack(sim, party)
			fight.barrels = party.bought
	elif fight.kind != Battle.Kind.ATTACK:  # They have had something for what was done to them.
		war.blood = war.blood * 60 / 100
	war.blood += fight.foe_dead / 2
	war.notice(WarState.Notice.RESULT, sim.day(), {
		"fight": fight.kind, "order": fight.order, "size": fight.size, "down": fight.down, "dead": fight.dead.duplicate(),
		"hurt": fight.hurt, "barrels": fight.barrels, "trampled": fight.trampled, "paid": fight.paid,
		"guns": fight.guns, "broke": fight.men_broke, "refused": fight.was_refused, "target": fight.target,
	})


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
