extends "res://tests/test_colony.gd"
## Buildings that wear out, and the carpenters who mend them, where people choose their own work.

const Choosing := preload("res://scripts/sim/choosing.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Rings := preload("res://tools/rings.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_repairs_")


## A workshop with four carpenters and plenty of lumber, near the landing place, and a storehouse by it.
func _shop(sim: Colony) -> Array[Building]:
	sim.unlock_all = true
	sim.picks_work = true
	sim.needs_off = false
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 400})
	var found: Array[Building] = []
	for kind: String in [Defs.WORKSHOP, Defs.STOREHOUSE]:
		found.append(_place(sim, sim.map.landing + sim.map.inland() * (5 + found.size() * 6), kind))
	_place(sim, found[0].cell + sim.map.leftward() * 6, Defs.COOK_FIRE)  # Or nobody would work there.
	sim.apply_command({"type": "dev_finish", "id": 0})
	_fill(sim, found[0])
	return found


func _fill(sim: Colony, shop: Building) -> void:
	shop.closed = false
	for settler in sim.settlers:
		if sim.workers_at(shop.id).size() < 4 and settler.site == 0:
			settler.site = shop.id
			sim.revision += 1


## With nobody in it.
func _empty(sim: Colony, shop: Building) -> void:
	shop.closed = true
	Crews.release(sim, shop)
	sim.revision += 1


func test_repairs_wear_and_inspect() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var store := made[1]
	_empty(sim, made[0])
	_run(sim, 10)
	check(store.wear >= 10 * Repairs.WEARS[Defs.STOREHOUSE] - 5, "ten days wore it only %d" % store.wear)
	check_eq(sim.buildings[0].wear, 0, "how worn the landing place is")
	check(not Repairs.is_seen_to(sim), "an empty workshop sees to it")
	store.wear = 500
	check_eq(Repairs.reliability(store), 50, "its reliability")
	check(Repairs.risk(store) * 3 < Repairs.RISK and Repairs.risk(store) > 0, "the risk half way")
	_fill(sim, made[0])
	check(Repairs.is_seen_to(sim), "nobody sees to it")
	_run_until(sim, func() -> bool: return store.wear < 80, 30)
	check(store.wear < 80, "nobody inspected it: %d" % store.wear)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 2)
	_run(loaded, 2)
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")


## A camp can have no workshop, so nothing breaks down there, nor in the first weeks of a settlement.
func test_repairs_not_in_a_camp() -> void:
	var sim := _colony()
	var store := _shop(sim)[1]
	sim.unlock_all = false
	store.broken = true
	store.wear = 400
	Repairs.new_day(sim)
	check(not store.broken and store.wear == 0, "one from an older game stays broken")
	sim.tick_count = 90 * B.TICKS_PER_DAY
	Repairs.new_day(sim)
	check_eq(store.wear, 0, "how worn it is in a camp")
	sim.ranked_on = [90]
	check_eq(Repairs._at_risk_for(sim, store), 0, "how long it has been at risk")
	Repairs.new_day(sim)
	check(store.wear > 0, "nothing wears out in a settlement")


## Fixing always costs the same. Age only lowers what an inspection can bring it back to.
func test_repairs_age() -> void:
	var sim := _colony()
	var store := _shop(sim)[1]
	store.wear = 300
	var lumber := Repairs.lumber_to_mend(store)
	check_eq([Repairs.age(sim, store), Repairs.best(sim, store)], [0, 100], "a new one")
	sim.apply_command({"type": "dev_age", "days": Repairs.OLD_AFTER * 2})
	store.wear = 900
	check_eq(Repairs.lumber_to_mend(store), lumber, "lumber for an old one that was let go")
	check_eq(Repairs.stays(sim, store), Repairs.MOST_STAYS, "what no carpenter can put right")
	Repairs._look_after(sim, store)
	check_eq(Repairs.reliability(store), Repairs.best(sim, store), "after an inspection")
	check(Repairs.may_renew(sim, store) and Repairs.risk(store) > 0, "an old one is as good as new")


