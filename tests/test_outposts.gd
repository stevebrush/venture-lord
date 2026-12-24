extends "res://tests/test_case.gd"
## Outposts: placing one, seeing the country, eating there, and putting a storehouse in its place.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Food := preload("res://scripts/sim/food.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Place := preload("res://scripts/sim/place.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Weather := preload("res://scripts/sim/weather.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")


func _colony(place: Place = Place.jamestown(), seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, place)
	sim.apply_command({"type": "dev_unlock", "on": true})  # At Jamestown, outposts wait for a ship.
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	return sim


const FAR := 18.0  ## About as far from the landing place as can be seen from the ship.


## The closest spot to a cell, but at least so far `away` from it, where a kind of building
## can go.
func _spot(sim: Colony, kind: String, near: Vector2i, away := 0.0, within := 40.0) -> Vector2i:
	var cells := WorldMap.cells_in(WorldMap.WHOLE)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var gaps := [(a - near).length_squared(), (b - near).length_squared()]
		return gaps[0] < gaps[1] or (gaps[0] == gaps[1] and a < b)
	)
	for cell in cells:
		if WorldMap.distance(cell, near) > within:
			break
		if WorldMap.distance(cell, near) >= away and Construction.placement_problem(sim, kind, cell) == "":
			return cell
	return Colony.NOWHERE


func _start(sim: Colony, kind: String, cell: Vector2i) -> String:
	var plan := Construction.plan_building(sim, kind, cell)
	return sim.apply_command({
		"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan),
		"trees": Array([], TYPE_VECTOR2I, "", null),
	})


## An outpost far from home, started or finished.
func _outpost(sim: Colony, up := true) -> Building:
	check_eq(_start(sim, Defs.OUTPOST, _spot(sim, Defs.OUTPOST, sim.map.landing, FAR)), "", "starting an outpost")
	var post: Building = sim.buildings.back()
	if up:
		sim.apply_command({"type": "dev_finish", "id": post.id})
	return post


func _run(sim: Colony, days: float) -> void:
	for i in int(days * B.TICKS_PER_DAY):
		sim.tick()


func test_there_is_room_for_one_from_the_start() -> void:
	for i in 5:
		var sim := _colony(Place.jamestown() if i == 0 else Place.new(), i)
		var where := "Jamestown" if i == 0 else "map %d" % i
		var spot := _spot(sim, Defs.OUTPOST, sim.map.landing, FAR)
		check(spot != Colony.NOWHERE, "%s: nowhere to put one" % where)
		if spot == Colony.NOWHERE:
			continue
		var seen := sim.map.explored_count
		var post := _outpost(sim)
		check(sim.map.explored_count > seen + 250, "%s: they saw %d more cells" % [where, sim.map.explored_count - seen])
		check(_spot(sim, Defs.OUTPOST, post.cell, FAR) != Colony.NOWHERE, "%s: nowhere for the next" % where)


func test_what_one_takes() -> void:
	var sim := _colony()
	var spot := _spot(sim, Defs.OUTPOST, sim.map.landing, FAR)
	var food := sim.total_food()
	var lumber := Construction.lumber_to_spare(sim)
	check_eq(_start(sim, Defs.OUTPOST, spot), "", "starting it")
	var post: Building = sim.buildings.back()
	check_eq(sim.total_food(), food, "food the colony has, there and at home")
	check_eq(post.food(), B.OUTPOST_FOOD, "food they took")
	check_eq(Construction.lumber_to_spare(sim), lumber - 20, "lumber left at home")

	# They carry the lumber out, put it up and are free again.
	_run(sim, 12)
	check(post.done, "it is %d%% built after 12 days" % int(post.progress() * 100))
	check_eq(sim.idle_count(), sim.settlers.size(), "people with no work after that")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.home == 0), "someone lives there")
	check(not Crews.needs_people(sim, post), "it asks for people")

	# Without food in store, nobody can go.
	var other := _colony()
	other.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 20 - B.START_FOOD})
	check(_start(other, Defs.OUTPOST, spot).contains("24 barrels"), "it was started with 20 barrels")
	check_eq(other.buildings.size(), 1, "buildings after that")


