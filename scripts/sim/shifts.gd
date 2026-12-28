extends RefCounted
## On trial, in Survival (`sim.picks_work`): people work in shifts of about three days. After one, whoever worked there is free:
## they eat, rest, drink and pray, and then look for the work that suits them best. They were paid in meals for a while, at
## 1 to 3 a shift, but the player never had a reason to change it.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const LENGTH := 3 * B.TICKS_PER_DAY
const VARIES := 40  ## Percent shorter or longer that a shift may be, so that they don't all end at once.
const FREE := 40  ## Ticks after a shift before anyone looks for more work.
const PACE := 120  ## How fast people work, as a percentage, which makes up for the time that they are free.

## Hunger, in ticks of rest. People sit down to eat once they are WANTING, or in the middle of a shift, once they are really hungry.
const WANTING := 10 * B.TICKS_PER_DAY
const HUNGRY := 17 * B.TICKS_PER_DAY
const MOST_EATEN := 18 * B.TICKS_PER_DAY  ## At one sitting.
const LEAST_EATEN := 6 * B.TICKS_PER_DAY  ## Nobody walks to a fire with less than this to be had.
const AT_WORK := 13 * B.TICKS_PER_DAY  ## Nobody gets any hungrier than this at work, so work never starves anyone.

## Choosing work.
const BAR := 20  ## What work has to come to before anyone goes to it,
const LOW_SPIRITS := 30  ## and more for those in low spirits.
const KNOWS_IT := 10  ## Going back where they have just been, once,
const TIRES := 8  ## and what each shift after that takes off,
const MOST_TIRED := 32  ## up to this. Nobody tires of their own trade.
const RUN_DOWN := 3  ## One point for so many percent slower that work goes there, for wear.

## In the middle of these, a shift isn't over.
const FINISHES: Array[Settler.Task] = [Settler.Task.HAUL, Settler.Task.HUNT, Settler.Task.BURY, Settler.Task.DRILL, Settler.Task.FIGHT, Settler.Task.SHELTER, Settler.Task.STEAL, Settler.Task.STOCKS]


static func is_on(sim: Colony) -> bool:
	return sim.picks_work and not sim.needs_off


# --- Shifts --------------------------------------------------------------------


## Each tick, those whose shift is over go.
static func update(sim: Colony) -> void:
	if not is_on(sim) or sim.war.battle != null:
		return
	for settler in sim.settlers:
		if settler.site <= 0 or settler.sick > 0 or settler.refuses or settler.task in [Settler.Task.EAT, Settler.Task.VISIT]:
			continue
		if sim.building_by_id(settler.site) == null:
			continue
		settler.shift -= 1
		if settler.shift <= 0 and settler.carrying == B.Good.NONE and settler.task not in FINISHES and not Militia.must_stay(sim, settler):
			Crews.send_home(sim, settler)
			settler.off_until = sim.tick_count + FREE
			sim.revision += 1


## When someone takes up work somewhere.
static func begin(sim: Colony, settler: Settler, place: Building) -> void:
	settler.stints = settler.stints + 1 if settler.last_site == place.id else 1
	settler.last_site = place.id
	settler.shift = LENGTH * (100 - VARIES + (settler.id * 37 + sim.day() * 11) % (VARIES * 2 + 1)) / 100


## Whether someone is eating, resting or only just done, and isn't looking for work.
static func is_off(sim: Colony, settler: Settler) -> bool:
	return is_on(sim) and settler.site == 0 and (sim.tick_count < settler.off_until or settler.task in [Settler.Task.EAT, Settler.Task.VISIT])


## How many are looking for work, and how many of the idle aren't, as they are between shifts.
static func idle_and_off(sim: Colony) -> Vector2i:
	var found := Vector2i.ZERO
	for id in sim.workers_at(0):
		if is_off(sim, sim.settler_by_id(id)):
			found.y += 1
		else:
			found.x += 1
	return found


# --- Eating --------------------------------------------------------------------


## How hungry someone can get where they are now, or -1 if there is no end to it.
static func hungriest(sim: Colony, settler: Settler) -> int:
	return AT_WORK if settler.site > 0 and is_on(sim) else -1


## Whether someone wants a meal now. Those at work wait for the end of their shift, unless they are hungry.
static func wants_meal(settler: Settler) -> bool:
	return settler.hunger >= (WANTING if settler.site == 0 or settler.sick > 0 else HUNGRY)


## How much they eat: until they are full.
static func portion(settler: Settler) -> int:
	return mini(settler.hunger, MOST_EATEN)


# --- Choosing work ----------------------------------------------------------------


## What habit and the state of a place add to how good the work there looks, or take off it.
static func draw(settler: Settler, place: Building, is_trade: bool, works: int) -> int:
	var points := -(100 - works) / RUN_DOWN
	if settler.last_site == place.id and settler.stints == 1:
		points += KNOWS_IT
	elif settler.last_site == place.id and not is_trade:
		points -= mini(MOST_TIRED, (settler.stints - 1) * TIRES)
	return points


static func bar(settler: Settler) -> int:
	return BAR + (0 if settler.morale >= B.WILLING_FROM else LOW_SPIRITS)
