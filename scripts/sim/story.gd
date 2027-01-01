extends RefCounted
## Jamestown's opening told as one story, where people choose their own work: from 8 June 1607, with half a fort, to the day
## Newport sails and the peace after it. Each thing that happens is a page of the journal (`sim.journal`). The game stops for three of
## them, and nothing else interrupts until he sails: the advisers say nothing, and only lumber camps can be built (EARLY). He sails on
## 22 June, or as soon as both things he asked for are done.
##
## What came before is in the journal already, with its dates: the landing, the stolen hatchet, and the great attack of 26 May, which
## only the ships' guns ended. Until the wall is closed men are shot out of the grass: see fort.gd. Then Newport sails, and days later
## there is word of peace. What the pages say is in the view: see journal_words.gd.

const Building := preload("res://scripts/sim/building.gd")
const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

enum Page { LANDING, SAIL, QUARREL, ATTACK, FORT, SAILED, PEACE, HALF_BUILT, GOLD, FIRE, ALARM }
## Those that the game stops for. The rest are only written down.
const STOPS: Array[Page] = [Page.HALF_BUILT, Page.SAILED, Page.PEACE, Page.FIRE, Page.ALARM]
const STANDS := 60  ## Cells round the middle of the fort where people stand as it opens.
const BEGINS := Vector2i(6, 8)  ## The day the game opens.
## What was written before that, and when.
const BEFORE: Dictionary[Page, Vector2i] = {
	Page.LANDING: Vector2i(5, 14), Page.SAIL: Vector2i(5, 17), Page.QUARREL: Vector2i(5, 18), Page.ATTACK: Vector2i(5, 27),
}
const ATTACKED := Vector2i(5, 26)
const GRAVES := 2  ## One boy was killed that day, and a man died of his wounds.
## What can be built before Newport sails. The rest is thought of after that.
const EARLY: Array[String] = [Defs.LANDING, Defs.LUMBER_CAMP]
const SAILS_AFTER := 40  ## Ticks from when the last of it is done.
const PEACE_FROM := Vector2i(6, 25)  ## Word of it came three days after Newport had sailed.
const LOOKS := 6  ## Cells that they looked for a place in.
const BURIED := Vector2i(1, -7)  ## Where the graves are, from the south corner of the fort.


## Whether this game tells it.
static func is_told(sim: Colony) -> bool:
	return sim.picks_work and sim.ship.is_real


## Until the ship that brought everyone has sailed.
static func is_opening(sim: Colony) -> bool:
	return is_told(sim) and sim.ship.landings.is_empty() and sim.ship.at == Ship.At.HERE


## Until the first ship comes from England. Nobody asks what rank a camp has.
static func is_first_year(sim: Colony) -> bool:
	return is_told(sim) and sim.ship.landings.is_empty()


static func is_written(sim: Colony, page: Page) -> bool:
	return sim.journal.any(func(each: Dictionary) -> bool: return each["page"] == page)


static func _write(sim: Colony, page: Page, more := {}) -> void:
	var entry := {"page": page, "day": sim.day(), "alive": sim.settlers.size()}
	entry.merge(more)
	sim.journal.append(entry)


static func _on(when: Vector2i) -> int:
	return Calendar.day_of(B.START_YEAR, when)


## Everything as it stood on 8 June.
static func begin(sim: Colony) -> void:
	if not is_told(sim):
		return
	sim.tick_count = _on(BEGINS) * B.TICKS_PER_DAY
	sim.ship.ticks_left -= sim.tick_count
	for page in BEFORE:
		_write(sim, page, {"day": _on(BEFORE[page])})
	# Their chief has been, and nobody is asked to meet him again.
	sim.neighbors.is_met = true
	sim.neighbors.visits = 1
	sim.neighbors.last_visit = _on(BEFORE[Page.QUARREL])
	if Fort.is_told(sim):
		War.was_attacked(sim, _on(BEFORE[Page.QUARREL]), _on(ATTACKED))
		Fort.begin(sim)
	_hang_a_sail(sim)
	_dig_graves(sim)
	if not sim.map.fort.is_empty():  # They keep inside it.
		var spots := Tasks.cells_around(sim, Rect2i(Vector2i(Fort.middle_of(sim).round()), Vector2i.ONE).grow(1), STANDS)
		for settler in sim.settlers:
			settler.pos = Vector2(spots[settler.id % spots.size()])
	_write(sim, Page.HALF_BUILT)
	sim.lumber_had = sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER)


