extends "res://tests/test_colony.gd"
## From a camp to a chartered town, where that is in place of orders and a term.

const Cards := preload("res://scripts/sim/cards.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Rings := preload("res://tools/rings.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Supply := preload("res://scripts/sim/supply.gd")
const Town := preload("res://scripts/sim/town.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const War := preload("res://scripts/sim/war.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_ranks_")


func _survival() -> Colony:
	var place: Place = Place.survival(42)
	place.picks_work = true
	place.fighting = true
	place.temper = Place.Temper.FRIENDLY
	var sim := Colony.new()
	sim.setup(42, place)
	sim.needs_off = true
	sim.apply_command({"type": "dev_reveal"})
	return sim


func _built(sim: Colony, kind: String, away := 6) -> Building:
	var made := Building.new()
	made.id = 500 + sim.buildings.size()
	made.kind = kind
	made.cell = sim.map.landing + sim.map.inland() * away
	made.done = true
	sim.buildings.append(made)
	return made


func _same_after_loading(sim: Colony) -> void:
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


## Everything at once makes a settlement. Losing some of it later changes nothing.
func test_ranks_settlement() -> void:
	var sim := _survival()
	check_eq(Ranks.rank(sim), Ranks.Rank.CAMP, "what it is at first")
	check(Orders.current(sim).is_empty(), "London gives orders too")
	_built(sim, Defs.STOREHOUSE)
	var sail := _built(sim, Defs.MEETING_HOUSE)
	sim.buildings[0].add(B.Good.FOOD, 900)
	Ranks.new_day(sim)
	check_eq(Ranks.rank(sim), Ranks.Rank.CAMP, "with nowhere to sleep")
	check_eq(sim.ticked_lately, 3, "how much is ticked")
	Ranks.new_day(sim)
	check_eq(sim.ticked_lately, 3, "the same things again")
	_same_after_loading(sim)
	check(not Cards._is_of_use(sim, Cards.Card.SWINEHERD), "the second set comes to a camp")
	for settler in sim.settlers:
		settler.home = sail.id
	Ranks.new_day(sim)
	check_eq(Ranks.rank(sim), Ranks.Rank.SETTLEMENT, "with everything")
	check(Cards._is_of_use(sim, Cards.Card.SWINEHERD) and not War.has_begun(sim), "what it opens")
	sim.buildings.erase(sail)
	Ranks.new_day(sim)
	check_eq(Ranks.rank(sim), Ranks.Rank.SETTLEMENT, "with no church")
	_same_after_loading(sim)


## Ships go by whether there is anything new, and there is no end to the term.
func test_ranks_and_london() -> void:
	var sim := _survival()
	var weighed := func() -> Array: return Standing.weigh(sim).map(func(each: Array) -> int: return each[0])
	check(weighed.call().has(Standing.Matter.NO_PROGRESS) and not weighed.call().has(Standing.Matter.ORDERS_MISSED), "what they weigh with nothing done")
	var idle := Supply.small_cargo(sim)
	sim.ticked_lately = 1
	check(weighed.call().has(Standing.Matter.PROGRESS), "what they weigh with something done")
	var busy := Supply.small_cargo(sim)
	check(busy["food"] > idle["food"], "they send no more for it")
	sim.apply_command({"type": "dev_rank"})
	sim.apply_command({"type": "dev_rank"})
	check_eq(Supply.small_cargo(sim)["people"], busy["people"] * 2, "how many come to a town")
	check(War.has_begun(sim), "nobody there thinks of a palisade")
	sim.tick_count = B.TERM_DAYS * B.TICKS_PER_DAY
	Standing.new_day(sim)
	check_eq(sim.ending, Standing.Ending.PLAYING, "after three years")


## The last takes people, homesteads, a year of plenty and a wall. It is an ending, and the colony goes on.
func test_ranks_charter() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_rank"})
	sim.apply_command({"type": "dev_rank"})
	sim.tick_count = 500 * B.TICKS_PER_DAY
	check_eq(Ranks.progress(sim, Ranks.Goal.NOBODY_STARVED).x, 500, "days since anyone starved")
	sim.dead.append({"name": "Tom", "day": 300, "of": "hunger"})
	sim.dead.append({"name": "Ned", "day": 400, "of": "sickness"})
	check(not Ranks.is_met(sim, Ranks.Goal.NOBODY_STARVED), "a year since day 300")
	check_eq(Ranks.progress(sim, Ranks.Goal.NOBODY_STARVED).x, 200, "days since day 300")
	for goal in Ranks.goals(sim):
		check(Widgets.goal_text(sim, goal) != "", "nothing said of it")
	sim.apply_command({"type": "dev_rank"})
	check_eq(sim.ending, Standing.Ending.CHARTERED, "how it ends")
	check(Ranks.goals(sim).is_empty() and sim.apply_command({"type": "dev_rank"}) != "", "there is more to come")
	sim.reputation = 0
	Ranks.new_day(sim)
	Standing.judge(sim)
	check_eq(sim.ending, Standing.Ending.CHARTERED, "after a bad letter")
	_same_after_loading(sim)


## A wall counts once men guard all of it, for what is behind it. Having no neighbors left doesn't.
func test_ranks_walled() -> void:
	var sim := _survival()
	sim.war.attacks = 1
	var store := _built(sim, Defs.STOREHOUSE)
	store.cell = Tasks.gathering_cell(sim)
	_built(sim, Defs.LUMBER_CAMP, 40)
	check_eq(Ranks.unprotected(sim), [store] as Array[Building], "with no wall")
	var town := sim.war.town
	sim.war.town = WarState.Town.GONE
	check(Town.is_gone(sim), "they are still here")
	check_eq(Ranks.unprotected(sim), [store] as Array[Building], "with nobody left to come")
	sim.war.town = town
	sim.buildings.erase(store)
	var made := Rings.round_the_camp(sim)
	check_eq(sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": [] as Array[int]}), "", "a wall")
	Palisade.finish_now(sim, Palisade.standing(sim)[0])
	sim.buildings.append(store)
	check_eq(Ranks.unprotected(sim), [store] as Array[Building], "with nobody at the bulwarks")
	var men := sim.settlers.filter(Militia.can_fight)
	for bulwark in Militia.on_walls(sim):
		for i in W.MEN_TO_COVER:
			men.pop_back().site = bulwark.id
	var bare := Palisade.bare(sim)
	check(bare.is_empty(), "%d cells that could be climbed, with %d bulwarks" % [bare.size(), Militia.on_walls(sim).size()])
	check(Ranks.unprotected(sim).is_empty(), "with men at all of them")
	var far := _built(sim, Defs.BUNKHOUSE, 45)
	check_eq(Ranks.unprotected(sim), [far] as Array[Building], "one far outside")
