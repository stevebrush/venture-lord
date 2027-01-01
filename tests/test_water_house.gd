extends "res://tests/test_colony.gd"
## Clean water: looking for a spring, carrying it to the water house, and the men who wait beside the path.

const Advice := preload("res://scripts/view/advice.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Ambush := preload("res://scripts/sim/ambush.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Place := preload("res://scripts/sim/place.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Water := preload("res://scripts/sim/water.gd")
const WaterHouse := preload("res://scripts/sim/water_house.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const WarState := preload("res://scripts/sim/war_state.gd")

const Goal := Expedition.Goal
const JULY := 75  ## The river is at its worst.


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_water_")


func _jamestown(seed_value := 1) -> Colony:
	var sim := Colony.new()
	var place := Place.jamestown()
	place.fighting = true
	sim.setup(seed_value, place)
	sim.needs_off = true
	return sim


## At peace after the first attack, with people who put up with the colony, and nobody coming for a long while.
func _quiet(sim: Colony) -> void:
	sim.war.quarrel = 0
	sim.war.attacks = 1
	sim.war.is_truce = true
	sim.war.next_raid = -1
	sim.neighbors.is_met = true
	sim.neighbors.visits = 2
	sim.neighbors.regard = 100
	sim.neighbors.ticks_left = 300 * B.TICKS_PER_DAY


func _skip_to(sim: Colony, day: int) -> void:
	sim.tick_count = day * B.TICKS_PER_DAY


## Jamestown in July, with a fire, a spring that people know of and a water house beside the fire.
func _with_a_house(people := 10) -> Array:
	var sim := _jamestown()
	_quiet(sim)
	_skip_to(sim, JULY)
	sim.apply_command({"type": "dev_reveal"})
	var fire := _place(sim, sim.map.start, Defs.COOK_FIRE)
	var house := _place(sim, fire.cell, Defs.WATER_HOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	_staff(sim, house, people)
	return [sim, fire, house]


func test_water_from_a_spring_that_a_party_finds() -> void:
	var sim := _jamestown()
	check(not WaterHouse.knows_a_spring(sim), "a spring is known from the start")
	check_eq(Construction.waits_for(sim, Defs.WATER_HOUSE), Defs.Unlock.SPRING, "what a water house waits for")
	check(Exploring.offer(sim, Goal.SPRING).is_empty(), "somebody looks for one before the river is foul")
	Warnings.say(sim, Warnings.Kind.WATER, "", Goal.SPRING)
	var trip := Exploring.offer(sim, Goal.SPRING)
	check_eq([trip["people"], trip["risk"]], [B.FEW_GO, 0], "people it takes, and the danger")
	check(trip["days"] >= 16 and trip["days"] <= 26, "it takes %d days" % trip["days"])
	check_eq(sim.apply_command({"type": "explore", "goal": Goal.SPRING}), "", "sending them")
	_quiet(sim)
	for i in (int(trip["days"]) + 2) * B.TICKS_PER_DAY:
		sim.tick()
		if sim.parties.is_empty():
			break
	check(sim.parties.is_empty(), "they aren't back after %d days" % (trip["days"] + 2))
	check(WaterHouse.knows_a_spring(sim), "they found no spring")
	check(Exploring.offer(sim, Goal.SPRING).is_empty(), "another party could look for one")
	check_eq(Construction.waits_for(sim, Defs.WATER_HOUSE), Defs.Unlock.NONE, "what a water house waits for now")


func test_water_is_carried_and_drawn() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	var fire: Building = made[1]
	var house: Building = made[2]
	check(Water.water_for(sim, fire)["water"] >= B.Water.FOUL, "the river is fit to drink in July")
	check(WaterHouse.source(sim, house)["is_spring"], "they don't go to the spring")
	var way := WaterHouse.route(sim, house)
	var trip := WaterHouse.trip_days(sim, way)
	check(trip > 16.0 and trip < 24.0, "a trip takes %.1f days" % trip)
	_run(sim, ceili(trip) + 2)
	var there := house.amount(B.Good.WATER)
	check(there > 0 and there % int(B.LOAD[B.Good.WATER]) == 0, "%d barrels came" % there)
	check_eq(WaterHouse.quality(house), B.Water.SWEET, "how good it is")
	var source := Water.water_for(sim, fire)
	check_eq([source["water"], source["well"]], [B.Water.SWEET, house], "what the cooks have now")
	# They draw from it, and go back to the river when it is dry.
	_staff(sim, house, 0)
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 100})
	_lend(sim, 40)
	sim.apply_command({"type": "dev_needs", "on": true})
	_staff(sim, fire, 3)
	_run(sim, 8)
	check(house.amount(B.Good.WATER) < there, "the cooks took none of it")
	house.add(B.Good.WATER, -house.amount(B.Good.WATER))
	house.foul = 0
	check_eq(Water.water_for(sim, fire)["well"], null, "where they go when it is dry")


## There is one, where Green Spring is, and nobody can build on it or stand in it.
func test_water_has_one_spring() -> void:
	var sim := _jamestown()
	var spring := sim.map.spring
	check(spring.y < sim.map.landing.y - 70 and spring.x < sim.map.landing.x and spring.x > sim.map.town.x, "it is at %s, and not north and a little west" % spring)
	check(not sim.map.is_walkable(spring), "people walk through it")
	check(sim.map.rill.size() >= 6 and sim.map.rill[0] == spring, "its water runs nowhere")
	check(sim.map.greens.all(func(green: Vector2i) -> bool: return WorldMap.distance(green, spring) >= B.SPRING_ALONE), "a green hollow is beside it")
	sim.apply_command({"type": "dev_reveal"})
	check_eq(Construction.placement_problem(sim, Defs.WELL, spring + Vector2i.DOWN), "That would foul the spring.", "a well on it")
	for seed_value in range(1, 5):
		var other := Colony.new()
		other.setup(seed_value, Place.survival(seed_value))
		var far := WorldMap.distance(other.map.spring, other.map.landing)
		check(far >= 60.0 and WaterHouse.bank_of_spring(other) != Colony.NOWHERE, "map %d: %d cells off" % [seed_value, far])
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check(again.map.spring == spring and again.map.rill == sim.map.rill, "it isn't saved")


## Hundreds burn a tower that has no wall before it, and its men come down. A few don't.
func test_water_towers_burn() -> void:
	for size: int in [W.RAID_SIZE.y, W.FIRST_SIZE]:
		var made := _with_a_house(0)
		var sim: Colony = made[0]
		sim.war.notice(WarState.Notice.TOWER, sim.day())
		var tower := _place(sim, sim.map.start + sim.map.inland() * 5, Defs.WATCHTOWER)
		_lend(sim, 20)
		_staff(sim, tower, 4)
		sim.apply_command({"type": "dev_finish", "id": tower.id})
		check(not Approach.manned(sim).has(tower.cell), "it keeps canoes off")
		sim.ship.at = Ship.At.SEA
		check_eq(sim.apply_command({"type": "dev_raid", "size": size}), "", "a raid of %d" % size)
		var fight := sim.war.battle
		for tick in 12 * B.TICKS_PER_DAY:
			sim.tick()
			if sim.war.battle == null:
				break
		check(sim.war.battle == null, "it never ends")
		check_eq(fight.lit.has(tower.id), size >= W.TOWERS_BURN_FROM, "burning it, with %d of them" % size)
		if fight.lit.has(tower.id):
			check(fight.men.all(func(man: Battle.Man) -> bool: return man.is_hurt or man.bulwark == Battle.NOWHERE), "men stay in a burning tower")
			_run(sim, 4)
			check_eq(sim.building_by_id(tower.id), null, "the tower, days later")


## The cooks of a fire out of its reach never go there.
func test_water_reaches_only_so_far() -> void:
	var made := _with_a_house(0)
	var sim: Colony = made[0]
	var house: Building = made[2]
	sim.apply_command({"type": "dev_water"})
	check_eq(house.amount(B.Good.WATER), B.WATER_HOUSE_HOLDS, "a full one")
	var fire: Building = made[1]
	check_eq(Water.water_for(sim, fire)["well"], house, "where the cooks beside it go")
	fire.cell += sim.map.inland() * int(B.WATER_HOUSE_REACH + 4)
	check(Water.water_for(sim, fire).get("well") != house, "those far away go there too")


## A sweet well that is closer than the spring is used instead, and nobody goes far for it.
func test_water_from_a_well_that_is_closer() -> void:
	var sim := _colony()
	var house := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.WATER_HOUSE)
	var well := _place(sim, house.cell, Defs.WELL)
	sim.apply_command({"type": "dev_finish", "id": 0})
	well.sweet = true
	check_eq(WaterHouse.source(sim, house)["well"], well, "where they go")
	_staff(sim, house, 2)
	_run(sim, 4)
	check(house.amount(B.Good.WATER) >= 6, "only %d barrels in four days" % house.amount(B.Good.WATER))
	_run(sim, 40)
	check(house.amount(B.Good.WATER) <= B.WATER_HOUSE_HOLDS, "it holds more than it can")


