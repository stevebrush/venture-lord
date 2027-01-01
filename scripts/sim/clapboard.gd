extends RefCounted
## Clapboard: oak split thin into boards, with wedges and mallets. It was the first thing of
## any use that Jamestown sent home, in 1607 and again in 1608.
##
## People at a clapboard yard split lumber into it for as long as there is any that isn't set
## aside for building, even what the homes will need to burn before spring: that is for the
## governor to watch. London is glad of it before the first ship, and orders it after that.
## Once a ship has come it can go on the walls of a bunkhouse too, which keep the warmth in.
##
## Where people choose their own work, there is no yard and nobody orders any: once a joiner has come and a carpenter's workshop stands, the walls
## of a bunkhouse or a hut take lumber and time. Then, once there is a mason, they can be built up in brick, which burns still less and
## which no fire can take. The lumber for that is what the bricks are fired with, so none of it comes back.

const Prices := preload("res://scripts/sim/prices.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Claims := preload("res://scripts/sim/claims.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")


const BOARDS := {Defs.BUNKHOUSE: B.WALL_BOARDS, Defs.HUT: 10}  ## Loads for the walls of each kind,
const BRICKS := {Defs.BUNKHOUSE: 20, Defs.HUT: 10}  ## and to fire the bricks,
const BRICKMAKERS_EAT := {Defs.BUNKHOUSE: 10, Defs.HUT: 5}  ## with barrels of food, as it is long work.
const TICKS := {Defs.BUNKHOUSE: B.WALL_TICKS, Defs.HUT: 24 * B.TICKS_PER_DAY}  ## Work, for one person, for either.


# --- Splitting it ----------------------------------------------------------------


static func find_work(sim: Colony, settler: Settler, claims: Claims, yard: Building) -> bool:
	var wood := yard.amount(B.Good.TIMBER) + int(claims.inbound.get(Vector2i(yard.id, B.Good.TIMBER), 0))
	if wood < B.YARD_WOOD and Kitchens.fetch_wood(sim, settler, claims, yard):
		return true
	return yard.amount(B.Good.TIMBER) > 0 and Tasks.start_at(sim, settler, Settler.Task.SPLIT, yard.id)


## A tick with a mallet.
static func split(sim: Colony, settler: Settler) -> void:
	var yard := sim.building_by_id(settler.to_id)
	if yard == null or yard.amount(B.Good.TIMBER) <= 0:
		settler.clear_task()
		return
	yard.making += 1
	Tasks.end_stint(settler, B.SPLIT_STINT)
	if yard.making >= B.SPLIT_TICKS:
		yard.making -= B.SPLIT_TICKS
		yard.add(B.Good.TIMBER, -1)
		sim.clapboard += 1


## Whether people are at a yard with nothing to split, and no lumber to be had.
static func lacks_wood(sim: Colony, yard: Building) -> bool:
	return (
		yard.job() == Defs.Job.SPLIT and yard.amount(B.Good.TIMBER) == 0 and sim.on_the_way(yard, B.Good.TIMBER) == 0
		and not sim.workers_at(yard.id).is_empty() and Construction.lumber_to_spare(sim) <= 0
	)


## Whether anyone is splitting wood, or would be if there were any.
static func is_worked(sim: Colony) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.job() == Defs.Job.SPLIT and not sim.workers_at(each.id).is_empty())


## About how many loads they split here in a week, with wood enough.
static func a_week(sim: Colony, yard: Building) -> int:
	var walk := Kitchens.far_to(sim, yard, [B.Good.TIMBER]) * 2.0 / B.LOAD[B.Good.TIMBER] / B.WALK_SPEED
	var made := 0.0
	for settler in sim.settlers:
		if settler.site == yard.id and not settler.refuses:
			made += Morale.pace(sim, settler) / 100.0 / (B.SPLIT_TICKS + walk)
	return roundi(made * 7 * B.TICKS_PER_DAY)


# --- Sending it home -------------------------------------------------------------


## Whether London would be glad of some with the first ship, without having ordered it.
static func is_bonus(sim: Colony) -> bool:
	return sim.ship.with_letters().is_empty() and Warnings.was_said(sim, Warnings.Kind.BOARDS)


## Whether to bring it up: at Jamestown in the autumn, once the worst of the first summer is over and there are hands to spare, or
## as soon as London orders it.
static func is_time(sim: Colony) -> bool:
	if not sim.ship.has_sailed() or sim.picks_work:
		return false
	return sim.day() >= (B.BOARDS_FROM if sim.ship.is_real else B.BOARDS_FROM_ELSEWHERE) or Orders.current(sim).has(Orders.Order.CLAPBOARD)


