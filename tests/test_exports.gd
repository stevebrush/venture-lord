extends "res://tests/test_homesteads.gd"
## Tar for the ships from England, where people choose their own work.

const Carts := preload("res://scripts/sim/carts.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Reach := preload("res://scripts/sim/reach.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Ship := preload("res://scripts/sim/ship.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_tar_")


func _stand(sim: Colony, kind: String, from := 10) -> Building:
	var made := Construction.add_building(sim, kind, _room(sim, kind, from), 0)
	made.delivered = int(made.def()["timber"])
	Construction.finish(sim, made)
	return made


## A kiln in the middle of a town, with stumps round it.
func _kiln(sim: Colony, stumps: int) -> Building:
	sim.buildings[0].add(B.Good.FOOD, 400)
	_stand(sim, Defs.BUNKHOUSE, 6)
	_stand(sim, Defs.COOK_FIRE, 6)
	var kiln := _stand(sim, Defs.TAR_KILN, 8)
	sim.map.stumps.clear()
	var from := Tasks.gathering_cell(sim)
	for cell in Reach.cells(kiln.rect(), 14.0):
		if sim.map.stumps.size() < stumps and WorldMap.distance(cell, kiln.cell) > 4.0 and sim.map.is_walkable(cell) and not sim.map.trees.has(cell) and sim.building_at(cell) == null and sim.map.reachable(from, cell):
			sim.map.stumps[cell] = true
	return kiln


## Those who choose it dig up the stumps and burn them, and stop when there are none, or enough tar for two ships.
func test_tar_burning() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	var kiln := _kiln(sim, 12)
	check(JobRating.is_rated(kiln) and not JobRating.is_service(kiln), "it is no work site")
	check_eq(Nuisance.of(sim, Defs.TAR_KILN), Nuisance.Kind.SMOKE, "what it does to others")
	check_eq(Exports.stumps_near(sim, kiln).size(), 12, "stumps in reach")
	check(not Exports.lacks_stumps(sim, kiln), "there is nothing to burn")
	var gaps := Exports.stumps_near(sim, kiln).map(func(cell: Vector2i) -> float: return sim.map.walks(kiln.rect(), Exports.REACH)[cell])
	var sorted := gaps.duplicate()
	sorted.sort()
	check_eq(gaps, sorted, "the closest to the kiln first")
	_run(sim, 12)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")
	print("tar after 12 days: ", sim.tar, ", stumps left ", sim.map.stumps.size())
	_run(sim, 23)
	print("tar after 35 days: ", sim.tar, ", stumps left ", sim.map.stumps.size())
	check_eq(sim.tar, 12 * Exports.GIVES, "what 12 stumps make")
	check(Exports.lacks_stumps(sim, kiln) and not Choosing.is_needed(sim, kiln), "they wait for more stumps")
	kiln.add(B.Good.STUMP, 1)
	check(Choosing.is_needed(sim, kiln), "nobody burns the last")
	sim.tar = Exports.ENOUGH
	check(not Choosing.is_needed(sim, kiln), "they go on for ever")
	sim.apply_command({"type": "dismantle", "id": kiln.id})
	_run_until(sim, func() -> bool: return sim.building_by_id(kiln.id) == null, 40)
	check(sim.building_by_id(kiln.id) == null, "it can't be taken down with stumps in it")


## Its people can have carts, as those of a lumber camp can, and bring in several stumps at a time.
func test_tar_carts() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	var kiln := _kiln(sim, 30)
	check(not Carts.may_build(sim, kiln), "carts with no wheelwright")
	kiln.carted = true
	var most := 0
	for i in 15 * B.TICKS_PER_DAY:
		sim.tick()
		for settler in sim.settlers:
			if settler.site == kiln.id and settler.carrying == B.Good.STUMP:
				most = maxi(most, settler.load)
	check(most > 1 and most <= Carts.HOLDS, "the most in a cart: %d" % most)
	print("with carts, tar after 15 days: ", sim.tar, ", most in a cart ", most)


## A ship takes one full cargo and no less, and pays with what the player asks for.
func test_tar_cargo() -> void:
	var sim := _survival()
	sim.tar = Exports.CARGO - 1
	Exports.take_aboard(sim)
	check(sim.owed == 0 and sim.tar == Exports.CARGO - 1, "she took less than a cargo")
	check(sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.COPPER}) != "", "she pays for nothing")
	sim.tar = Exports.CARGO * 2 + 3
	Exports.take_aboard(sim)
	check_eq([sim.owed, sim.cargoes, sim.tar], [1, 1, Exports.CARGO + 3], "what one ship takes")
	var had := sim.copper
	check_eq(sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.COPPER}), "", "being paid in copper")
	check_eq(sim.copper, had + Exports.PAYS[Exports.Pay.COPPER], "copper")
	check(sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.COPPER}) != "", "she pays twice")
	sim.owed = 2
	var people := sim.settlers.size()
	sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.PEOPLE})
	check_eq(sim.settlers.size(), people + Exports.PAYS[Exports.Pay.PEOPLE], "people")
	var food := sim.buildings[0].amount(B.Good.FOOD)
	sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.FOOD})
	check_eq(sim.buildings[0].amount(B.Good.FOOD), food + Exports.PAYS[Exports.Pay.FOOD], "food")


## Or two of those who offer to stay may.
func test_tar_choice() -> void:
	var sim := _survival()
	Cards.deal(sim, false)
	var offered := sim.hand.size()
	sim.owed = 1
	check_eq(sim.apply_command({"type": "choose_pay", "pay": Exports.Pay.CHOICE}), "", "asking for another")
	sim.apply_command({"type": "choose_card", "place": 0})
	check_eq(sim.hand.size(), offered - 1, "who is left to choose from")
	sim.apply_command({"type": "choose_card", "place": 0})
	check(sim.hand.is_empty() and sim.choices == 0, "a third may stay")


func test_tar_charter() -> void:
	var sim := _survival()
	sim.ranked_on = [1, 2]
	check(Ranks.goals(sim).has(Ranks.Goal.CARGOES), "a charter takes no exports")
	sim.cargoes = 2
	check(not Ranks.is_met(sim, Ranks.Goal.CARGOES), "two cargoes")
	sim.cargoes = 3
	check(Ranks.is_met(sim, Ranks.Goal.CARGOES), "three cargoes")
