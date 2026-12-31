extends "res://tests/test_colony.gd"
## What it takes to grow where people choose their own work: homes, and neighbors who mind every roof.

const Fittings := preload("res://scripts/sim/fittings.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Place := preload("res://scripts/sim/place.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Rings := preload("res://tools/rings.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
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


## Nobody minds that there is no public house. An evening at one lifts their spirits for a week.
func test_growing_treat() -> void:
	var sim := _survival()
	var someone := sim.settlers[0]
	someone.home = 0
	someone.grief = B.GRIEVES_FOR
	var before := Morale.morale_ahead(sim, someone)
	check(before < 100 - PublicHouse.WITH_ALE, "someone who grieves is content: %d" % before)
	check(Needs.wants_a_treat(sim, someone), "nobody would go to one")
	someone.cheer = PublicHouse.WITH_ALE
	someone.cheered_until = sim.day() + Needs.CHEERS_FOR
	check_eq(Morale.morale_ahead(sim, someone), before + PublicHouse.WITH_ALE, "morale after an evening there")
	check(not Needs.wants_a_treat(sim, someone), "they go again the next day")
	someone.cheered_until = sim.day()
	check_eq(Morale.morale_ahead(sim, someone), before, "morale once it has worn off")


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
	check(not Morale.complaints(sim, other).has(B.Complaint.NO_HOME), "a couple wants a homestead before anyone has thought of one")
	sim.cards.append(Cards.Card.PLANTERS)
	check(Morale.complaints(sim, other).has(B.Complaint.NO_HOME), "a couple doesn't want a homestead")
	one.spouse = -1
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


## Nobody goes along the shore. Whoever has seen the water knows of the fish in it.
func test_growing_fish() -> void:
	var sim := _survival()
	for goal: Expedition.Goal in [Expedition.Goal.LEFT, Expedition.Goal.RIGHT, Expedition.Goal.RIVER]:
		check(Exploring.offer(sim, goal).is_empty(), "a trip that way: %d" % goal)
		check(sim.apply_command({"type": "explore", "goal": goal}) != "", "they go that way: %d" % goal)
	check(not Boats.is_ready(sim), "a boat with nowhere to go")
	sim.neighbors.is_met = false
	check(not Exploring.offer(sim, Expedition.Goal.TOWN).is_empty(), "nobody can go to the smoke")
	Fishing.find_what_is_seen(sim)
	check_eq(sim.map.known_fish.size(), sim.map.fish.size(), "fish, once the whole country has been seen")


## Friendly neighbors come to see who is there, if nobody has been to see them.
func test_growing_met() -> void:
	var sim := _survival()
	sim.neighbors.is_met = false
	sim.neighbors.ticks_left = 0
	sim.tick_count = (B.COMES_LOOKING - 1) * B.TICKS_PER_DAY
	for i in B.TICKS_PER_DAY - 1:
		sim.tick()
	check_eq(sim.neighbors.visit, Neighbors.Visit.AWAY, "the day before")
	for i in 12 * B.TICKS_PER_DAY:
		if sim.neighbors.is_met:
			break
		sim.tick()
	check(sim.neighbors.is_met and sim.neighbors.visit == Neighbors.Visit.HERE, "they never come")
	check(sim.day() >= 58 and sim.day() <= 64, "they come on day %d" % sim.day())
	check_eq(sim.meetings.size(), 1, "how often they are introduced")
	check_eq(sim.meetings[0]["went"], 0, "who went to them")


## A few come for the stores once they are angry enough, whatever the time of year.
func test_growing_small_raids() -> void:
	var sim := _survival()
	sim.neighbors.regard = 50
	sim.tick_count = 60 * B.TICKS_PER_DAY
	check(War.anger(sim) < W.RAIDS_AT and not War.may_raid(sim), "they come for nothing")
	War.new_day(sim)
	check_eq(sim.war.due, 60 + W.COMES_AFTER.x, "how long it would take them")
	for i in 22:
		_built(sim, Defs.STOREHOUSE)
	sim.war.asked = 1  # They have asked for something lately, so there is no more to say.
	sim.war.asked_on = 60
	check(War.may_raid(sim) and not War.is_at_war(sim), "they don't mind twenty buildings")
	check(not War.has_begun(sim), "people think of walls with nothing to fear")
	War.new_day(sim)
	check(sim.war.battle == null, "they come at once")
	sim.tick_count = sim.war.due * B.TICKS_PER_DAY
	War.new_day(sim)
	check_eq(sim.war.battle.size, W.RAID_SIZES[0], "how many come first")
	check(sim.war.due >= sim.day() + W.RAIDS_APART.x and sim.war.due <= sim.day() + W.RAIDS_APART.y, "when they come next")
	check(sim.war.notices.is_empty() and sim.war.next_raid < 0, "somebody sees them coming")
	check(War.has_begun(sim), "nobody thinks of a palisade once they are here")
	check(sim.war.battle.goes_on and not War.stops_the_clock(sim), "everything stops for so few")
	check(sim.war.battle != null and sim.war.battle.kind != 0, "nobody comes")
	check(not WarWords.under_attack(sim).is_empty(), "nothing is said")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")
	var began := sim.tick_count
	while sim.war.battle != null and sim.tick_count < began + 1000:
		sim.tick()
	check(sim.war.battle == null and sim.tick_count > began + 20, "no time passes while it goes on")
	var given := sim.war.notices.map(func(each: Dictionary) -> int: return each["kind"])
	check_eq(given, [WarState.Notice.RESULT, WarState.Notice.WALL], "what is said of it")
	check(sim.war.is_only_advice(0) and not sim.war.is_only_advice(1), "which of them stops the game")
	check_eq(WarWords.notice(sim, sim.war.notices[1])["build"], Defs.PALISADE, "what it opens")
	check(not WarWords.raided(sim, sim.war.notices[0]).is_empty(), "nothing is said of how it ended")


## Each raid is bigger than the last, for friendly neighbors and aggressive ones alike, however few men they have left themselves.
func test_growing_in_force() -> void:
	for temper: Place.Temper in [Place.Temper.FRIENDLY, Place.Temper.AGGRESSIVE]:
		var sim := _survival()
		sim.war.temper = temper
		if temper == Place.Temper.AGGRESSIVE:
			sim.tick_count = 5 * B.TICKS_PER_DAY
			sim.neighbors.regard = 30
			check(War.anger(sim) >= W.RAIDS_AT, "they are angry from the start")
			check(not War.may_raid(sim), "they come before they have said a word")
			War.warn_off(sim)
		sim.war.fighters = 0
		var last := 0
		for i in W.RAID_SIZES.size() + 3:
			sim.war.battle = null
			War.raid(sim)
			var fight := sim.war.battle
			check(fight.size > last or fight.size >= W.RAIDS_IN_THE_END.x, "%d after %d" % [fight.size, last])
			check_eq(War.stops_the_clock(sim), fight.size >= W.WATCHED_FROM, "whether the player watches %d" % fight.size)
			check(fight.goes_on or fight.wall_burns > 0, "nothing for the bulwarks")
			last = fight.size
		check(last >= 150 and last <= 200, "%d in the end" % last)
		check_eq(sim.war.snipes, 0, "arrows out of the grass after a few raiders")
		check(War.may_raid(sim) == false, "again at once")


## What raiders burn is shut until it is fixed, and a wall can be climbed by a bulwark that is.
func test_growing_burned() -> void:
	var sim := _survival()
	var store := _built(sim, Defs.BUNKHOUSE)
	Fire.start_raid(sim, [store.id])
	for i in B.FIRE_LASTS + 2:
		Fire.update(sim)
		sim.tick_count += 1
	check(sim.buildings.has(store) and store.broken and not Fire.is_burning(sim), "it is gone")
	sim.buildings.erase(store)
	sim.war.attacks = 1
	var made := Rings.round_the_camp(sim)
	check_eq(sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": [] as Array[int]}), "", "a wall")
	var wall := Palisade.standing(sim)[0]
	Palisade.finish_now(sim, wall)
	check(Approach.is_walled(sim), "the camp is shut in")
	var bulwark := Palisade.bulwark_at(sim, wall.bulwarks[0])
	for i in W.MEN_TO_COVER:
		sim.settlers[i].is_woman = false
		sim.settlers[i].site = bulwark.id
	var kept := Palisade.cover_now(sim, wall).size()
	Repairs.burn(sim, bulwark)
	check(bulwark.is_shut() and sim.workers_at(bulwark.id).is_empty(), "its men stay in it")
	check(Palisade.cover_now(sim, wall).size() < kept, "nobody could climb there")
	check(Approach.is_walled(sim), "the wall is gone")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "the same after loading")
	sim.tick_count += (Repairs.RUIN_AFTER + 1) * B.TICKS_PER_DAY
	sim.needs_off = false
	Repairs.new_day(sim)
	check(not bulwark.ruined, "it falls in")
	Repairs._open_again(sim, bulwark)
	check(not bulwark.is_shut(), "it never opens again")
	_mount_a_cannon(sim, bulwark)


## Only one bulwark can have it, and the neighbors mind.
func _mount_a_cannon(sim: Colony, bulwark: Building) -> void:
	check(not Fittings.may_fit(sim, bulwark), "there is a cannon with no gunner")
	sim.cards.append(Cards.Card.GUNNER)
	check(Fittings.may_fit(sim, bulwark), "it can't be mounted")
	var before: int = Patience.growth(sim)[War.Cause.WALL]
	bulwark.fitted = true
	check_eq(Patience.growth(sim)[War.Cause.WALL], before + W.CANNON_ANGERS, "how much they mind")
	var other: Building = Militia.on_walls(sim).filter(func(each: Building) -> bool: return each != bulwark)[0]
	var lumber := Construction.lumber_to_spare(sim)
	check_eq(sim.apply_command({"type": "fit", "id": other.id, "on": true}), "", "moving it")
	check_eq(Construction.lumber_to_spare(sim), lumber, "the lumber after")
	check(bulwark.fitted and Fittings.is_cannon_moving(sim), "it can be fired on the way")
	check_eq(sim.apply_command({"type": "fit", "id": other.id, "on": false}), "", "stopping")
	check(bulwark.fitted and Construction.lumber_to_spare(sim) == lumber and not Fittings.is_cannon_moving(sim), "it isn't back where it was")
	Repairs.burn(sim, bulwark)
	check(bulwark.fitted, "it burned with the bulwark")
	sim.apply_command({"type": "fit", "id": other.id, "on": true})
	other.making = Fittings.TICKS[Defs.BULWARK]
	Fittings.fit(sim, sim.settlers[0], other)
	check(other.fitted and not bulwark.fitted, "it isn't in one place")
	check_eq(Patience.growth(sim)[War.Cause.WALL], before + W.CANNON_ANGERS, "how much they mind after")


## Nobody is cheerful without a church, or content with many dead or sick.
func test_growing_mood() -> void:
	var sim := _survival()
	var one := sim.settlers[0]
	sim.tick_count = 30 * B.TICKS_PER_DAY
	check(not Morale.misses_chapel(sim), "they want a church in the first weeks")
	sim.tick_count = 70 * B.TICKS_PER_DAY
	var sail := _built(sim, Defs.SAIL_CHURCH)
	check(not Morale.misses_chapel(sim), "a camp wants more than a sail")
	sim.ranked_on = [60]
	check(Morale.complaints(sim, one).has(B.Complaint.NO_CHAPEL) and Morale.morale_ahead(sim, one) <= B.NO_CHAPEL_MOST, "a sail is enough")
	check(Widgets.mood(B.NO_CHAPEL_MOST) != "cheerful", "they are cheerful")
	var chapel := _built(sim, Defs.CHAPEL)
	check(not Morale.complaints(sim, one).has(B.Complaint.NO_CHAPEL), "a chapel isn't")
	chapel.closed = true
	check(Morale.misses_chapel(sim), "one that is shut will do")
	chapel.closed = false
	check(sail.done and not Morale.is_stricken(sim), "nobody is sick")
	for i in 15:
		sim.settlers[i + 1].sick = 100
	check(Morale.is_stricken(sim) and Morale.morale_ahead(sim, one) <= B.STRICKEN_MOST, "nobody minds the sick")
	check(Widgets.mood(B.STRICKEN_MOST) == "grumbling", "what it is called")


## Every cause has something said of it.
func test_growing_words() -> void:
	for cause: int in War.Cause.values():
		check(WarWords.CAUSES.has(cause) and WarWords.REASONS.has(cause), "nothing said of %s" % War.Cause.find_key(cause))
	for cause in Patience.GROWTH:
		check(WarWords.COMPLAINTS.has(cause), "they say nothing of %s" % War.Cause.find_key(cause))


## A great raid goes from house to house where no wall keeps it out.
func test_growing_house_to_house() -> void:
	var sim := _survival()
	sim.buildings[0].add(B.Good.TIMBER, 300)
	for i in 4:
		for cell in Tasks.cells_around(sim, Rect2i(sim.map.start, Vector2i.ONE), 900):
			if sim.apply_command({"type": "place_building", "kind": Defs.BUNKHOUSE, "cell": cell, "workers": [] as Array[int], "trees": [] as Array[Vector2i]}) == "":
				break
	sim.apply_command({"type": "dev_finish", "id": 0})
	check_eq(sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.BUNKHOUSE and each.done).size(), 4, "bunkhouses to hide in")
	var before := sim.settlers.size()
	War.come_in_force(sim, 200)
	var loaded: Colony = null
	for i in 4000:
		if sim.war.battle == null:
			break
		if loaded == null and not sim.war.battle.doors.is_empty():
			loaded = Colony.new()
			loaded.from_dict(JSON.parse_string(sim.to_json()))
			check(loaded.to_json() == sim.to_json(), "the same after loading, as they break in")
		sim.tick()
	check(loaded != null, "nobody tried a door")
	var result: Dictionary = sim.war.notices.filter(func(given: Dictionary) -> bool: return given.has("sacked"))[-1]
	print("  killed ", before - sim.settlers.size(), " of ", before, ", broke into ", result["sacked"], ", burned ", result["lit"])
	check(result["sacked"] >= 2 and result["lit"] >= 2, "they broke into %d and burned %d" % [result["sacked"], result["lit"]])
	check((before - sim.settlers.size()) * 100 / before >= 15, "only %d of %d died" % [before - sim.settlers.size(), before])