## Anywhere that has been seen will do, however close to home or to another.
func test_where_one_can_go() -> void:
	var sim := _colony()
	var close := _spot(sim, Defs.OUTPOST, sim.map.landing)
	check(WorldMap.distance(close, sim.map.landing) < 6.0, "the closest is %.1f from home" % WorldMap.distance(close, sim.map.landing))
	check_eq(_start(sim, Defs.OUTPOST, close), "", "starting it")
	var next := _spot(sim, Defs.OUTPOST, close)
	check(WorldMap.distance(close, next) < 6.0, "the next is %.1f from it" % WorldMap.distance(close, next))
	check_eq(_start(sim, Defs.OUTPOST, next), "", "starting another")
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if not sim.map.is_explored(cell):
			check_eq(Construction.placement_problem(sim, Defs.OUTPOST, cell), "Nobody has been there yet.", "in the mist")
			break
	sim.apply_command({"type": "dev_finish", "id": 0})
	_run(sim, 5)


func test_giving_up_a_site_brings_the_food_back() -> void:
	var sim := _colony()
	var post := _outpost(sim, false)
	check_eq(sim.apply_command({"type": "cancel_building", "id": post.id}), "", "giving it up")
	check_eq([sim.total_food(), sim.buildings[0].food()], [B.START_FOOD, B.START_FOOD], "food after that")
	_run(sim, 1)


func test_its_food_spoils_as_on_the_beach() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	check_eq(Food.place_rate(sim, post), Food.place_rate(sim, sim.buildings[0]), "how fast food goes bad there")
	var store := _beside(sim, post, Defs.STOREHOUSE)
	check(Food.place_rate(sim, store) < Food.place_rate(sim, post), "a storehouse there keeps it no better")


## A finished building near an outpost, with nobody at it.
func _beside(sim: Colony, post: Building, kind: String) -> Building:
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 3})
	check_eq(_start(sim, kind, _spot(sim, kind, post.cell)), "", "a %s out there" % kind)
	var place: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_finish", "id": place.id})
	sim.apply_command({"type": "send_workers", "id": place.id, "workers": Array([], TYPE_INT, "", null)})
	check_eq(Outposts.near(sim, place), post, "the outpost by the %s" % kind)
	return place


## Somewhere to stand by a building.
func _beside_it(sim: Colony, place: Building) -> Vector2i:
	return sim.map.cells_beside(place.rect()).filter(func(cell: Vector2i) -> bool:
		return sim.map.is_walkable(cell) and sim.map.reachable(cell, sim.settlers[1].cell())
	)[0]


## Puts someone hungry somewhere, and says where they go to eat.
func _eats_at(sim: Colony, cell: Vector2i, hunger: int, site := 0) -> Building:
	var settler := sim.settlers[0]
	settler.clear_task()
	settler.pos = Vector2(cell)
	settler.hunger = hunger
	settler.site = site
	return sim.building_by_id(settler.to_id) if Food.go_to_eat(sim, settler) else null


func test_people_eat_close_to_their_work() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	check_eq(_start(sim, Defs.COOK_FIRE, _spot(sim, Defs.COOK_FIRE, sim.map.landing)), "", "a cook fire at home")
	var fire: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	fire.cooked = 40 * B.MEAL
	var out := _beside_it(sim, post)
	var home := sim.map.cells_beside(fire.rect())[0]
	check(WorldMap.distance(fire.cell, out) > B.EATS_WITHIN, "the fire is too close for this test")
	check_eq(_eats_at(sim, out, B.MEAL), fire, "where someone eats who is out there with no work")
	check_eq(_eats_at(sim, out, B.HUNGRY_AT), post, "where they eat if they are hungry")
	check_eq(_eats_at(sim, out, B.MEAL, post.id), post, "where someone who works out there eats")
	check_eq(_eats_at(sim, home, B.MEAL), fire, "where someone eats at home")
	post.stock.clear()
	check_eq(_eats_at(sim, out, B.MEAL), fire, "where they eat with nothing out there")

	# Close to a fire that has nothing ready, they wait for it unless they are hungry.
	post.add(B.Good.FOOD, 20)
	var near := _beside(sim, post, Defs.COOK_FIRE)
	sim.apply_command({"type": "send_workers", "id": near.id, "workers": Crews.suggest_workers(sim, near).slice(1)})
	near.add(B.Good.FOOD, 5)
	out = _beside_it(sim, post)
	check_eq(_eats_at(sim, out, B.HUNGRY_AT), post, "where the hungry eat while it is being cooked")
	near.cooked = 10 * B.MEAL
	check_eq(_eats_at(sim, out, B.MEAL), near, "where they eat once it is cooked")