## The player says how often, for each building.
func test_repairs_every() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var store := made[1]
	_empty(sim, made[0])
	check(sim.apply_command({"type": "inspect_every", "id": store.id, "days": 7}) != "", "any number of days will do")
	check_eq(sim.apply_command({"type": "inspect_every", "id": store.id, "days": 40}), "", "seldom")
	store.built_on = sim.day() - 26
	check(not Repairs.needs_work(sim, store), "it is seen to too soon")
	check_eq(sim.apply_command({"type": "inspect_every", "id": store.id, "days": 20}), "", "more often")
	check_eq([Repairs.overdue(sim, store), Repairs.behind(sim)], [6, 1], "one that is late")
	check_eq(sim.apply_command({"type": "inspect_every", "id": store.id, "days": Repairs.NEVER}), "", "never")
	check(not Repairs.needs_work(sim, store) and Repairs.behind(sim) == 0, "it is seen to all the same")
	sim.apply_command({"type": "mend_first", "id": store.id, "on": true})
	check(Repairs.needs_work(sim, store), "nobody can be sent")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.building_by_id(store.id).inspect_every, Repairs.NEVER, "after loading")


## The days it stood broken, and the lumber it took, are counted until it is built anew.
func test_repairs_down_time() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var store := made[1]
	_empty(sim, made[0])
	store.built_on = sim.day() - 200
	Repairs.break_down(sim, store)
	_run(sim, 9)
	check(Repairs.down_time(sim, store) in [9, 10], "down-time: %d" % Repairs.down_time(sim, store))
	_fill(sim, made[0])
	_run_until(sim, func() -> bool: return not store.broken, 20)
	check_eq([store.breakdowns, Repairs.lumber_used(store)], [1, Repairs.lumber_to_mend(store)], "what it took")
	var down := store.down_days.size()
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.building_by_id(store.id).down_days, store.down_days, "after loading")
	sim.tick_count += 60 * B.TICKS_PER_DAY
	Repairs.new_day(sim)
	check(store.down_days.size() >= down, "it is forgotten too soon")
	Repairs.as_new(sim, store)
	check_eq([store.breakdowns, Repairs.lumber_used(store), Repairs.down_time(sim, store)], [0, 0, 0], "once it is new")


## They break down by chance, and seldom if somebody looks them over.
func test_repairs_chance() -> void:
	var risks: Dictionary[bool, int] = {}
	var broke := 0
	for world in 4:  # Two of each, as one alone goes without a breakdown once in a hundred times.
		var is_open := world % 2 == 0
		risks[is_open] = risks.get(is_open, 0)
		var sim := _colony(2 + world)
		var shop := _shop(sim)[0]
		if not is_open:
			_empty(sim, shop)
		for i in 6:
			_place(sim, sim.map.landing + sim.map.inland() * 6 + Vector2i(sim.map.leftward()) * (i * 3 - 7), Defs.COOK_FIRE)
		sim.apply_command({"type": "dev_finish", "id": 0})
		for day in 100:
			sim.news.clear()
			for each in sim.buildings:
				each.broken = false
				risks[is_open] += Repairs.risk(each)
			_run(sim, 1)
			broke += sim.news.filter(func(item: Dictionary) -> bool: return item["kind"] == "broke").size() if not is_open else 0
	check(broke > 0, "nothing ever breaks down")
	check(risks[true] * 5 <= risks[false], "the risk with carpenters and without: %s" % risks)