## They live on what they take with them, and come back alive.
func test_water_carriers_eat() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	var house: Building = made[2]
	sim.apply_command({"type": "dev_needs", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 200})
	var ids := sim.workers_at(house.id)
	_run(sim, 45)
	for id in ids:
		var settler := sim.settler_by_id(id)
		if settler != null:
			check(settler.hunger < B.STARVING_AT, "%s starves on the way" % settler.name)
	check(sim.dead.filter(func(each: Dictionary) -> bool: return each["of"] == "hunger").is_empty(), "someone starved")


func test_water_saves() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	_run(sim, 24)
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 6)
	_run(again, 6)
	check(sim.to_json() == again.to_json(), "a saved game goes on differently")


func test_water_ambush_odds() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	sim.neighbors.regard = 90
	check_eq(Ambush.odds(sim), 0, "odds with people who like the colony")
	sim.neighbors.regard = 60
	var uneasy := Ambush.odds(sim)
	sim.neighbors.regard = 0
	check(uneasy > 0 and uneasy < Ambush.odds(sim), "%d percent when uneasy, and %d when they can't bear it" % [uneasy, Ambush.odds(sim)])
	check_eq(Ambush.odds(sim), W.AMBUSH_MOST, "the most in peace")
	sim.war.is_truce = false
	check(Ambush.odds(sim) == W.AMBUSH_AT_WAR or not preload("res://scripts/sim/war.gd").is_at_war(sim), "odds at war: %d" % Ambush.odds(sim))
	sim.war.is_on = false
	check_eq(Ambush.odds(sim), 0, "odds in a game with no fighting")