## Loads gone home toward what the last letter ordered. What went as a gift doesn't count.
static func sent(sim: Colony) -> int:
	var letters := sim.ship.with_letters()
	return maxi(0, sim.ship.boards - int(letters.back().get("bonus", 0))) if not letters.is_empty() else 0


## Puts what a ship came for aboard, where so much had gone already. Says how much of it was the gift that nobody had ordered.
static func take_aboard(sim: Colony, is_ordered: bool, gone: int) -> int:
	if is_ordered:
		sim.clapboard -= clampi(B.ORDER_CLAPBOARD - gone, 0, sim.clapboard)
		return 0
	if not is_bonus(sim) or sim.clapboard < B.BONUS_CLAPBOARD:
		return 0
	sim.clapboard -= B.BONUS_CLAPBOARD
	return B.BONUS_CLAPBOARD


## Puts some on a ship that waits to be filled.
static func load_boards(sim: Colony, count: int) -> String:
	if not Lading.is_loading(sim) or not Lading.wants_gold(sim):
		return "There is no ship waiting to be loaded."
	count = mini(count, mini(Lading.room(sim), sim.clapboard))
	if count <= 0:
		return "There is no clapboard to load."
	sim.clapboard -= count
	sim.ship.boards += count
	sim.revision += 1
	Lading.look_if_full(sim)
	return ""


# --- On the walls ----------------------------------------------------------------


## What the next thing to be done to its walls takes.
static func price(home: Building) -> Dictionary:
	return {"lumber": BRICKS[home.kind], "food": BRICKMAKERS_EAT[home.kind]} if home.boarded else {"lumber": BOARDS[home.kind]}


## Why the walls of a building can't be boarded now, or "" if they can.
static func walls_problem(sim: Colony, home: Building) -> String:
	if home == null or not may_board(sim, home) or home.boarding:
		return "Its walls can't be boarded."
	if sim.picks_work:
		return Prices.problem(sim, price(home))
	if sim.clapboard < B.WALL_BOARDS:
		return "It takes %d loads of clapboard, and you have %d." % [B.WALL_BOARDS, sim.clapboard]
	return ""


## Whether it is a building whose walls could be made better, and people here have thought of it: first with clapboard, then with brick.
static func may_board(sim: Colony, home: Building) -> bool:
	if home.kind not in Defs.SHARED_HOMES or not home.done or home.broken or home.dismantling:
		return false
	if home.boarded:
		return sim.picks_work and not home.bricked and Cards.has(sim, Cards.Card.MASON)
	var is_thought_of := Carts.has_shop(sim) and Cards.has(sim, Cards.Card.JOINER) if sim.picks_work else not sim.ship.landings.is_empty() or sim.unlock_all
	return is_thought_of


## Sets the clapboard or lumber aside and sends some of the idle, or gives it up and takes that back.
static func board_walls(sim: Colony, id: int, on: bool) -> String:
	var home := sim.building_by_id(id)
	if not on:
		if home == null or not home.boarding:
			return "Nobody is boarding its walls."
		give_up(sim, home)
		Crews.release(sim, home)
		sim.revision += 1
		return ""
	var problem := walls_problem(sim, home)
	if problem != "":
		return problem
	home.boarded_with_lumber = sim.picks_work
	if sim.picks_work:
		Prices.take(sim, price(home))
	else:
		sim.clapboard -= B.WALL_BOARDS
	home.boarding = true
	home.making = 0
	home.closed = false
	if sim.picks_work:  # Whoever likes comes and does it.
		sim.revision += 1
		return ""
	var able := Crews.able_to_carry(sim)
	var crew := Crews.suggest_workers(sim, home).filter(func(each: int) -> bool: return able.has(each))
	if not crew.is_empty():
		Crews.send_workers(sim, id, crew)
	sim.revision += 1
	return ""


static func give_up(sim: Colony, home: Building) -> void:
	if home.boarding:
		if home.boarded_with_lumber:
			Prices.give_back(sim, price(home))
		else:
			sim.clapboard += B.WALL_BOARDS
		home.boarding = false
		home.making = 0


## A tick of nailing it up.
static func nail_up(sim: Colony, settler: Settler, home: Building) -> void:
	home.making += settler.build_rate()
	if home.making < TICKS[home.kind]:
		return
	home.making = 0
	home.boarding = false
	home.bricked = home.boarded
	home.boarded = true
	for other in sim.settlers:
		if other.task == Settler.Task.BUILD and other.to_id == home.id:
			other.clear_task()
	Crews.release(sim, home)
	sim.revision += 1
