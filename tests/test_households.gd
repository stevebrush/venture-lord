extends "res://tests/test_colony.gd"
## Families, the houses they live in, and the corn they keep there.

const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Households := preload("res://scripts/sim/households.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Trading := preload("res://scripts/sim/trading.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_households_")


func _women(sim: Colony) -> Array[Settler]:
	var found: Array[Settler] = []
	found.assign(sim.settlers.filter(func(each: Settler) -> bool: return each.is_woman))
	return found


## A finished house or bunkhouse, by the landing place.
func _finished(sim: Colony, kind: String) -> Building:
	var building := _place(sim, sim.map.landing + sim.map.inland() * 6, kind)
	sim.apply_command({"type": "dev_finish", "id": building.id})
	return building


## A house with a family in it, and this much in its loft and in the stores.
func _family(sim: Colony, loft: int, stores: int) -> Building:
	sim.apply_command({"type": "dev_families", "count": 1})
	var house := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	if loft > 0:
		house.add(B.Good.CORN, loft)
	sim.buildings[0].stock.erase(B.Good.FOOD)
	sim.buildings[0].add(B.Good.FOOD, stores)
	return house


func test_households_come_with_the_second_ship() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	for ship in 2:
		check(Construction.waits_for(sim, Defs.HOUSE) == Defs.Unlock.FAMILIES, "houses can be built before ship %d" % (ship + 1))
		check(_women(sim).is_empty(), "there are women before ship %d" % (ship + 1))
		for part in 12:
			if sim.ship.landings.size() > ship and not sim.ship.is_about():
				break
			sim.apply_command({"type": "dev_ship"})
			_run(sim, 0.1)
	check_eq(sim.ship.landings.size(), 2, "ships")
	check(Construction.waits_for(sim, Defs.HOUSE) == Defs.Unlock.NONE, "houses can't be built once families have come")
	check_eq(_women(sim).size(), sim.ship.landings[1]["wives"], "women, and those the ship's list has")
	check(_women(sim).size() > 0, "no women came")
	for wife in _women(sim):
		var husband := sim.settler_by_id(wife.spouse)
		check(husband != null and husband.spouse == wife.id and not husband.is_woman, "%s has no husband" % wife.name)
		check_eq(wife.name.get_slice(" ", 1), husband.name.get_slice(" ", 1), "their last names")
		check(husband.friends.has(wife.id) and wife.friends.has(husband.id), "they wouldn't miss each other")
	check(sim.news.any(func(each: Dictionary) -> bool: return each["kind"] == "unlocked" and each["by"] == Defs.Unlock.FAMILIES), "nobody was told")


## A family goes before lodgers, who make way for one, and lodgers come in from bunkhouses.
func test_households_take_families_first() -> void:
	var sim := _colony()
	var house := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	var living := func() -> int: return sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id).size()
	check_eq(living.call(), 6, "lodgers in a house with no families")
	sim.apply_command({"type": "dev_families", "count": 4})
	Housing.house_people(sim)
	check_eq(living.call(), 6, "people in it once there are families")
	var at_home := _women(sim).filter(func(each: Settler) -> bool: return each.home == house.id and sim.settler_by_id(each.spouse).home == house.id)
	check_eq(at_home.size(), 3, "families in it")
	var second := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	check(_women(sim).all(func(each: Settler) -> bool: return each.home != 0 and each.home == sim.settler_by_id(each.spouse).home), "a family has been left out or parted")
	check_eq(Housing.housed(sim), 12, "people with a home")
	check(second.done, "")


func test_households_draw_people_from_bunkhouses() -> void:
	var sim := _colony()
	for i in 4:
		_finished(sim, Defs.BUNKHOUSE)
	Housing.house_people(sim)
	check_eq(Housing.housed(sim), sim.settlers.size(), "people with a roof")
	var house := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	check_eq(sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id).size(), 6, "people who moved to the house")
	var before := sim.settlers.map(func(each: Settler) -> int: return each.home)
	Housing.house_people(sim)
	check_eq(sim.settlers.map(func(each: Settler) -> int: return each.home), before, "homes, a day later")
	for building in sim.buildings:
		var living := sim.settlers.filter(func(each: Settler) -> bool: return each.home == building.id).size()
		check(living <= int(building.def()["homes"]), "%d live in the %s" % [living, building.title()])