func test_a_cook_fire_there_uses_its_food() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var fire := _beside(sim, post, Defs.COOK_FIRE)
	check_eq(sim.apply_command({"type": "send_workers", "id": fire.id, "workers": Crews.suggest_workers(sim, fire)}), "", "sending cooks")
	_run(sim, 6)
	check(post.food() < B.OUTPOST_FOOD, "they took nothing from it")
	check(fire.cooked > 0, "they cooked nothing")


func test_where_the_corn_goes() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var field := _beside(sim, post, Defs.FIELD)
	var goes := func(from: Building) -> Building: return Hauling.closest_storehouse(sim, from, Hauling.Claims.of(sim), 3)
	check_eq(goes.call(field), post, "with only the outpost near")
	check_eq(goes.call(sim.buildings[0]), null, "from the landing place")
	check_eq(Hauling.to_move(sim), Vector2i.ZERO, "what could be moved out of the landing place")
	var store := _beside(sim, post, Defs.STOREHOUSE)
	check_eq(goes.call(field), store, "with a storehouse near")
	store.add(B.Good.FOOD, store.room())
	check_eq(goes.call(field), post, "with the storehouse full")


func test_a_storehouse_takes_its_place() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var unload := func() -> String:
		return sim.apply_command({"type": "send_workers", "id": post.id, "workers": Crews.suggest_workers(sim, post)})
	check(unload.call() != "", "they were sent with no storehouse to go to")
	var store := _beside(sim, post, Defs.STOREHOUSE)
	sim.apply_command({"type": "dev_needs", "on": false})
	post.stock.clear()
	post.add(B.Good.CORN, 30)
	post.add(B.Good.FOOD, 10)
	check_eq(Hauling.to_move(sim, post), Vector2i(40, 0), "what there is to move")
	check_eq(unload.call(), "", "sending people to move it")
	_run(sim, 6)
	check_eq(post.slots_taken(), 0, "barrels left")
	check(store.fresh() >= 39, "only %d barrels are in the storehouse" % store.fresh())
	check(sim.workers_at(post.id).is_empty(), "they are still at it")
	check_eq(sim.apply_command({"type": "dismantle", "id": post.id}), "", "taking it down")
	_run(sim, 1)


## The trips still bring back what they promise after an outpost has seen some of it.
func test_trips_keep_their_word() -> void:
	for seed_value in 3:
		var sim := _colony(Place.new(), seed_value + 10)
		_outpost(sim)
		sim.apply_command({"type": "dev_boat"})
		_run(sim, 9)
		sim.apply_command({"type": "dev_needs", "on": false})
		for goal: Expedition.Goal in [Expedition.Goal.LEFT, Expedition.Goal.RIGHT]:
			var trip := Exploring.offer(sim, goal)
			if trip.is_empty():
				continue
			check_eq(sim.apply_command({"type": "explore", "goal": goal}), "", "map %d: sending them" % seed_value)
			while not sim.parties.is_empty():
				sim.tick()
			var report: Dictionary = sim.reports.back()
			check_eq(report["fish"] > 0, trip["gains"].has(Exploring.Gain.FISH), "map %d: whether they found fish, going way %d" % [seed_value, goal])


func test_saving_with_one() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	_run(sim, 4)
	var copy := Colony.new()
	copy.from_dict(JSON.parse_string(sim.to_json()))
	check(copy.to_json() == sim.to_json(), "it isn't the same after loading")
	_run(sim, 5)
	_run(copy, 5)
	check(copy.to_json() == sim.to_json(), "they went different ways after loading")