func test_repairs_order() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var shop := made[0]
	var store := made[1]
	var fire := _place(sim, shop.cell + Vector2i(sim.map.leftward()) * 5, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	fire.built_on = sim.day() - 90
	store.built_on = sim.day() - 30
	check_eq(Repairs._in_order(sim, sim.settler_by_id(sim.workers_at(shop.id)[0]))[0], fire, "what is inspected first")
	sim.apply_command({"type": "mend_first", "id": store.id, "on": true})
	check_eq(Repairs._in_order(sim, sim.settler_by_id(sim.workers_at(shop.id)[0]))[0], store, "what the player wants first")


func test_repairs_rebuild() -> void:
	var sim := _colony()
	var store := _shop(sim)[1]
	check(sim.apply_command({"type": "renew", "id": store.id, "on": true}) != "", "a new one can be rebuilt")
	store.built_on = sim.day() - 700
	check_eq(sim.apply_command({"type": "renew", "id": store.id, "on": true}), "", "rebuilding an old one")
	_run_until(sim, func() -> bool: return not store.renewing, 60)
	check(not store.renewing and Repairs.age(sim, store) < 5, "it is still old: %d" % Repairs.age(sim, store))


## Anyone will build again what has broken down, with no workshop, and what brings in food before anything else.
func test_repairs_rebuild_without_carpenters() -> void:
	var sim := _colony()
	sim.unlock_all = true
	sim.picks_work = true
	sim.needs_off = false
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 400})
	var made := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.HUT)
	sim.apply_command({"type": "dev_finish", "id": 0})
	made.wear = 700
	Repairs.break_down(sim, made)
	var lumber := Construction.lumber_in_hand(sim)
	check_eq(sim.apply_command({"type": "renew", "id": made.id, "on": true}), "", "rebuilding a broken one")
	check_eq(lumber - Construction.lumber_in_hand(sim), Repairs.lumber_to_renew(made), "the lumber for it")
	_run_until(sim, func() -> bool: return not made.renewing, 40)
	check(not made.renewing and not made.broken and made.wear < 100, "nobody rebuilt it")


func test_repairs_a_wall() -> void:
	var sim := _colony()
	var shop := _shop(sim)[0]
	var along := Vector2i(sim.map.leftward())
	var none: Array[Vector2i] = []
	var nobody: Array[int] = []
	sim.war.is_on = true
	var why := ""
	for off: int in [5, -5, 7, -7, 9, -9]:  # Wherever there is room for one.
		var from := shop.cell + sim.map.inland() * off
		var corners: Array[Vector2i] = [from - along * 4, from + along * 4]
		Rings.clear(sim, Palisade.plan(sim, corners))
		why = Palisade.raise(sim, corners, none, none, nobody)
		if why == "":
			break
	if why != "":
		check(false, "no wall: %s" % why)
		return
	sim.apply_command({"type": "dev_finish", "id": 0})
	var wall: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.PALISADE)[0]
	check(wall.done and Repairs.wears(wall), "the wall isn't one to mend")
	wall.wear = 600
	Repairs.break_down(sim, wall)
	check(wall.broken and not wall.is_shut() and Repairs.works(wall) < 100, "what a broken wall is good for")
	_run_until(sim, func() -> bool: return not wall.broken, 40)
	check(not wall.broken and wall.wear < 100, "nobody fixed the wall: %d" % wall.wear)


func test_repairs_only_in_survival() -> void:
	var sim := _colony()
	var made := _shop(sim)
	sim.picks_work = false
	_run(sim, 3)
	check_eq(made[1].wear, 0, "how worn it is where people don't choose their work")


