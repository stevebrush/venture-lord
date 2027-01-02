extends "res://tests/test_colony.gd"
## Farms: a fenced field with a shed in the corner. See farms.gd.

const CrittersView := preload("res://scripts/view/map/critters_view.gd")
const BarsView := preload("res://scripts/view/map/bars_view.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const UpgradeStrip := preload("res://scripts/view/upgrade_strip.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Place := preload("res://scripts/sim/place.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_farms_")


## A farm with its shed up, and with some trees in its field if `wooded`.
func _with_farm(wooded := false) -> Array:
	var place := Place.survival(42)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(42, place)
	sim.needs_off = true
	sim.apply_command({"type": "dev_reveal"})
	sim.unlock_all = true
	var farm: Building = null
	for away in range(4, 40):
		for along: int in [0, -8, 8, 16, -16]:
			for facing in 4:
				var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
				if farm != null or Construction.placement_problem(sim, Defs.FARM, cell, false, facing) != "":
					continue
				var plan := Construction.plan_building(sim, Defs.FARM, cell, facing)
				var trees := Farms.wooded(sim, plan).size()
				if plan.land.size() >= 62 and (trees in range(4, 12) if wooded else trees == 0):
					var none: Array[int] = []
					check_eq(sim.apply_command({"type": "place_building", "kind": Defs.FARM, "cell": cell, "facing": facing, "workers": none, "trees": [] as Array[Vector2i]}), "", "starting a farm")
					farm = sim.buildings[-1]
	check(farm != null, "no room for a farm")
	sim.apply_command({"type": "dev_finish", "id": farm.id})
	return [sim, farm]


func test_farms_grow_a_crop() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	check(farm.done and farm.tended == farm.land.size(), "the whole field can be tended")
	check_eq(farm.workers_full(), ceili(farm.tended / 8.0), "how many it takes")
	check(Construction.placement_problem(sim, Defs.WELL, farm.land.keys()[20]) != "", "something can be built in the field")
	check_eq(sim.apply_command({"type": "choose_crop", "id": farm.id, "crop": Crops.Kind.PEAS}), "", "peas in May")
	var days := 0
	while farm.crop.state != Crop.State.GROWING and days < 60:
		_run(sim, 1)
		days += 1
	print("  sown after %d days, %d of %d cells, by %d people" % [days, farm.sown.size(), farm.land.size(), sim.workers_at(farm.id).size()])
	check_eq(farm.crop.state, Crop.State.GROWING, "nobody sowed it")
	check_eq(farm.crop.cells, farm.sown.size(), "how much of it")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "the same after loading")
	var before := sim.corn_grown
	while farm.crop.state != Crop.State.NONE and days < 200:
		_run(sim, 1)
		days += 1
	print("  in after %d days, %d barrels of %d" % [days, sim.corn_grown - before, Crops.expected(farm, Crops.Kind.PEAS)])
	check(sim.corn_grown - before > 12, "hardly any harvest")
	check(farm.crop.is_undecided(), "it is sown again without being asked")


func test_farms_and_trees() -> void:
	var made := _with_farm(true)
	var sim: Colony = made[0]
	var farm: Building = made[1]
	var trees := Farms.wooded(sim, farm)
	check(sim.apply_command({"type": "clear_trees", "id": farm.id, "how": Farms.Trees.RING}) != "", "nobody has taught them")
	check_eq(sim.apply_command({"type": "clear_trees", "id": farm.id, "how": Farms.Trees.LEAVE}), "", "leaving them")
	check_eq(farm.tended, farm.land.size() - trees.size(), "what can be tended")
	sim.apply_command({"type": "dev_learn", "gift": Gifts.Gift.GIRDLING})
	check_eq(sim.apply_command({"type": "clear_trees", "id": farm.id, "how": Farms.Trees.RING}), "", "ringing them")
	check(farm.worth < farm.tended * 100, "half a crop under them")
	check_eq(sim.apply_command({"type": "clear_trees", "id": farm.id, "how": Farms.Trees.FELL}), "", "felling them")
	var days := 0
	while not Farms.undug(farm).is_empty() and days < 90:
		_run(sim, 1)
		days += 1
	print("  %d trees and %d cells dug in %d days, by %d" % [trees.size(), farm.land.size(), days, sim.workers_at(farm.id).size()])
	check(not trees.any(func(each: Vector2i) -> bool: return sim.map.trees.has(each)), "trees are left")