func test_water_carriers_are_ambushed() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	var hurt := 0
	var fights := 0
	for i in 12:
		_run(sim, 2)
		if sim.apply_command({"type": "dev_ambush"}) != "":
			continue
		fights += 1
		check(sim.war.battle.on_water, "it isn't told apart from the rest")
		var fight := sim.war.battle
		for tick in 6 * B.TICKS_PER_DAY:
			sim.tick()
			if sim.war.battle == null:
				break
		check(sim.war.battle == null, "it never ends")
		hurt += fight.hurt + fight.dead.size()
	check(fights >= 6, "only %d fights" % fights)
	check(hurt > 0, "%d ambushes hurt nobody" % fights)


## Men in a watchtower keep the path round it safe, but only while they are there.
func test_water_watchtower() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	var house: Building = made[2]
	var way := WaterHouse.route(sim, house)
	var open := Ambush.open_part(sim, way)
	check(open.size() > way.size() / 2, "only %d of %d cells are open" % [open.size(), way.size()])
	check_eq(Construction.waits_for(sim, Defs.WATCHTOWER), Defs.Unlock.RAID, "what a tower waits for after the great attack")
	sim.war.notice(WarState.Notice.TOWER, sim.day())
	check_eq(Construction.waits_for(sim, Defs.WATCHTOWER), Defs.Unlock.NONE, "what a tower waits for once a few have been shot at")
	var tower := _place(sim, open[open.size() / 2], Defs.WATCHTOWER)
	_lend(sim, 20)
	_staff(sim, tower, 4)
	sim.apply_command({"type": "dev_finish", "id": tower.id})
	check_eq(sim.workers_at(tower.id).size(), 4, "men who stay to keep watch")
	var left := Ambush.open_part(sim, way)
	check(left.size() <= open.size() - W.GUARDS_COVER, "it guards only %d cells" % (open.size() - left.size()))
	check_eq(Ambush.open_part(sim, way, null).size(), left.size(), "asked again")
	_run(sim, 10)
	check(sim.workers_at(tower.id).all(func(id: int) -> bool: return WorldMap.distance(sim.settler_by_id(id).cell(), tower.cell) <= 2.0), "they aren't at their post")
	check(not Militia.on_walls(sim).has(tower), "it counts as part of a wall")
	_send(sim, tower, [])
	check_eq(Ambush.open_part(sim, way).size(), open.size(), "open cells with nobody in it")