func test_repairs_ruin() -> void:
	var sim := _colony()
	var shop := _shop(sim)[0]
	var bunkhouse := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.BUNKHOUSE)
	var store: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.STOREHOUSE)[0]
	sim.apply_command({"type": "dev_finish", "id": 0})
	_run(sim, 2)
	check(sim.settlers.any(func(each: Settler) -> bool: return each.home == bunkhouse.id), "nobody lives in the bunkhouse")
	store.add(B.Good.FOOD, 20)
	var food := sim.total_stored(B.Good.FOOD)
	var lumber := sim.total_stored(B.Good.TIMBER)
	for building: Building in [store, bunkhouse, shop]:
		Repairs.fall_in(sim, building)
		check(building.is_ruin() and not building.done, "a %s still works when worn out" % building.kind)
		check(sim.workers_at(building.id).is_empty(), "people work in a ruin")
	check_eq(Housing.homes(sim), 0, "beds in a ruin")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.home == 0), "people live in a ruin")
	check_eq(sim.total_stored(B.Good.FOOD), food, "food after the storehouse fell in")
	check(sim.total_stored(B.Good.TIMBER) >= lumber, "lumber was lost with the workshop")
	check(Food.place_rate(sim, store) >= B.SPOIL_OPEN, "food keeps in a ruin")
	check_eq(Choosing.limit(sim, bunkhouse), 0, "work in an empty ruin")
	check(Repairs.neglected(sim).has(bunkhouse), "nobody asks for it to be rebuilt")
	check_eq(Dismantling.lumber_back(bunkhouse), 0, "lumber to be had from a ruin")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 3)
	_run(loaded, 3)
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")
	check(bunkhouse.is_ruin(), "it was mended by itself")
	check_eq(sim.apply_command({"type": "renew", "id": store.id, "on": true}), "", "rebuilding a storehouse")
	check(store.is_ruin() or not store.holds_anything(), "it was begun with food still inside")
	_run_until(sim, func() -> bool: return not store.is_ruin(), 30)
	check(not store.is_ruin(), "nobody emptied the ruin")
	sim.apply_command({"type": "cancel_building", "id": store.id})
	check(sim.apply_command({"type": "cancel_building", "id": bunkhouse.id}) != "", "a ruin was cancelled")
	# With no workshop left either.
	check_eq(sim.apply_command({"type": "renew", "id": bunkhouse.id, "on": true}), "", "rebuilding a ruin")
	_run_until(sim, func() -> bool: return bunkhouse.done, 60)
	check(bunkhouse.done and bunkhouse.wear < 100 and Repairs.age(sim, bunkhouse) < 5, "it wasn't rebuilt")
	check_eq(sim.apply_command({"type": "dismantle", "id": shop.id}), "", "clearing a ruin away")
	_run_until(sim, func() -> bool: return not sim.buildings.has(shop), 40)
	check(not sim.buildings.has(shop), "the ruin is still there")


func test_repairs_no_hooks() -> void:
	var place := Place.survival(3)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(3, place)
	for tool: B.Good in [B.Good.HOOKS, B.Good.MUSKET]:
		check_eq(sim.total_stored(tool), 0, "tools nobody uses")


## One that has broken down is shut, and does nothing for anyone until carpenters have fixed it. People go on living in a home.
func test_repairs_break_down() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var shop := made[0]
	var store := made[1]
	var home := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	_run(sim, 1)
	_empty(sim, shop)
	store.add(B.Good.FOOD, 20)
	for building in [home, store, shop]:
		building.wear = 300
		Repairs.break_down(sim, building)
	check(home.broken and store.broken and not shop.broken, "what has broken down")
	check(store.is_shut() and not home.is_shut() and Housing.homes(sim) > 0, "what is shut")
	check(sim.settlers.any(func(each: Settler) -> bool: return each.home == home.id), "everyone was turned out")
	check(store.is_food_store() and store.food() >= 20 and store.room() == 0, "what a shut store keeps")
	check(Food.place_rate(sim, store) >= B.SPOIL_OPEN, "food keeps there as well as ever")
	_run(sim, 2)
	check(home.broken and Repairs.neglected(sim).has(home), "it opened by itself, or nobody asks for it")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")
	_fill(sim, shop)
	check(not Repairs.neglected(sim).has(home), "the player is asked for what carpenters will see to")
	var began := sim.day()
	_run_until(sim, func() -> bool: return not home.broken and not store.broken, 40)
	check(not home.broken and not store.broken and sim.day() - began <= 15, "it took %d days to fix them" % (sim.day() - began))
	check(home.wear < 60, "fixing it left it as it was")