## The shed is in a corner whichever way it is turned, and the mouse is in the middle of the field.
func test_farms_turned() -> void:
	for facing in 4:
		var shed := Rect2i(Farms.corner_for(Vector2i(60, 60), facing), Vector2i(2, 2))
		var all := Building.field_round(shed, facing)
		check(all.encloses(shed), "facing %d, the shed is outside" % facing)
		check_eq(all.get_area(), 72, "how big it is")
		check((all.get_center() - Vector2i(60, 60)).abs() <= Vector2i(1, 1), "facing %d, the mouse is off the middle" % facing)
		var corners := [shed.position == all.position, shed.end == all.end, Vector2i(shed.position.x, shed.end.y) == Vector2i(all.position.x, all.end.y), Vector2i(shed.end.x, shed.position.y) == Vector2i(all.end.x, all.position.y)]
		check_eq(corners.count(true), 1, "corners that it is in")


## Marsh inside is only lost, and nothing else can go there. What is beyond water can't be got to.
func test_farms_on_marsh() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	var all := farm.field()
	var is_wide := all.size.x > all.size.y
	var across: Array[Vector2i] = []
	for i in 6:
		across.append(all.position + (Vector2i(6, i) if is_wide else Vector2i(i, 6)))
		sim.map.terrain[WorldMap.index_of(across[-1])] = WorldMap.Terrain.MARSH
	var before := farm.land.size()
	check_eq(Farms.workable(sim, all, farm.rect()).size(), before - 6, "what is left with marsh across it")
	Farms.lay_out(sim, farm)
	check(farm.has_ground(across[2]) and Farms.lost(farm).has(across[2]), "marsh inside the fence isn't the farm's")
	check(Construction.placement_problem(sim, Defs.WELL, across[2]) != "", "something can be built on it")
	for cell in across:
		sim.map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.SHALLOW
	check(Farms.workable(sim, all, farm.rect()).size() < before * 2 / 3, "what is beyond water still counts")


## What is picked goes to the stores, as from any place of work.
func test_farms_keep_nothing() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	farm.add(B.Good.CORN, 70)
	check(not farm.is_food_store() and not Rats.can_live_in(farm), "it is a store")
	check(Crops.wants_people(sim, farm), "nobody carries it off")
	var days := 0
	while farm.food() > 0 and days < 60:
		_run(sim, 1)
		days += 1
	check_eq(farm.food(), 0, "what is left after %d days" % days)


## Each square shows its own soil while a farm is placed, and the harvest goes by all of them together.
func test_farms_show_each_square() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	var cells := farm.land.keys()
	for cell: Vector2i in cells:
		sim.map.dark.erase(cell)
	Farms.lay_out(sim, farm)
	var before := Crops.expected(farm, Crops.Kind.MAIZE)
	for i in cells.size() / 2:
		sim.map.dark[cells[i]] = true
	Farms.lay_out(sim, farm)
	var squares := Farms.squares(sim, farm)
	check_eq([squares[cells[0]], squares[cells[-1]]], [Farms.Square.DARK, Farms.Square.ORDINARY], "a square of each half")
	check_eq(squares.size(), 68, "how many there are")
	check(Crops.expected(farm, Crops.Kind.MAIZE) > before * 5 / 4, "half on dark earth gives hardly more")
	sim.map.terrain[WorldMap.index_of(cells[0])] = WorldMap.Terrain.MARSH
	Farms.lay_out(sim, farm)
	check_eq(Farms.squares(sim, farm)[cells[0]], Farms.Square.NOTHING, "marsh")
	check(Farms.squares(sim, Construction.plan_building(sim, Defs.FARM, Vector2i(0, 0), 2)).size() < 68, "squares off the map")


