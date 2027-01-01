extends RefCounted
## On trial, in Survival (`sim.picks_work`): what the colony sends home. A tar kiln burns the stumps near it into tar, which is a number,
## like copper, and nobody carries it. Each ship from England takes one full cargo of it, if there is one, and the player says what
## she pays with. So is tobacco, which any field can grow once somebody has shown them how (crops.gd), and a ship takes more of that.
## The colony has to have sent some before it gets its charter. See ranks.gd.

const Tally := preload("res://scripts/sim/tally.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Pay { PEOPLE, FOOD, COPPER, CHOICE }  ## CHOICE is one more of those who offer to stay.

const CARGO := 20  ## Barrels. A ship takes no fewer, and one cargo is all she has room for.
const LEAF_MOST := 3  ## Cargoes of tobacco that one ship takes.
const ENOUGH := CARGO * 2  ## Nobody burns any more than this.
const GIVES := 2  ## Barrels from one stump.
const REACH := B.CAMP_REACH  ## Cells from a kiln that its people go for them, as from a lumber camp.
const DIG := 120  ## Work to get one out, for one person,
const BURN := 2 * B.TICKS_PER_DAY  ## and to burn it.
const LAID := 6  ## Stumps that they lay by before they light it.
const PAYS := {Pay.PEOPLE: 8, Pay.FOOD: 80, Pay.COPPER: 30}


static func has_enough(sim: Colony) -> bool:
	return sim.tar >= ENOUGH


## The stumps that are a short walk from a kiln, that people have seen and can get to, or could if it stood there, the closest to it first.
static func stumps_near(sim: Colony, kiln: Building) -> Array[Vector2i]:
	var from := Tasks.gathering_cell(sim)
	var gaps: Dictionary[Vector2i, float] = {}
	var walks := sim.map.walks(kiln.rect(), REACH)
	for cell in sim.map.stumps:
		var gap: float = walks.get(cell, INF)
		if gap <= REACH and not kiln.rect().has_point(cell) and sim.map.is_explored(cell) and sim.map.reachable(from, cell):
			gaps[cell] = gap
	var found: Array[Vector2i] = gaps.keys()
	found.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return gaps[a] < gaps[b] or gaps[a] == gaps[b] and a < b)
	return found


## Whether there is nothing for a kiln to burn, there, on its way or to be dug up.
static func lacks_stumps(sim: Colony, kiln: Building) -> bool:
	if kiln.job() != Defs.Job.TAR or kiln.amount(B.Good.STUMP) > 0 or sim.settlers.any(func(each: Settler) -> bool: return each.site == kiln.id and each.carrying == B.Good.STUMP):
		return false
	return stumps_near(sim, kiln).is_empty()


static func find_work(sim: Colony, settler: Settler, claims: Claims, kiln: Building) -> bool:
	if has_enough(sim):
		return false
	var there := kiln.amount(B.Good.STUMP)
	if there + int(claims.inbound.get(Vector2i(kiln.id, B.Good.STUMP), 0)) < LAID and _go_and_dig(sim, settler, claims, kiln):
		return true
	return there > 0 and Tasks.start_at(sim, settler, Settler.Task.TAR, kiln.id)


## The closest stump to the kiln that nobody else is at, or for whoever has some in their cart, the closest to them.
static func _go_and_dig(sim: Colony, settler: Settler, claims: Claims, kiln: Building) -> bool:
	var here := settler.cell()
	var best := Colony.NOWHERE
	for cell in stumps_near(sim, kiln):
		if claims.trees.has(cell):
			continue
		if best == Colony.NOWHERE or WorldMap.distance(here, cell) < WorldMap.distance(here, best):
			best = cell
		if settler.carrying == B.Good.NONE:
			break
	if best == Colony.NOWHERE:
		return false
	var held := settler.load if settler.carrying != B.Good.NONE else 0
	settler.clear_task()
	settler.load = held
	settler.task = Settler.Task.GRUB
	settler.target = best
	return Tasks.set_off(sim, settler)


## One tick of digging a stump up. Whoever has a cart goes on to the next until it is full.
static func dig(sim: Colony, settler: Settler) -> void:
	var kiln := sim.building_by_id(settler.site)
	if kiln == null or not kiln.done or not sim.map.stumps.has(settler.target):
		carry_in(sim, settler, kiln)
		return
	var dug: int = sim.map.cuts.get(settler.target, 0) + 1
	if dug < DIG:
		sim.map.cuts[settler.target] = dug
		return
	sim.map.cuts.erase(settler.target)
	sim.map.stumps.erase(settler.target)
	sim.revision += 1
	settler.load = settler.load + 1 if settler.carrying != B.Good.NONE else 1
	settler.carrying = B.Good.STUMP
	if settler.load < Carts.HOLDS and Carts.has_one(sim, settler) and _go_and_dig(sim, settler, Claims.of(sim), kiln):
		return
	carry_in(sim, settler, kiln)


static func carry_in(sim: Colony, settler: Settler, kiln: Building) -> void:
	if settler.carrying == B.Good.NONE or kiln == null or not kiln.done:
		Tasks.give_up(sim, settler)
		return
	var held := settler.load
	settler.clear_task()
	settler.task = Settler.Task.HAUL
	settler.good = B.Good.STUMP
	settler.load = held
	settler.to_id = kiln.id
	Tasks.set_off(sim, settler)


## One tick of tending it.
static func burn(sim: Colony, settler: Settler) -> void:
	var kiln := sim.building_by_id(settler.to_id)
	if kiln == null or kiln.amount(B.Good.STUMP) <= 0 or has_enough(sim):
		settler.clear_task()
		return
	kiln.making += 1
	if kiln.making < BURN:
		return
	kiln.making = 0
	kiln.add(B.Good.STUMP, -1)
	sim.tar += GIVES
	Tally.add(kiln, Tally.What.TAR, GIVES)
	Tally.add(kiln, Tally.What.STUMPS)
	settler.clear_task()


# --- Ships ---------------------------------------------------------------------


## When a ship lands. What she pays waits for the player to say.
static func take_aboard(sim: Colony) -> void:
	if not sim.picks_work:
		return
	var tar := mini(1, sim.tar / CARGO)
	var leaf := mini(LEAF_MOST, sim.leaf / CARGO)
	sim.tar -= tar * CARGO
	sim.leaf -= leaf * CARGO
	sim.cargoes += tar + leaf
	sim.owed += tar + leaf
	if not sim.ship.landings.is_empty():
		sim.ship.landings.back().merge({"tar": tar, "leaf": leaf}, true)


static func can_pay(sim: Colony, what: Pay) -> bool:
	return sim.owed > 0 and (PAYS.has(what) or what == Pay.CHOICE and sim.hand.size() > 1 + sim.choices)


## The player says what a cargo is sold for.
static func choose_pay(sim: Colony, what: int) -> String:
	if not can_pay(sim, what as Pay):
		return "She can't pay you with that."
	sim.owed -= 1
	match what:
		Pay.PEOPLE:
			Newcomers.bring_settlers(sim, PAYS[what])
		Pay.FOOD:
			sim.buildings[0].add(B.Good.FOOD, PAYS[what])
		Pay.COPPER:
			sim.copper += PAYS[what]
		Pay.CHOICE:
			sim.choices += 1
	sim.revision += 1
	return ""
