extends "res://tests/test_case.gd"
## Outposts: placing one, living there, seeing the country, and coming home.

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
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	return sim


## The closest spot to a cell where a kind of building can go.
func _spot(sim: Colony, kind: String, near: Vector2i, within := 40.0) -> Vector2i:
	var cells := WorldMap.cells_in(WorldMap.WHOLE)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var gaps := [(a - near).length_squared(), (b - near).length_squared()]
		return gaps[0] < gaps[1] or (gaps[0] == gaps[1] and a < b)
	)
	for cell in cells:
		if WorldMap.distance(cell, near) > within:
			break
		if Construction.placement_problem(sim, kind, cell) == "":
			return cell
	return Colony.NOWHERE


func _start(sim: Colony, kind: String, cell: Vector2i) -> String:
	var plan := Construction.plan_building(sim, kind, cell)
	return sim.apply_command({
		"type": "place_building", "kind": kind, "cell": cell, "workers": Crews.suggest_workers(sim, plan),
		"trees": Array([], TYPE_VECTOR2I, "", null),
	})


## An outpost, and its people there.
func _outpost(sim: Colony, up := true) -> Building:
	check_eq(_start(sim, Defs.OUTPOST, _spot(sim, Defs.OUTPOST, sim.map.landing)), "", "starting an outpost")
	var post: Building = sim.buildings.back()
	if up:
		sim.apply_command({"type": "dev_finish", "id": post.id})
	return post


func _run(sim: Colony, days: float) -> void:
	for i in int(days * B.TICKS_PER_DAY):
		sim.tick()


## The ids of everyone there, in order.
func _at(sim: Colony, post: Building) -> Array:
	return Outposts.members(sim, post.id).map(func(each: Settler) -> int: return each.id)


func test_there_is_room_for_one_from_the_start() -> void:
	for i in 5:
		var sim := _colony(Place.jamestown() if i == 0 else Place.new(), i)
		var where := "Jamestown" if i == 0 else "map %d" % i
		var spot := _spot(sim, Defs.OUTPOST, sim.map.landing)
		check(spot != Colony.NOWHERE, "%s: nowhere to put one" % where)
		if spot == Colony.NOWHERE:
			continue
		var seen := sim.map.explored_count
		var post := _outpost(sim)
		_run(sim, 10)
		check(sim.map.explored_count > seen + 250, "%s: they saw %d more cells" % [where, sim.map.explored_count - seen])
		check_eq(post.scouted, B.OUTPOST_SEES.y, "%s: how far they looked" % where)
		check(_spot(sim, Defs.OUTPOST, post.cell) != Colony.NOWHERE, "%s: nowhere for the next" % where)


func test_what_one_takes() -> void:
	var sim := _colony()
	var spot := _spot(sim, Defs.OUTPOST, sim.map.landing)
	var gap := WorldMap.distance(Rect2i(spot, Vector2i(3, 2)).get_center(), sim.map.landing)
	check(gap >= B.OUTPOST_APART, "it can go %.1f from home" % gap)
	check(Construction.placement_problem(sim, Defs.OUTPOST, sim.map.landing + sim.map.inland() * 5) != "", "one can go beside the landing place")
	var food := sim.total_food()
	var lumber := Construction.lumber_to_spare(sim)
	check_eq(_start(sim, Defs.OUTPOST, spot), "", "starting it")
	var post: Building = sim.buildings.back()
	check_eq(sim.total_food(), food - B.OUTPOST_FOOD, "food left at home")
	check_eq(post.food(), B.OUTPOST_FOOD, "food they took")
	check_eq(Construction.lumber_to_spare(sim), lumber - 20, "lumber left at home")
	check_eq(_at(sim, post).size(), 12, "people who belong to it")
	check_eq(_at(sim, post), sim.workers_at(post.id), "who is building it")
	check(Construction.placement_problem(sim, Defs.OUTPOST, spot + Vector2i(4, 0)) != "", "another can go right beside it")

	# They carry the lumber out and put it up themselves.
	_run(sim, 12)
	check(post.done, "it is %d%% built after 12 days" % int(post.progress() * 100))
	check_eq(sim.workers_at(post.id).size(), 0, "people still building")
	check_eq(_at(sim, post).size(), 12, "people living there")
	for settler in Outposts.members(sim, post.id):
		check(WorldMap.distance(settler.cell(), post.cell) < 14.0, "%s is %.0f cells off" % [settler.name, WorldMap.distance(settler.cell(), post.cell)])

	# Without food in store, nobody can go.
	var other := _colony()
	other.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": 20 - B.START_FOOD})
	check(_start(other, Defs.OUTPOST, spot).contains("24 barrels"), "it was started with 20 barrels")
	check_eq(other.buildings.size(), 1, "buildings after that")