func test_farms_are_walked_round() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	var all := farm.field()
	var is_wide := all.size.x > all.size.y
	var middle := all.get_center()
	var out := Vector2i(0, all.size.y / 2 + 2) if is_wide else Vector2i(all.size.x / 2 + 2, 0)
	if sim.map.reachable(middle - out, middle + out):
		check(not sim.map.find_path(middle - out, middle + out).any(farm.has_ground), "they walk through it")
	var other := Colony.new()
	other.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(other.map.walled.has(middle), "after loading it is open to all")
	check(not sim.map.find_path(Vector2i(sim.settlers[0].pos.round()), middle).is_empty(), "nobody can get in to work")
	sim.apply_command({"type": "dismantle", "id": farm.id})
	check(not sim.map.walled.has(middle), "its fence stays when it is taken down")


func _growing(ripe := false) -> Array:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	for cell in farm.land:
		farm.land[cell] = Farms.TILL
	sim.seeds[Crops.Kind.MAIZE] = 9
	Crops.plan(farm, Crops.Kind.MAIZE)
	Farms.sow(sim, farm)
	farm.crop.sow()
	farm.crop.start_growing()
	if ripe:
		farm.crop.hoed = 1000000
		farm.crop.wet_days = 100
		farm.crop.ripen()
	return made


func test_farms_can_be_burned() -> void:
	for ripe: bool in [false, true]:
		var made := _growing(ripe)
		var sim: Colony = made[0]
		var farm: Building = made[1]
		var squares := farm.sown.size()
		var barrels := farm.crop.left
		var at: Vector2i = farm.sown.keys()[squares / 2]
		check(Farms.can_burn(farm), "it can't be burned")
		Farms.light(sim, farm, at, 1)
		for i in 20:
			Farms.burn(sim)
		var other := Colony.new()
		other.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
		check_eq(other.building_by_id(farm.id).alight, farm.alight, "a fire that was saved")
		for i in 100:
			Farms.burn(sim)
		check(farm.alight.is_empty() and farm.burnt.size() in [3, 4, 5], "%d squares burned" % farm.burnt.size())
		check_eq(farm.sown.size(), squares - farm.burnt.size(), "what still stands")
		if ripe:
			check(farm.crop.left < barrels and farm.crop.left > barrels * 8 / 10, "%d of %d barrels are left" % [farm.crop.left, barrels])
		else:
			check(farm.crop.trampled in range(3, 10), "%d percent is lost" % farm.crop.trampled)
		Farms.light(sim, farm, farm.sown.keys()[0], 40)
		for i in 1000:
			Farms.burn(sim)
		check(farm.sown.is_empty() and farm.crop.state == Crop.State.NONE and farm.crop.is_undecided(), "some of it is left")
		check(farm.done, "the shed is gone")


func test_farms_are_burned_by_raiders() -> void:
	var made := _growing()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	Fighting.begin(sim, Battle.Kind.FIELDS, 20, 0)
	check(sim.war.battle != null, "nobody came")
	for i in 3000:
		if sim.war.battle == null and farm.alight.is_empty():
			break
		sim.tick()
	check(not farm.burnt.is_empty(), "they burned nothing")
	print("    20 raiders burned %d of %d squares" % [farm.burnt.size(), farm.crop.cells])


func test_farms_show_how_ripe_they_are() -> void:
	var farm: Building = _growing()[1]
	farm.crop.days = farm.crop.grow_days() / 2
	check(BarsView.grows(farm) and absf(BarsView.parts_of(farm).x - 0.5) < 0.02, "half grown shows as %s" % BarsView.parts_of(farm).x)
	var soil := farm.crop.soil
	farm.crop.ripen()
	check(not BarsView.grows(farm) and BarsView.parts_of(farm).x == 1.0, "a ripe one still grows")
	farm.crop.freeze()
	Crops.clear(farm)
	check_eq(farm.crop.soil, soil, "the soil after a crop that was lost")


