extends "res://tests/test_colony.gd"
## Deer, muskets and hunters. Shares the helpers of the other colony tests, but only
## runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_hunting_")


## A finished camp out in the woods, with its hunters.
func _hunters(sim: Colony, people: int) -> Building:
	var camp := _place(sim, sim.map.landing - Vector2i(22, 0), Defs.HUNTING_CAMP)
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	_staff(sim, camp, people)
	return camp


func test_hunting_deer_in_the_woods() -> void:
	var sim := _colony()
	check(not sim.map.deer.is_empty(), "no deer anywhere")
	var room := Hunting.room_for_deer(sim)
	for block in sim.map.deer:
		check(sim.map.deer[block] <= B.DEER_MOST, "too many deer in %s" % block)
		var middle := block * B.DEER_BLOCK + Vector2i.ONE * (B.DEER_BLOCK / 2)
		check(WorldMap.distance(middle, sim.buildings[0].rect().get_center()) >= B.DEER_SHY, "deer by the landing place")
	check(sim.map.deer == room, "the woods aren't full at the start")
	# Fewer trees, fewer deer: they move off.
	var block: Vector2i = sim.map.deer.keys()[0]
	for cell in WorldMap.cells_in(Hunting.square(block)):
		sim.map.trees.erase(cell)
	var before: int = sim.map.deer[block]
	Hunting.new_day(sim)
	check(sim.map.deer.get(block, 0) < before, "deer stay where the woods were cleared")
	# And fawns in June, where there is room.
	var other: Vector2i = sim.map.deer.keys()[1]
	sim.map.deer[other] = B.DEER_MOST / 3
	while not Calendar.is_on(sim.day(), B.FAWN_DAY):
		sim.tick_count += B.TICKS_PER_DAY
	Hunting.new_day(sim)
	check(sim.map.deer[other] > B.DEER_MOST / 3, "no fawns in June")
	var loaded := WorldMap.new()
	loaded.from_dict(sim.map.to_dict())
	check(loaded.deer == sim.map.deer, "the deer are lost on loading")


func test_hunting_bringing_in_venison() -> void:
	var sim := _colony()
	var camp := _hunters(sim, 4)
	check(Hunting.deer_near(sim, camp) > 0, "no deer near the camp")
	var crew := sim.workers_at(camp.id).map(sim.settler_by_id)
	_run(sim, 2)
	check(crew.all(func(each: Settler) -> bool: return each.tool == B.Good.MUSKET), "hunters without muskets")
	check(crew.any(func(each: Settler) -> bool: return each.task == Settler.Task.HUNT), "nobody is hunting")
	var deer := Hunting.deer_near(sim, camp)
	_run(sim, 18)
	check(sim.deer_taken >= 4, "only %d deer in twenty days" % sim.deer_taken)
	check_eq(Hunting.deer_near(sim, camp), deer - sim.deer_taken * B.DEER, "deer left")
	check(sim.total_stored(B.Good.CATCH) > 0, "no venison")
	# With a guide it goes faster.
	var slow := Hunting.ticks_for_a_deer(sim, camp)
	sim.learned.append(Gifts.Gift.GUIDE)
	check_eq(Hunting.ticks_for_a_deer(sim, camp), slow * 100 / B.GUIDE_HUNTS, "how long it takes with a guide")


func test_hunting_needs_muskets() -> void:
	var sim := _colony()
	for store in sim.buildings:
		store.add(B.Good.MUSKET, -store.amount(B.Good.MUSKET))
	_lend(sim, 20)
	var cell := sim.map.landing - Vector2i(22, 0)
	var plan := Construction.plan_building(sim, Defs.HUNTING_CAMP, cell)
	check(Construction.start_problem(sim, plan, Crews.suggest_workers(sim, plan), []).contains("musket"), "a camp started with no muskets")


## Fishers and hunters eat what they catch where they catch it, and come home once there
## is nothing left to catch.
func test_hunting_living_off_the_catch() -> void:
	var sim := _colony()
	sim.needs_off = false
	var dock := _dock(sim)
	_staff(sim, dock, 2)
	var fisher := sim.settler_by_id(sim.workers_at(dock.id)[0])
	dock.add(B.Good.CATCH, 1)
	fisher.hunger = B.MEAL * 2
	fisher.clear_task()
	check(Food.go_to_eat(sim, fisher) and fisher.to_id == dock.id, "the fisher went elsewhere to eat")
	var camp := _hunters(sim, 2)
	var hunter := sim.settler_by_id(sim.workers_at(camp.id)[0])
	check(not Food.go_to_eat(sim, hunter) or hunter.to_id != camp.id, "eating at a camp with nothing there")
	# The fish are gone, and so are the fishers, once their catch is carried in.
	dock.add(B.Good.CATCH, -dock.food())
	sim.map.fish[dock.spot] = B.FISH - 1
	for tick in B.TICKS_PER_DAY + 1:
		sim.tick()
	check(sim.workers_at(dock.id).is_empty(), "fishers kept at an empty spot")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "fished_out"), "no word of it")
	# And the deer.
	for block in sim.map.deer.keys():
		sim.map.deer[block] = 0
	camp.add(B.Good.CATCH, -camp.food())
	for tick in B.TICKS_PER_DAY + 1:
		sim.tick()
	check(sim.workers_at(camp.id).is_empty(), "hunters kept where there are no deer")



## Two camps in the same woods take the same deer.
func test_hunting_sharing_the_woods() -> void:
	var sim := _colony()
	var camp := _hunters(sim, 4)
	check_eq(Hunting.camps_sharing(sim, camp), 0, "camps sharing with the only one")
	var near := Building.new()
	near.kind = Defs.HUNTING_CAMP
	near.cell = camp.cell + Vector2i(0, 12)
	check_eq(Hunting.camps_sharing(sim, near), 1, "camps sharing with one close by")
	near.cell = camp.cell + Vector2i(0, 60)
	check_eq(Hunting.camps_sharing(sim, near), 0, "camps sharing with one far off")
