extends "res://tests/test_colony.gd"
## Families, the houses they live in, and the corn they keep there.

const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Health := preload("res://scripts/sim/health.gd")
const Households := preload("res://scripts/sim/households.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Water := preload("res://scripts/sim/water.gd")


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
	var house := _family(sim, 0, 200)
	sim.apply_command({"type": "set_rations", "ration": B.Ration.SHORT})
	_run(sim, 6)
	check_eq(house.food(), 0, "barrels in the loft on short rations")
	sim.apply_command({"type": "set_rations", "ration": B.Ration.FULL})
	sim.buildings[0].stock.erase(B.Good.FOOD)
	sim.buildings[0].add(B.Good.FOOD, 30)
	_run(sim, 3)
	check_eq(house.food(), 0, "barrels in the loft with little in the stores")
	sim.buildings[0].add(B.Good.FOOD, 400)
	sim.buildings[0].add(B.Good.CORN, 40)
	var had := sim.total_food()
	_run(sim, 12)
	check(house.food() >= B.LOFT - 2 and house.food() <= B.LOFT, "%d barrels in the loft with plenty" % house.food())
	check(house.amount(B.Good.CORN) >= 9, "%d of them corn" % house.amount(B.Good.CORN))
	check(sim.total_food() <= had - house.food(), "the governor still counts what is in the loft")
	check_eq(Households.in_lofts(sim), house.food(), "barrels in lofts")


## Nobody else gets any, and it goes further than eaten cold.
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


## The first place for a building at least this far inland, along the land from the landing place.
func _far_out(sim: Colony, kind: String, far: int) -> Building:
	return _place(sim, sim.map.landing + sim.map.inland() * far, kind)


## A lumber camp far from the landing place, with five people at it, and nothing to do there.
func _far_camp(sim: Colony, far := 26) -> Building:
	var camp := _far_out(sim, Defs.LUMBER_CAMP, far)
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	_staff(sim, camp, 5)
	return camp


func _house_by(sim: Colony, near: Building) -> Building:
	var house := _place(sim, near.cell + sim.map.leftward() * 4, Defs.HOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	check(Kitchens.middle(house.rect()).distance_to(Kitchens.middle(near.rect())) <= B.EATS_WITHIN, "the house went up too far off")
	return house


func _living(sim: Colony, house: Building) -> Array:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id)


func test_households_live_near_their_work() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_reveal"})
	var town := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	check_eq(_living(sim, town).size(), 6, "lodgers in town")
	var camp := _far_camp(sim)
	var house := _house_by(sim, camp)
	Housing.house_people(sim)
	var crew := sim.workers_at(camp.id)
	check(crew.size() == 5 and crew.all(func(id: int) -> bool: return sim.settler_by_id(id).home == house.id), "the lumberjacks don't live by their camp")
	check_eq(Housing.workers_near(sim, house), 5, "people with work near the house")

	# Someone idle has the last bed, and makes way for a family that works there.
	check_eq(_living(sim, house).size(), 6, "people in it")
	sim.apply_command({"type": "dev_families", "count": 1})
	var wife := _women(sim)[0]
	Housing.house_people(sim)
	check(wife.home == town.id and sim.settler_by_id(wife.spouse).home == town.id, "a family with no work there took a lumberjack's bed")
	var other := _far_camp(sim, 32)
	sim.apply_command({"type": "send_workers", "id": other.id, "workers": [wife.id, wife.spouse] as Array[int]})
	var second := _house_by(sim, other)
	Housing.house_people(sim)
	check(wife.home in [house.id, second.id] and sim.settler_by_id(wife.spouse).home == wife.home, "a family doesn't follow its work")

	# Families with no work there make way for a crew that has.
	for settler in sim.settlers:
		settler.home = 0
	sim.apply_command({"type": "dev_families", "count": 5})
	for idle in _women(sim).filter(func(each: Settler) -> bool: return each.site == 0).slice(0, 3):
		idle.home = house.id
		sim.settler_by_id(idle.spouse).home = house.id
	Housing.house_people(sim)
	check(crew.all(func(id: int) -> bool: return sim.settler_by_id(id).home == house.id), "idle families keep a crew out of the house by its work")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.spouse < 0 or sim.settler_by_id(each.spouse).home == each.home), "a couple was parted")
	for each: Building in [town, house, second]:
		check(_living(sim, each).size() <= 6, "%d people in one house" % _living(sim, each).size())

	# It settles down.
	var before := sim.settlers.map(func(each: Settler) -> int: return each.home)
	for i in 3:
		Housing.house_people(sim)
	check_eq(sim.settlers.map(func(each: Settler) -> int: return each.home), before, "homes, three days later")


