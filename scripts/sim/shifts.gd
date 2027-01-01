extends RefCounted
## On trial, in Survival (`sim.picks_work`): people work in shifts of about three days. After one, whoever worked there is free:
## they eat, rest, drink and pray, and then look for work again (see choosing.gd). They were paid in meals for a while, at
## 1 to 3 a shift, but the player never had a reason to change it.

const Homesteads := preload("res://scripts/sim/homesteads.gd")
const B := preload("res://scripts/sim/balance.gd")
const Beds := preload("res://scripts/sim/beds.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const War := preload("res://scripts/sim/war.gd")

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

## Done in one spot, or at the closest tree, so that whoever walks with one of these to do is on their way there, and their shift hasn't begun.
const IN_ONE_SPOT: Array[Settler.Task] = [Settler.Task.BUILD, Settler.Task.COOK, Settler.Task.FISH, Settler.Task.SMOKE, Settler.Task.BREW, Settler.Task.TAR, Settler.Task.CHOP, Settler.Task.REPORT]

## In the middle of these, a shift isn't over.
const FINISHES: Array[Settler.Task] = [Settler.Task.HAUL, Settler.Task.HUNT, Settler.Task.BURY, Settler.Task.DRILL, Settler.Task.FIGHT, Settler.Task.SHELTER, Settler.Task.STEAL, Settler.Task.STOCKS]


static func is_on(sim: Colony) -> bool:
	return sim.picks_work and not sim.needs_off


# --- Shifts --------------------------------------------------------------------


## Each tick, those whose shift is over go.
static func update(sim: Colony) -> void:
	if not is_on(sim) or War.keeps_everyone(sim):
		return
	for settler in sim.settlers:
		if War.has_hold_of(sim, settler) or settler.site <= 0 or settler.sick > 0 or settler.refuses or settler.task in [Settler.Task.EAT, Settler.Task.VISIT]:
			continue
		if sim.building_by_id(settler.site) == null or Homesteads.is_planter(sim, settler):
			continue
		if settler.task in IN_ONE_SPOT and not settler.path.is_empty():
			continue
		settler.shift -= 1
		if settler.shift <= 0 and settler.carrying == B.Good.NONE and settler.task not in FINISHES and not Repairs.is_fixing(sim, settler) and not Militia.must_stay(sim, settler):
			Crews.send_home(sim, settler)
			settler.off_until = sim.tick_count + FREE
			Beds.after_shift(sim, settler)
			sim.revision += 1


## When someone takes up work somewhere.
static func begin(sim: Colony, settler: Settler, place: Building) -> void:
	settler.last_site = place.id
	settler.reported = false
	settler.fixing = 0
	settler.shift = LENGTH * (100 - VARIES + (settler.id * 37 + sim.day() * 11) % (VARIES * 2 + 1)) / 100


## Whether someone is eating, resting or only just done, and isn't looking for work.
static func is_off(sim: Colony, settler: Settler) -> bool:
	return is_on(sim) and settler.site == 0 and (sim.tick_count < settler.off_until or settler.task in [Settler.Task.EAT, Settler.Task.VISIT])


## How many are looking for work, and how many of the idle aren't, as they are between shifts.
static func idle_and_off(sim: Colony) -> Vector2i:
	var found := Vector2i.ZERO
	var busy := Crews.own_work(sim)
	for settler in sim.settlers:
		if settler.site != 0 or not settler.is_idle() or busy.has(settler.id):
			continue
		if is_off(sim, settler):
			found.y += 1
		else:
			found.x += 1
	return found


# --- Eating --------------------------------------------------------------------


## How hungry someone can get where they are now, or -1 if there is no end to it.
static func hungriest(sim: Colony, settler: Settler) -> int:
	if settler.site <= 0:
		return -1
	if Homesteads.is_settled(sim, settler):
		return 0
	return AT_WORK if settler.site > 0 and is_on(sim) else -1


## Whether someone wants a meal now. Those at work wait for the end of their shift, unless they are hungry.
static func wants_meal(settler: Settler) -> bool:
	return settler.hunger >= (WANTING if settler.site == 0 or settler.sick > 0 else HUNGRY)


## How much they eat: until they are full.
static func portion(settler: Settler) -> int:
	return mini(settler.hunger, MOST_EATEN)
