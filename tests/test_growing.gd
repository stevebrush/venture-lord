extends "res://tests/test_colony.gd"
## What it takes to grow where people choose their own work: company, homes, and neighbors who mind every roof.

const Cards := preload("res://scripts/sim/cards.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Place := preload("res://scripts/sim/place.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const W := preload("res://scripts/sim/war_balance.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_growing_")


func _survival() -> Colony:
	var place := Place.survival(42)
	place.picks_work = true
	place.fighting = true
	place.temper = Place.Temper.FRIENDLY
	var sim := Colony.new()
	sim.setup(42, place)
	sim.needs_off = true
	sim.neighbors.is_met = true
	sim.neighbors.ticks_left = 900 * B.TICKS_PER_DAY
	sim.apply_command({"type": "dev_reveal"})
	return sim


func _built(sim: Colony, kind: String) -> Building:
	var made := Building.new()
	made.id = 500 + sim.buildings.size()
	made.kind = kind
	made.cell = sim.map.landing + sim.map.inland() * 6
	made.done = true
	sim.buildings.append(made)
	return made


func test_growing_lonely() -> void:
	var sim := _survival()
	var someone := sim.settlers[0]
	someone.demeanor = B.Demeanor.STEADY
	someone.last_meal = Settler.Meal.HOT
	someone.needs[Needs.Need.COMPANY] = 60
	for day in 30:
		someone.since_meal = 0
		Needs.new_day(sim, someone)
	check(Morale.complaints(sim, someone).has(B.Complaint.LONELY), "hot meals are all the company anyone wants")
	var at_first: int = Morale.complaints(sim, someone)[B.Complaint.LONELY]
	for day in 80:
		Needs.new_day(sim, someone)
	check_eq(Morale.complaints(sim, someone)[B.Complaint.LONELY], B.LONELY_MOST, "after months of it")
	check(at_first > B.LONELY_MOST + 5, "it is as bad at once: %d" % at_first)
	someone.needs[Needs.Need.COMPANY] = 90
	Needs.new_day(sim, someone)
	check_eq(someone.lonely_for, 0, "days, once they have had company")


func test_growing_homes() -> void:
	var sim := _survival()
	var one := sim.settlers[0]
	var other := sim.settlers[1]
	for each in [one, other]:
		each.needs.assign([40, 90, 90])
	one.home = _built(sim, Defs.HOUSE).id
	other.home = _built(sim, Defs.BUNKHOUSE).id
	one.spouse = other.id
	other.spouse = one.id
	check(Morale.complaints(sim, other).has(B.Complaint.NO_HOME) and not Morale.complaints(sim, one).has(B.Complaint.NO_HOME), "who wants a house")
	other.spouse = -1
	Needs.new_day(sim, one)
	Needs.new_day(sim, other)
	check(one.needs[Needs.Need.REST] > other.needs[Needs.Need.REST], "they tire as fast in a house")
	for each in [one, other]:
		each.sick = 2
	check(Morale.morale_ahead(sim, one) >= Morale.morale_ahead(sim, other) + B.HOME_LIFTS, "a house is no comfort")


## Every building counts, and every length of wall. Friendship makes up for it, and wears away the faster the more there is.
func test_growing_angers() -> void:
	var sim := _survival()
	sim.neighbors.regard = 50
	var before := War.anger(sim)
	for i in 10:
		_built(sim, Defs.STOREHOUSE)
	check_eq(War.anger(sim), before + 10 * W.BUILDING_ANGERS, "after ten buildings")
	var wall := _built(sim, Defs.PALISADE)
	wall.done = false
	check_eq(War.causes(sim).get(War.Cause.WALL, 0), 0, "a wall that is only planned")
	for i in 100:
		wall.up[Vector2i(i, 0)] = []
	check_eq(War.causes(sim)[War.Cause.WALL], 10, "a wall of a hundred cells")
	var angry := War.anger(sim)
	sim.neighbors.regard = 70
	check_eq(War.anger(sim), angry - 20, "with friends")
	for i in 30:
		_built(sim, Defs.STOREHOUSE)
	sim.tick_count = 20 * B.TICKS_PER_DAY
	Patience.new_day(sim)
	check(Patience.grown(sim) >= 50, "it has hardly grown")
	check_eq(sim.neighbors.regard, 70 - Patience.grown(sim) / W.FADES_BY, "what they think ten days on")
	sim.picks_work = false
	check_eq(War.causes(sim).get(War.Cause.BUILDINGS, 0) + War.causes(sim).get(War.Cause.WALL, 0), 0, "none of it anywhere else")


## In the first autumn a few come for the stores, and more of them the more the colony has grown.
func test_growing_small_raids() -> void:
	var sim := _survival()
	sim.neighbors.regard = 50
	for i in 22:
		_built(sim, Defs.STOREHOUSE)
	sim.tick_count = 60 * B.TICKS_PER_DAY
	check(not War.are_bold(sim) and War.raids_at(sim) == W.FRIENDLY_FROM and not War.may_raid(sim), "they come in July")
	sim.tick_count = 115 * B.TICKS_PER_DAY
	check(War.are_bold(sim) and War.may_raid(sim) and not War.is_at_war(sim), "they don't come in September")
	check(not War.has_begun(sim), "people think of walls with nothing to fear")
	var few := War.small_band(sim)
	check(few >= W.SMALL_SIZE and few <= 15, "%d of them" % few)
	for i in 30:
		_built(sim, Defs.STOREHOUSE)
	check(War.small_band(sim) >= few + 7, "no more of them for a bigger colony")
	for i in 400:
		if sim.war.next_raid < 0:
			War._look_for_a_raid(sim)
	check(War.has_begun(sim) and sim.war.notices.size() == 1 and not sim.war.is_only_advice(0), "nobody says that a palisade is wanted")
	check_eq(WarWords.notice(sim, sim.war.notices[0])["build"], Defs.PALISADE, "what it opens")
	sim.war.next_raid = -1
	for i in 400:
		if sim.war.next_raid < 0:
			War._look_for_a_raid(sim)
	check(sim.war.is_only_advice(1), "the game stops for it again")
	War.raid(sim)
	check(sim.war.battle != null and sim.war.battle.kind != 0, "nobody comes")
	check(not WarWords.raid(sim).is_empty(), "nothing is said")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")


## Every cause has something said of it.
func test_growing_words() -> void:
	for cause: int in War.Cause.values():
		check(WarWords.CAUSES.has(cause) and WarWords.REASONS.has(cause), "nothing said of %s" % War.Cause.find_key(cause))
	for cause in Patience.GROWTH:
		check(WarWords.COMPLAINTS.has(cause), "they say nothing of %s" % War.Cause.find_key(cause))