static func new_day(sim: Colony) -> void:
	if is_first_year(sim) and not sim.settlers.is_empty() and Fort.is_told(sim):
		_hear_of_peace(sim)


## Those whom the rest of the story needs are only wounded in the opening, and never killed.
static func is_spared(sim: Colony, settler: Settler) -> bool:
	return is_opening(sim) and (settler.trade == "captain" or settler == Worship.chaplain(sim))


## With all that he asked for done he has no reason to stay, so that the player isn't left waiting.
static func see_him_off(sim: Colony) -> void:
	if is_opening(sim) and sim.ship.ticks_left > SAILS_AFTER and Orders.current(sim).all(func(order: Orders.Order) -> bool: return Orders.is_met(sim, order)):
		sim.ship.ticks_left = SAILS_AFTER


## The wall has been closed while his ship was still there.
static func fort_done(sim: Colony) -> void:
	_write(sim, Page.FORT)


static func sailed(sim: Colony) -> void:
	Fort.leave_cannon(sim)
	_write(sim, Page.SAILED, {"guns": sim.guns, "food": int(Food.days_of_food(sim)), "outside": sim.settlers.size() - Housing.housed(sim), "walled": int(Fort.is_closed_now(sim)), "hunt": int(_lives(sim, "Robert Hunt"))})
	if sim.guns > 0:
		sim.saluted_on = sim.day()


static func _lives(sim: Colony, name: String) -> bool:
	return sim.settlers.any(func(each: Settler) -> bool: return each.name == name)


## Whether those who come now are the first since the attack, so that it is the first thing they speak of.
static func is_first_visit(sim: Colony) -> bool:
	return is_first_year(sim) and is_written(sim, Page.PEACE) and sim.neighbors.visits <= 2 and sim.neighbors.visit == Neighbors.Visit.HERE


## Newport's refiners take the dirt by the river for gold. Nobody has to dig it.
static func tell_of_gold(sim: Colony) -> void:
	if is_told(sim):
		_write(sim, Page.GOLD)


## Somebody sees the great fire.
static func sound_alarm(sim: Colony, where: String) -> void:
	var smith := sim.settlers.any(func(each: Settler) -> bool: return each.name == "John Smith")
	_write(sim, Page.ALARM, {"where": where, "smith": int(smith)})


## The morning after the great fire, which took so many buildings and so much food.
static func tell_of_fire(sim: Colony, more: Dictionary) -> void:
	_write(sim, Page.FIRE, more)


## With no wall there is none, and the shooting goes on.
static func _hear_of_peace(sim: Colony) -> void:
	if is_opening(sim) or sim.war.attacks == 0 or sim.war.is_truce or sim.war.battle != null or not Fort.is_closed_now(sim):
		return
	if sim.day() >= Calendar.day_of(B.START_YEAR, PEACE_FROM):
		War.settle(sim)
		_write(sim, Page.PEACE)


## Whether they leave the colony alone, as they did until the spring, unless it has wronged them since. That also gives time to close
## the wall again after the fire.
static func is_quiet(sim: Colony) -> bool:
	return (is_first_year(sim) or Chapter.is_on(sim)) and sim.war.is_truce and sim.war.blood == 0 and sim.war.burnings == 0


# --- What stood there already ------------------------------------------------


## In the middle of the fort.
static func _hang_a_sail(sim: Colony) -> void:
	if not sim.map.fort.is_empty():
		_put(sim, Defs.SAIL_CHURCH, Vector2i(Fort.middle_of(sim).round()) - Defs.size_of(Defs.SAIL_CHURCH, 0) / 2)


## The first graves are inside the west wall, as they were, so that nobody outside could count the dead.
static func _dig_graves(sim: Colony) -> void:
	if sim.map.fort.is_empty():
		return
	var yard := _put(sim, Defs.GRAVEYARD, sim.map.fort[1] + BURIED)
	if yard != null:
		yard.graves = GRAVES


## Puts one up in the closest place to somewhere.
static func _put(sim: Colony, kind: String, near: Vector2i) -> Building:
	var cells := WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(LOOKS))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var by := near.distance_squared_to(a) - near.distance_squared_to(b)
		return by < 0 if by != 0 else a < b
	)
	for cell: Vector2i in cells:
		if Construction.placement_problem(sim, kind, cell) == "":
			var made := Construction.add_building(sim, kind, cell)
			Construction.finish(sim, made)
			return made
	return null