func test_giving_up_a_site_brings_the_food_back() -> void:
	var sim := _colony()
	var food := sim.total_food()
	var post := _outpost(sim, false)
	check_eq(sim.apply_command({"type": "cancel_building", "id": post.id}), "", "giving it up")
	check_eq(sim.total_food(), food, "food after that")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.post == 0), "someone still belongs to it")
	_run(sim, 1)


func test_they_live_on_their_own_food() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var others := Food.days_of_food(sim)
	check(others > 0.0, "nothing is said of the food at home")
	_run(sim, 25)
	check(post.food() < B.OUTPOST_FOOD and post.food() > 0, "%d barrels left of %d" % [post.food(), B.OUTPOST_FOOD])
	for settler in Outposts.members(sim, post.id):
		check_eq([settler.home, settler.last_meal], [post.id, Settler.Meal.HOT], "where %s sleeps, and what they last ate" % settler.name)
	for settler in sim.settlers:
		check(settler.post == post.id or settler.home != post.id, "%s sleeps at an outpost they don't belong to" % settler.name)

	# Nobody else has the use of it, not even when they are hungry.
	var left := post.food()
	sim.apply_command({"type": "dev_stock", "good": B.Good.FOOD, "count": -1000})
	for settler in Outposts.members(sim, post.id):
		settler.hunger = 0
		settler.burned = 0
	for settler in sim.settlers:
		if settler.post == 0:
			settler.hunger = B.HUNGRY_AT
			settler.burned = B.HUNGRY_AT
	post.stock[B.Good.FOOD] = left
	_run(sim, 3)
	check(post.food() >= left - 1, "hungry people from home ate %d barrels" % (left - post.food()))


func test_they_come_home_when_the_food_is_gone() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	_run(sim, 3)
	post.stock.clear()
	post.opened = 0
	_run(sim, 14)
	check_eq(_at(sim, post), [], "people still there with nothing to eat")
	check(post.spent, "it doesn't say so")
	check_eq(sim.news.filter(func(each: Dictionary) -> bool: return each["kind"] == "outpost_hungry").size(), 1, "times it was news")
	check(sim.settlers.size() >= 98, "%d people are left" % sim.settlers.size())
	for settler in sim.settlers:
		check(settler.home != post.id, "%s still sleeps there" % settler.name)