## The lumber goes straight from the stores to what they fix, never by way of the workshop, and no more of it than it takes.
func test_repairs_lumber_goes_straight_there() -> void:
	var sim := _colony()
	var made := _shop(sim)
	_run(sim, 1)
	var store := made[1]
	Repairs.break_down(sim, store)
	var brought := 0
	for i in 20 * B.TICKS_PER_DAY:
		var was := store.to_fix
		sim.tick()
		brought += maxi(0, store.to_fix - was) / 100
		check_eq(made[0].amount(B.Good.TIMBER), 0, "lumber at the workshop")
		if not store.broken:
			break
	check(not store.broken, "nobody fixed it")
	check_eq([brought, store.to_fix], [Repairs.lumber_to_mend(store), 0], "loads brought, and left over")


## Nobody comes to fix it, and it falls in.
func test_repairs_left_broken() -> void:
	var sim := _colony()
	var made := _shop(sim)
	_empty(sim, made[0])
	Repairs.break_down(sim, made[1])
	_run(sim, Repairs.RUIN_AFTER - 2)
	check(made[1].broken and not made[1].is_ruin(), "it fell in too soon")
	_run(sim, 4)
	check(made[1].is_ruin(), "it never falls in")


## A cook fire becomes a kitchen where it stands, if there is a well by it.
func test_repairs_kitchen() -> void:
	var sim := _colony()
	_shop(sim)
	var fire := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.buildings[0].add(B.Good.TIMBER, 80)
	check(sim.apply_command({"type": "upgrade", "id": fire.id, "on": true}) != "", "a kitchen with no well")
	check(Construction.waits_for(sim, Defs.KITCHEN) == Defs.Unlock.LATER and Construction.waits_for(sim, Defs.WATER_HOUSE) == Defs.Unlock.LATER, "they can be built there")
	var well: Building
	for cell in WorldMap.cells_in(fire.rect().grow(8)):
		if Construction.placement_problem(sim, Defs.WELL, cell) == "":
			well = _place(sim, cell, Defs.WELL)
			sim.apply_command({"type": "dev_finish", "id": 0})
			break
	check(well != null and Kitchens.is_by_a_well(sim, fire.rect()), "there is no well by it")
	var lumber := sim.total_stored(B.Good.TIMBER)
	check_eq(sim.apply_command({"type": "upgrade", "id": fire.id, "on": true}), "", "making a kitchen")
	check_eq(sim.apply_command({"type": "upgrade", "id": fire.id, "on": false}), "", "thinking better of it")
	check_eq(sim.total_stored(B.Good.TIMBER), lumber, "lumber after giving it up")
	sim.apply_command({"type": "upgrade", "id": fire.id, "on": true})
	check(fire.job() != Defs.Job.COOK, "they cook in the middle of it")
	_run_until(sim, func() -> bool: return fire.kind == Defs.KITCHEN, 40)
	check(fire.kind == Defs.KITCHEN and fire.done and not fire.upgrading, "it never became a kitchen")
	_run_until(sim, func() -> bool: return fire.cooked > 0, 10)
	check(fire.cooked > 0, "nobody cooks in it")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")


## People go to serve a church, and nursing is urgent when there are sick.
func test_repairs_served() -> void:
	var sim := _colony()
	_shop(sim)
	var chapel := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.MEETING_HOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	_run_until(sim, func() -> bool: return not sim.workers_at(chapel.id).is_empty(), 8)
	check(not sim.workers_at(chapel.id).is_empty(), "nobody serves the chapel")