func test_water_verdicts() -> void:
	var made := _with_a_house(2)
	var sim: Colony = made[0]
	var fire: Building = made[1]
	var house: Building = made[2]
	while sim.settlers.size() > 90:  # Or twelve couldn't carry enough for them all.
		sim.settlers.pop_back()
	sim.apply_command({"type": "dev_needs", "on": true})
	check_eq(_staff(sim, fire, 3), "", "sending cooks")
	var why := func() -> Array: return Effectiveness.of(sim, house)["reasons"].map(func(each: Dictionary) -> int: return each["why"])
	check(why.call().has(Effectiveness.Why.TOO_LITTLE), "two are enough: %s" % [why.call()])
	check(not why.call().has(Effectiveness.Why.UNGUARDED), "the way is dangerous among friends")
	sim.neighbors.regard = 10
	check(why.call().has(Effectiveness.Why.UNGUARDED), "the way is safe")
	_staff(sim, house, 12)
	check(why.call().has(Effectiveness.Why.DRY) and not why.call().has(Effectiveness.Why.TOO_LITTLE), "nothing says that it is dry: %s" % [why.call()])
	sim.apply_command({"type": "dev_water"})
	check(not why.call().has(Effectiveness.Why.TOO_LITTLE) and not why.call().has(Effectiveness.Why.DRY), "too little in a full one")
	fire.cell += sim.map.inland() * int(B.WATER_HOUSE_REACH + 4)
	check(why.call().has(Effectiveness.Why.NO_COOKS), "it doesn't say that no cooks are near")


## Of two places with water as clean, they go to the one that is easier to get to, and never by the neighbors' town.
func test_water_isnt_fetched_by_way_of_the_town() -> void:
	var made := _with_a_house()
	var sim: Colony = made[0]
	var house: Building = made[2]
	var spring := WaterHouse.source(sim, house)
	var way := WaterHouse.route(sim, house)
	check(spring["is_spring"] and way.size() > 20, "there is no way to test with")
	sim.map.town = Vector2i(150, 5)  # Far from it.
	var toil := WaterHouse._toil(sim, house, spring)
	check(toil > way.size() * 2, "ground where they could be shot at counts for no more")
	sim.map.town = way[way.size() / 2]
	check(WaterHouse._toil(sim, house, spring) > toil + B.THROUGH_TOWN_COSTS / 2, "the way through the town is as good as any")