## With cooks close by they eat there, and without any, at home.
func test_households_eat_where_it_is_close() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_reveal"})
	sim.buildings[0].add(B.Good.FOOD, 500)
	var camp := _far_camp(sim)
	var house := _house_by(sim, camp)
	Housing.house_people(sim)
	house.add(B.Good.CORN, B.LOFT)
	check_eq(Households.eating_at(sim, house), _living(sim, house).size(), "people who eat at home")
	var worker: Settler = sim.settler_by_id(sim.workers_at(camp.id)[0])
	worker.pos = Vector2(house.cell + Vector2i(0, 2))
	worker.burned = B.EAT_AFTER
	check(Food.go_to_eat(sim, worker) and worker.to_id == house.id, "a lumberjack doesn't go home to eat")
	house.opened = 0
	var barrels := house.food()
	Food._open_barrels(sim, house, 1)
	check_eq([house.food(), house.opened], [barrels - 1, B.HOME_BARREL], "a barrel at home")

	var fire := _place(sim, camp.cell - sim.map.leftward() * 4, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	_staff(sim, fire, 2)
	fire.cooked = 20 * B.MEAL
	check_eq(Households.eating_at(sim, house), 0, "people who eat at home with a cook fire near")
	worker.clear_task()
	check(Food.go_to_eat(sim, worker) and worker.to_id == fire.id, "a lumberjack passes by a cook fire")
	sim.apply_command({"type": "set_rations", "ration": B.Ration.SHORT})
	worker.clear_task()
	check(Food.go_to_eat(sim, worker) and worker.to_id == house.id, "a lumberjack doesn't go home on short rations")


func test_households_keep_their_harvest() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_reveal"})
	sim.buildings[0].add(B.Good.SEED, 20)
	var field := _far_out(sim, Defs.FIELD, 16)
	sim.apply_command({"type": "dev_finish", "id": field.id})
	var house := _place(sim, field.cell + sim.map.leftward() * 8, Defs.HOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_staff(sim, field, 5)
	Housing.house_people(sim)
	var farmer: Settler = sim.settler_by_id(sim.workers_at(field.id)[0])
	check_eq(farmer.home, house.id, "where a farmer lives")
	field.add(B.Good.CORN, 30)
	_run(sim, 6)
	check_eq(house.amount(B.Good.CORN), B.LOFT, "corn in the loft")
	check_eq(sim.buildings[0].amount(B.Good.CORN), 18, "corn at the landing place")


func test_households_need_water() -> void:
	var sim := _hungry_colony()
	sim.apply_command({"type": "dev_reveal"})
	var camp := _far_camp(sim)
	var house := _house_by(sim, camp)
	Housing.house_people(sim)
	house.add(B.Good.CORN, B.LOFT)
	sim.buildings[0].add(B.Good.FOOD, 900)
	sim.tick_count = 75 * B.TICKS_PER_DAY  # July, when the shore is at its worst.
	var source := Water.drunk_at(sim, house)
	check(source["well"] == null and source["water"] == B.Water.UNBEARABLE, "they don't drink from the shore: %s" % source)
	check(Households.needs_a_well(sim, house), "no sign over it")
	var told := func() -> bool: return Effectiveness.of(sim, house)["reasons"].any(func(each: Dictionary) -> bool: return each["why"] == Effectiveness.Why.FOUL_WATER)
	check(told.call(), "its window says nothing of the water")
	check(Effectiveness.of_spot(sim, house).any(func(each: Dictionary) -> bool: return each["why"] == Effectiveness.Why.FOUL_WATER), "nothing is said while placing one")
	var well := _place(sim, house.cell + sim.map.leftward() * 3, Defs.WELL)
	sim.apply_command({"type": "dev_finish", "id": well.id})
	well.sweet = true
	check_eq(Water.drunk_at(sim, house)["well"], well, "where they drink")
	check(not Households.needs_a_well(sim, house) and not told.call(), "it still complains of the water")


## A woman with no other work keeps her house, one to a house, and can be sent anywhere.
func test_households_are_kept() -> void:
	var sim := _colony()
	check(Households.keepers(sim).is_empty(), "somebody keeps house with no houses")
	sim.apply_command({"type": "dev_families", "count": 3})
	check(Households.keepers(sim).is_empty(), "somebody keeps house in a tent")
	var idle := sim.idle_count()
	var house := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	var women := _women(sim).filter(func(each: Settler) -> bool: return each.home == house.id)
	check_eq(women.size(), 3, "women in the house")
	check_eq(Households.keepers(sim).size(), 1, "those who keep it")
	var keeper := Households.keeper_of(sim, house)
	check(keeper != null and keeper.is_woman and keeper.home == house.id, "nobody keeps the house")
	check_eq([sim.idle_count(), sim.free_count()], [idle - 1, idle], "the idle, and those who are free")
	check(not sim.workers_at(0).has(keeper.id), "she counts as idle")
	check(not Crews.able_to_carry(sim).has(keeper.id), "she'd be sent to carry barrels")

	# No work, no food: hers is work.
	_finished(sim, Defs.WATCH_HOUSE)
	sim.apply_command({"type": "no_work_no_food", "on": true})
	check_eq(Food.ration_for(sim, keeper), sim.ration, "what she is given")
	var other: Settler = women.filter(func(each: Settler) -> bool: return each != keeper)[0]
	check_eq(Food.ration_for(sim, other), B.Ration.STARVATION, "what the idle are given")

	house.opened = 0
	house.add(B.Good.CORN, 2)
	Food._open_barrels(sim, house, 1)
	check_eq(house.opened, B.KEPT_BARREL, "meals in a barrel at a house that is kept")

	# Sick, or sent away, she stops, and another woman there takes over.
	keeper.sick = 5
	check_eq(Households.keeper_of(sim, house) in women, true, "nobody takes over from someone sick")
	keeper.sick = 0
	for woman: Settler in women:
		woman.sick = 5
	check(Households.keeper_of(sim, house) == null, "the sick keep house")
	house.opened = 0
	Food._open_barrels(sim, house, 1)
	check_eq(house.opened, B.HOME_BARREL, "meals in a barrel at a house nobody keeps")


## She is chosen after the idle, and women after men for felling, hunting and exploring.
func test_households_keepers_go_last() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_families", "count": 2})
	var house := _finished(sim, Defs.HOUSE)
	Housing.house_people(sim)
	var keeper := Households.keeper_of(sim, house)
	var women := _women(sim).map(func(each: Settler) -> int: return each.id)
	var free := sim.free_count()
	for kind: String in [Defs.LUMBER_CAMP, Defs.COOK_FIRE]:
		var plan := Construction.plan_building(sim, kind, sim.map.landing + sim.map.inland() * 14)
		var order := Crews.candidates(sim, plan)
		check_eq(order.find(keeper.id), free - 1, "her place in the list for a %s" % kind)
	var camp := Construction.plan_building(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * 14)
	var last := Crews.candidates(sim, camp).slice(free - 2, free)
	check(last.all(func(id: int) -> bool: return women.has(id)), "women are sent to fell trees before men")
	var party := Exploring.pick(sim, free - 2)
	check(not party.any(func(id: int) -> bool: return women.has(id)), "women are sent exploring before men")
	check_eq(Exploring.pick(sim, 1000)[-1], keeper.id, "the last to go exploring")

	var fire := _place(sim, sim.map.landing + sim.map.inland() * 10, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	check_eq(sim.apply_command({"type": "send_workers", "id": fire.id, "workers": [keeper.id] as Array[int]}), "", "sending her to cook")
	check_eq(keeper.site, fire.id, "where she works")
	check(not Households.keeps_house(sim, keeper), "she still keeps house")
	sim.apply_command({"type": "free_people", "people": [keeper.id] as Array[int]})
	check(Households.keeper_of(sim, house) != null, "nobody keeps the house once she is back")


## People in a house that is kept fall sick less often.
func test_households_kept_are_healthier() -> void:
	var fell: Array[int] = []
	for is_kept: bool in [true, false]:
		var sim := _colony()
		sim.apply_command({"type": "dev_families", "count": 3})
		var house := _finished(sim, Defs.HOUSE)
		Housing.house_people(sim)
		var man: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == house.id and not each.is_woman)[0]
		if not is_kept:
			for woman in _women(sim):
				woman.refuses = true
		check_eq(Households.keeper_of(sim, house) != null, is_kept, "whether the house is kept")
		var count := 0
		for i in 6000:
			man.sick = 0
			man.tainted = B.SICKENS_AT * 3
			Health.update_health(sim, man)
			count += int(man.sick > 0)
		fell.append(count)
	var share := 100 * fell[0] / maxi(1, fell[1])
	check(fell[1] > 100, "too few fell sick to tell: %s" % [fell])
	check(absi(share - B.KEPT_SICKENS) < 15, "fell sick in a kept house, and in another: %s" % [fell])