func test_work_near_one_is_for_its_people() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	_run(sim, 2)
	var there := _at(sim, post)
	var close := Construction.plan_building(sim, Defs.COOK_FIRE, _spot(sim, Defs.COOK_FIRE, post.cell))
	check_eq(Outposts.near(sim, close), post, "whose work that is")
	check(Crews.suggest_workers(sim, close).all(func(id: int) -> bool: return there.has(id)), "people from home would go")
	var home := Construction.plan_building(sim, Defs.COOK_FIRE, _spot(sim, Defs.COOK_FIRE, sim.map.landing))
	check_eq(Outposts.near(sim, home), null, "whose work is at the landing place")
	check(not Crews.suggest_workers(sim, home).any(func(id: int) -> bool: return there.has(id)), "people of the outpost would come home for it")
	check(not Exploring.pick(sim, 80).any(func(id: int) -> bool: return there.has(id)), "they would go exploring")

	# Sent to work at home, they belong there. Sent out, people take the empty beds.
	check_eq(_start(sim, Defs.COOK_FIRE, home.cell), "", "a fire at home")
	var fire: Building = sim.buildings.back()
	var moved: Array[int] = [there[0], there[1], there[2], there[3]]
	check_eq(sim.apply_command({"type": "send_workers", "id": fire.id, "workers": moved}), "", "sending four of them home")
	check_eq(_at(sim, post).size(), 8, "people left there")
	check_eq(_start(sim, Defs.WELL, _spot(sim, Defs.WELL, post.cell)), "", "a well out there")
	var well: Building = sim.buildings.back()
	var ten: Array[int] = []
	for settler in sim.settlers:
		if settler.post == 0 and settler.is_idle() and ten.size() < 10:
			ten.append(settler.id)
	check_eq(sim.apply_command({"type": "send_workers", "id": well.id, "workers": ten}), "", "sending ten more out")
	check_eq(_at(sim, post).size(), 12, "people there with twelve beds")


func test_what_is_caught_near_one_is_kept_there() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	var camp_at := _spot(sim, Defs.HUNTING_CAMP, post.cell)
	check_eq(_start(sim, Defs.HUNTING_CAMP, camp_at), "", "a hunter's camp out there")
	var camp: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	var claims := Hauling.Claims.of(sim)
	check_eq(Hauling.closest_storehouse(sim, camp, claims, 3), post, "where the venison goes")
	check_eq(Hauling.closest_storehouse(sim, sim.buildings[0], claims, 1), null, "where the landing place's barrels go")
	check_eq(Hauling.to_move(sim), Vector2i.ZERO, "what could be moved out of the landing place")
	var before := sim.deer_taken
	_run(sim, 30)
	check(sim.deer_taken > before, "they caught nothing")
	check(Outposts.members(sim, post.id).size() == 12, "%d people are there" % Outposts.members(sim, post.id).size())
	var days := Outposts.days_left(sim, post)
	check(days > 20.0, "food for %.0f days after a month of hunting" % days)


func test_calling_them_home_and_emptying_it() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	_run(sim, 2)
	check(sim.apply_command({"type": "dismantle", "id": post.id}) != "", "it was taken down full")
	check_eq(sim.apply_command({"type": "call_home", "id": post.id}), "", "calling them home")
	check(sim.apply_command({"type": "call_home", "id": post.id}) != "", "they were called home twice")
	_run(sim, 4)
	for settler in sim.settlers:
		check(WorldMap.distance(settler.cell(), post.cell) > 6.0, "%s is still there" % settler.name)
	sim.apply_command({"type": "dev_needs", "on": false})
	var food := post.food()
	var before := sim.total_food()
	check_eq(sim.apply_command({"type": "empty_store", "id": post.id, "on": true}), "", "emptying it")
	check_eq(sim.apply_command({"type": "send_workers", "id": post.id, "workers": Crews.suggest_workers(sim, post)}), "", "sending people for it")
	_run(sim, 15)
	check(food > 0 and post.slots_taken() == 0, "%d of %d barrels are still there" % [post.slots_taken(), food])
	# Those who were hungry already may still eat a few barrels.
	check(sim.total_food() > before + food / 2, "food at home went from %d to %d, with %d brought back" % [before, sim.total_food(), food])
	check_eq(sim.apply_command({"type": "dismantle", "id": post.id}), "", "taking it down")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.post == 0), "someone belongs to nothing")
	_run(sim, 1)


## A finished building near an outpost.
func _beside(sim: Colony, post: Building, kind: String) -> Building:
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	sim.apply_command({"type": "dev_stock", "good": B.Good.SEED, "count": 3})
	check_eq(_start(sim, kind, _spot(sim, kind, post.cell)), "", "a %s out there" % kind)
	var place: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_finish", "id": place.id})
	sim.apply_command({"type": "send_workers", "id": place.id, "workers": Array([], TYPE_INT, "", null)})
	check_eq(Outposts.near(sim, place), post, "the outpost by the %s" % kind)
	return place