## An evening at a public house does people good, but only once somebody keeps it. They brew ale out of wheat.
func test_repairs_ale() -> void:
	var sim := _colony()
	_shop(sim)
	sim.casks = 0
	var house := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.PUBLIC_HOUSE)
	sim.apply_command({"type": "dev_finish", "id": 0})
	check_eq(PublicHouse.gives(sim, house), 0, "what it is worth with nobody there")
	_run_until(sim, func() -> bool: return Needs.is_kept(sim, house), 8)
	check(Needs.is_kept(sim, house), "nobody keeps it")
	check_eq(PublicHouse.gives(sim, house), PublicHouse.WITHOUT, "what it is worth with no ale")
	sim.casks = 1
	check_eq(PublicHouse.gives(sim, house), PublicHouse.WITH_ALE, "what it is worth with ale")
	_run_until(sim, func() -> bool: return sim.settlers.any(func(each: Settler) -> bool: return each.ale_until > 0), 6)
	check_eq(sim.casks, 0, "casks left")
	var drinker: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.ale_until > 0).front()
	check(drinker != null, "nobody came to drink")
	if drinker != null:
		check_eq(PublicHouse.harm_left(sim, drinker, 10), 5, "harm that bad water does to someone who drinks ale")
		_run_until(sim, func() -> bool: return drinker.cheer > 0, 2)  # Once they get up again.
		check(drinker.cheer > 0 and Needs.is_cheered(sim, drinker), "it lifted nobody's spirits")
		var with_it := Morale.morale_ahead(sim, drinker)
		drinker.cheered_until = 0
		drinker.cheer = 0
		check(Morale.morale_ahead(sim, drinker) <= with_it and not Morale.pleasures(sim, drinker).has(B.Pleasure.TREAT), "it goes on for good")
	house.ale = 0
	sim.buildings[0].add(B.Good.WHEAT, 6)
	_run_until(sim, func() -> bool: return house.ale > 0, 10)
	check(house.ale > 0, "nobody brewed")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")


## The stores keep their wheat for a public house, unless the player says not to brew.
func test_repairs_wheat() -> void:
	var sim := _colony()
	_shop(sim)
	var house := _place(sim, sim.map.landing + sim.map.inland() * 5 + Vector2i(sim.map.leftward()) * 7, Defs.PUBLIC_HOUSE)
	check(not PublicHouse.wants_wheat(sim), "one that isn't built keeps wheat")
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(PublicHouse.wants_wheat(sim), "the cooks use the wheat")
	check_eq(sim.apply_command({"type": "brew", "id": house.id, "on": false}), "", "stopping")
	check(not PublicHouse.wants_wheat(sim), "wheat is kept for nobody")
	check(sim.apply_command({"type": "brew", "id": 0, "on": false}) != "", "brewing stops at the landing place")


## Carpenters who are only inspecting something leave it for what breaks down, but not if the player sent them.
func test_repairs_breakdown_calls_them() -> void:
	var sim := _colony()
	var made := _shop(sim)
	var store := made[1]
	var fire: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.COOK_FIRE)[0]
	var ids := sim.workers_at(made[0].id)
	var on_it := func(building: Building) -> int:
		return ids.filter(func(id: int) -> bool:
			var each := sim.settler_by_id(id)
			return each.to_id == building.id and each.task in [Settler.Task.MEND, Settler.Task.HAUL]
		).size()
	for sent: bool in [false, true]:
		fire.mend_first = sent
		fire.built_on = sim.day() - 90
		fire.inspected_on = 0
		for id: int in ids:
			var each := sim.settler_by_id(id)
			each.clear_task()
			each.reported = true  # In the middle of a shift.
			each.task = Settler.Task.MEND
			each.to_id = fire.id
		store.broken = false
		Repairs.break_down(sim, store)
		check_eq(on_it.call(fire), 4 if sent else 0, "still inspecting, with it sent by the player %s" % sent)
	for id: int in ids:
		sim.settler_by_id(id).clear_task()
	fire.mend_first = false
	store.broken = false
	Repairs.break_down(sim, store)
	for i in 30:
		sim.tick()
	check(on_it.call(store) > 0, "nobody has come to what broke down")
