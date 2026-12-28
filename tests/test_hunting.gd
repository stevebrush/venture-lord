extends "res://tests/test_colony.gd"
## Deer, muskets and hunters. Shares the helpers of the other colony tests, but only
## runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hunting := preload("res://scripts/sim/hunting.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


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
	sim.tick_count = 20 * B.TICKS_PER_DAY  # Past the first of June, when more deer come.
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
	check(Construction.start_problem(sim, plan, Crews.suggest_workers(sim, plan), []).contains("fowling piece"), "a camp started with no fowling pieces")


## Fishers and hunters eat with everyone else, and come home once there is nothing left to
## catch.
func test_hunting_until_nothing_is_left() -> void:
	var sim := _colony()
	sim.needs_off = false
	var dock := _dock(sim)
	_staff(sim, dock, 2)
	var fisher := sim.settler_by_id(sim.workers_at(dock.id)[0])
	dock.add(B.Good.CATCH, 1)
	fisher.hunger = B.MEAL * 2
	fisher.clear_task()
	check(not Food.go_to_eat(sim, fisher) or fisher.to_id != dock.id, "the fisher ate the raw catch")
	fisher.clear_task()
	var camp := _hunters(sim, 2)
	var hunter := sim.settler_by_id(sim.workers_at(camp.id)[0])
	check(not Food.go_to_eat(sim, hunter) or hunter.to_id != camp.id, "eating at the camp")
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



## In winter there are geese for a camp by the water, and not for one that is far from any.
func test_hunting_geese_in_winter() -> void:
	var sim := _colony()
	var camp := _hunters(sim, 4)
	camp.wet = B.WETTEST
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.DEER, "what they hunt in May")
	for block in sim.map.deer.keys():
		sim.map.deer[block] = 0
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.NONE, "with the deer gone, in May")
	_run(sim, 1.1)
	check(camp.spent, "hunters kept with nothing to hunt")
	sim.tick_count = (Calendar.days_until(0, B.FOWL_COME) + 1) * B.TICKS_PER_DAY
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.FOWL, "in November")
	_run(sim, 1.1)
	check(not sim.workers_at(camp.id).is_empty(), "nobody goes back to the camp when the geese are here")
	_staff(sim, camp, 4)
	check(Widgets.doing(sim, camp).begins_with("hunting geese"), "it says '%s'" % Widgets.doing(sim, camp))
	_run(sim, 2)
	check(not Crews.work_under_way(sim, camp).get("waiting", 0), "hunters waiting: %s" % Crews.work_under_way(sim, camp))
	_run(sim, 13)
	check(sim.fowl_taken in range(6, 22), "%d barrels of fowl in fifteen days" % sim.fowl_taken)
	check_eq(sim.deer_taken, 0, "deer taken where there are none")
	# Less water is slower, and so is another camp on the same water.
	var best := Hunting.ticks_for_fowl(sim, camp)
	camp.wet = B.WETTEST / 2
	check_eq(Hunting.ticks_for_fowl(sim, camp), best * 2, "with half the water")
	camp.wet = B.DRIEST - 1
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.NONE, "far from water")
	camp.wet = B.WETTEST
	var other := _place(sim, camp.cell + Vector2i(0, 8), Defs.HUNTING_CAMP)
	sim.apply_command({"type": "dev_finish", "id": other.id})
	other.wet = B.WETTEST
	check_eq(Hunting.ticks_for_fowl(sim, camp), best, "with an empty camp on the same water")
	_staff(sim, other, 2)
	check_eq(Hunting.ticks_for_fowl(sim, camp), best * 2, "with another camp on the same water")
	# Deer are quicker where they are thick, and the geese go in February.
	for block in Hunting.room_for_deer(sim):
		sim.map.deer[block] = B.DEER_MOST
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.DEER, "with the woods full of deer")
	sim.map.deer.clear()
	sim.tick_count += Calendar.days_until(sim.day(), B.FOWL_LEAVE) * B.TICKS_PER_DAY
	check_eq(Hunting.prey(sim, camp), Hunting.Prey.NONE, "once the geese have gone")


func test_hunting_wet_country() -> void:
	var sim := _colony()
	var shore := Construction.plan_building(sim, Defs.HUNTING_CAMP, sim.map.landing)
	var inland := Construction.plan_building(sim, Defs.HUNTING_CAMP, sim.map.landing + sim.map.inland() * 60)
	check(shore.wet > inland.wet, "%d wet at the shore, and %d inland" % [shore.wet, inland.wet])
	check(shore.wet <= 100, "%d percent" % shore.wet)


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