func test_where_the_corn_goes() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var field := _beside(sim, post, Defs.FIELD)
	var goes := func() -> Building: return Hauling.closest_storehouse(sim, field, Hauling.Claims.of(sim), 3)
	check_eq(goes.call(), post, "with only the outpost near")
	Outposts.call_home(sim, post.id)
	check_eq(goes.call(), post, "with nobody living there")
	var store := _beside(sim, post, Defs.STOREHOUSE)
	check_eq(goes.call(), store, "with a storehouse near")
	for i in sim.settlers.size():
		sim.settlers[i].post = post.id if i < 5 else 0
	check_eq(goes.call(), store, "while its people have enough")
	post.stock.clear()
	post.add(B.Good.CORN, 4)
	check_eq(goes.call(), post, "while its people are short")
	post.add(B.Good.CORN, 1)
	check_eq(goes.call(), store, "once they have enough")
	store.add(B.Good.FOOD, store.room())
	check_eq(goes.call(), post, "with the storehouse full")


func test_moving_what_is_there_to_a_storehouse() -> void:
	for lived_in: bool in [true, false]:
		var sim := _colony()
		var post := _outpost(sim)
		var unload := func() -> String:
			return sim.apply_command({"type": "send_workers", "id": post.id, "workers": Crews.suggest_workers(sim, post)})
		check(unload.call() != "", "they were sent with no storehouse to go to")
		var store := _beside(sim, post, Defs.STOREHOUSE)
		sim.apply_command({"type": "dev_needs", "on": false})
		if not lived_in:
			Outposts.call_home(sim, post.id)
		post.stock.clear()
		post.add(B.Good.CORN, 30)
		post.add(B.Good.FOOD, 10)
		post.add(B.Good.AXE, 2)
		var stays := 12 if lived_in else 0
		check_eq(Hauling.to_move(sim, post), Vector2i(40 - stays, 0 if lived_in else 2), "what there is to move")
		check(not Crews.needs_people(sim, post), "it asks for people")
		var living := _at(sim, post)
		check_eq(unload.call(), "", "sending people to move it")
		check_eq(_at(sim, post), living, "who lives there")
		_run(sim, 6)
		check(absi(post.fresh() - stays) <= 1, "%d barrels are left, and not %d" % [post.fresh(), stays])
		check_eq(post.amount(B.Good.AXE), 2 if lived_in else 0, "axes left")
		check(store.fresh() >= 39 - stays, "only %d barrels are in the storehouse" % store.fresh())
		check(sim.workers_at(post.id).is_empty(), "they are still at it")
		check(not post.emptying, "it went out of use")
		if not lived_in:
			check_eq(sim.apply_command({"type": "dismantle", "id": post.id}), "", "taking it down")


func test_living_on_the_storehouse_nearby() -> void:
	var sim := _colony()
	var post := _outpost(sim)
	var store := _beside(sim, post, Defs.STOREHOUSE)
	store.add(B.Good.FOOD, 60)
	post.stock.clear()
	_run(sim, 8)
	check_eq(Outposts.members(sim, post.id).size(), 12, "people who stayed")
	check(sim.settlers.all(func(each: Settler) -> bool: return not each.is_starving()), "someone is starving")
	check(store.fresh() < 60, "nobody ate from the storehouse")
	store.stock.clear()
	store.opened = 0
	_run(sim, 12)
	check_eq(Outposts.members(sim, post.id).size(), 0, "people who stayed with nothing at all")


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
	check_eq(_at(copy, copy.building_by_id(post.id)), _at(sim, post), "who belongs to it")
	_run(sim, 5)
	_run(copy, 5)
	check(copy.to_json() == sim.to_json(), "they went different ways after loading")