## The neighbors' lesson only lets a field be made over in their way, and anyone can put up a scarecrow.
func test_farms_can_be_improved() -> void:
	var made := _with_farm()
	var sim: Colony = made[0]
	var farm: Building = made[1]
	sim.buildings[0].add(B.Good.TIMBER, 50)
	sim.buildings[0].add(B.Good.FOOD, 50)
	sim.copper = 20
	var plain := Crops.expected(farm, Crops.Kind.MAIZE)
	var hills := {"type": "fit", "id": farm.id, "on": true, "of": Fittings.Of.FIRST}
	check(sim.apply_command(hills) != "", "nobody has taught them")
	check_eq(UpgradeStrip.offers(sim, farm).size(), 2, "what is offered at first")
	sim.learned.append(Gifts.Gift.BEANS)
	check_eq(Crops.expected(farm, Crops.Kind.MAIZE), plain, "what the lesson does by itself")
	check_eq(UpgradeStrip.offers(sim, farm).size(), 3, "what is offered then")
	farm.crop.state = Crop.State.GROWING
	check(sim.apply_command(hills).contains("harvest") and not UpgradeStrip.is_offered(sim, farm), "hills while something grows")
	check_eq(sim.apply_command({"type": "fit", "id": farm.id, "on": true, "of": Fittings.Of.SCARECROW}), "", "a scarecrow while something grows")
	check_eq(Widgets.FITTING.has(Fittings.key(farm)), true, "words for the work")
	var other := Colony.new()
	other.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check_eq(other.building_by_id(farm.id).fit_of, Fittings.Of.SCARECROW, "what is being done, once loaded")
	farm.making = Fittings.ticks(farm)
	Fittings.fit(sim, sim.settlers[0], farm)
	check(farm.crop.has_scarecrow and not farm.fitted, "there is no scarecrow")
	farm.crop.state = Crop.State.NONE
	check_eq(Crops.expected(farm, Crops.Kind.MAIZE), plain * 110 / 100, "corn with a scarecrow")
	check_eq(farm.crop.guarded(Crops.Kind.TOBACCO), 100, "birds eat tobacco")
	check_eq(sim.apply_command(hills), "", "hills")
	farm.making = Fittings.ticks(farm)
	Fittings.fit(sim, sim.settlers[0], farm)
	check(farm.fitted and absi(Crops.expected(farm, Crops.Kind.MAIZE) - plain * 132 / 100) <= 2, "corn with both: %d, and %d with neither" % [Crops.expected(farm, Crops.Kind.MAIZE), plain])
	check_eq(sim.apply_command({"type": "fit", "id": farm.id, "on": true, "of": Fittings.Of.DOG}), "", "a dog")
	farm.making = Fittings.ticks(farm)
	Fittings.fit(sim, sim.settlers[0], farm)
	check(farm.crop.has_dog and farm.crop.guarded(Crops.Kind.PEAS) == 120, "it guards nothing")
	check(UpgradeStrip.offers(sim, farm).is_empty(), "there is more to add")
	other.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(other.building_by_id(farm.id).fitted and other.building_by_id(farm.id).crop.has_scarecrow and other.building_by_id(farm.id).crop.has_dog, "they are lost by loading")


## A dog runs all the way round if it can, and never through anything.
func test_farms_dog_runs_round() -> void:
	var all := Rect2i(10, 10, 12, 6)
	var whole := CrittersView._way_round(all, func(_cell: Vector2i) -> bool: return true)
	check_eq(whole.size(), 2 * (14 + 8) - 4, "the whole way round")
	var part := CrittersView._way_round(all, func(cell: Vector2i) -> bool: return cell.x < 20)
	check(part.size() > 20 and part.all(func(cell: Vector2i) -> bool: return cell.x < 20), "it runs through what is in the way")
	for way: Array in [whole, part]:
		for i in 400:
			var step := CrittersView._along(way, i * 0.25).distance_to(CrittersView._along(way, (i + 1) * 0.25))
			check(step < 0.3, "it jumps %.1f cells" % step)