func test_households_fill_the_loft_in_plenty() -> void:
	var sim := _hungry_colony()
	var house := _family(sim, 0, 100)
	_run(sim, 6)
	check_eq(house.food(), 0, "barrels in the loft with little in the stores")
	sim.buildings[0].add(B.Good.FOOD, 400)
	sim.buildings[0].add(B.Good.CORN, 40)
	var had := sim.total_food()
	_run(sim, 12)
	check(house.food() >= B.LOFT - 2 and house.food() <= B.LOFT, "%d barrels in the loft with plenty" % house.food())
	check(house.amount(B.Good.CORN) >= 9, "%d of them corn" % house.amount(B.Good.CORN))
	check(sim.total_food() <= had - house.food(), "the governor still counts what is in the loft")
	check_eq(Households.in_lofts(sim), house.food(), "barrels in lofts")


## Nobody else gets any, and it goes as far as at a cook fire.
func test_households_live_off_the_loft() -> void:
	var sim := _hungry_colony()
	var house := _family(sim, B.LOFT, 0)
	sim.apply_command({"type": "dev_hunger", "days": 13})
	_run(sim, 6)
	var fed := sim.settlers.filter(func(each: Settler) -> bool: return each.hunger_state() == Settler.Hunger.FED)
	check_eq(fed.size(), 6, "people who have eaten")
	check(fed.all(func(each: Settler) -> bool: return each.home == house.id and each.ate_hot()), "someone else ate, or they ate cold")
	check(house.food() < B.LOFT and house.food() >= B.LOFT - 4, "%d barrels left" % house.food())


## They eat at the common table while there is enough, and at their own when rations are cut.
func test_households_ignore_short_rations() -> void:
	var sim := _hungry_colony()
	var house := _family(sim, B.LOFT, 300)
	var wife := _women(sim)[0]
	check(not Households.lives_off_loft(sim, wife), "they live off the loft in plenty")
	sim.apply_command({"type": "set_rations", "ration": B.Ration.SHORT})
	check(Households.lives_off_loft(sim, wife), "they don't live off the loft on short rations")
	check(not Morale.complaints(sim, wife).has(B.Complaint.SHORT_RATIONS), "they complain of rations they don't live on")
	house.stock.clear()
	check(Morale.complaints(sim, wife).has(B.Complaint.SHORT_RATIONS), "they don't complain once the loft is empty")


func test_households_keep_what_they_have() -> void:
	var sim := _colony()
	var house := _family(sim, B.LOFT, 0)
	check_eq([house.is_food_store(), sim.total_food()], [false, 0], "whether the loft counts as a store")
	Rats.come_ashore(sim)
	sim.needs_off = false
	for i in 90:
		Rats.new_day(sim)
	check_eq([house.rats, house.food()], [0, B.LOFT], "rats and barrels in the loft")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "a saved game with a family")
	check_eq(sim.apply_command({"type": "dismantle", "id": house.id}), "", "taking the house down")
	check_eq(sim.total_on_ground(B.Good.CORN), B.LOFT, "barrels left where it stood")


func test_households_bunks_near_rats() -> void:
	var sim := _colony()
	var store := _finished_storehouse(sim, sim.map.landing + sim.map.inland() * 14)
	store.add(B.Good.FOOD, 200)
	var bunkhouse := _place(sim, store.cell, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
	Housing.house_people(sim)
	var sleeper: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == bunkhouse.id)[0]
	for count: int in [0, B.RATS_BOTHER]:
		store.rats = count
		check_eq(Morale.complaints(sim, sleeper).has(B.Complaint.RATS), count > 0, "whether they complain of %d rats" % count)
		var reasons: Array = Effectiveness.of(sim, bunkhouse)["reasons"]
		check_eq(reasons.any(func(each: Dictionary) -> bool: return each["why"] == Effectiveness.Why.RATS), count > 0, "whether the bunkhouse's window says so")
	check(sleeper.home == bunkhouse.id, "")
