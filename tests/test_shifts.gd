extends "res://tests/test_colony.gd"
## Shifts, where people choose their own work, and clapboard on the walls there.

const Choosing := preload("res://scripts/sim/choosing.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Weirs := preload("res://scripts/sim/weirs.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_shifts_")


## People who work in shifts, with something finished near the landing place.
func _with(kind: String) -> Colony:
	var sim := _colony()
	sim.unlock_all = true
	sim.picks_work = true
	sim.needs_off = false
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 200})
	_place(sim, sim.map.landing + sim.map.inland() * 6, kind)
	sim.apply_command({"type": "dev_finish", "id": 0})
	return sim


func _shop(sim: Colony) -> void:
	_place(sim, sim.map.landing + sim.map.inland() * 12, Defs.WORKSHOP)
	sim.apply_command({"type": "dev_finish", "id": 0})


func test_shifts_end() -> void:
	var sim := _with(Defs.COOK_FIRE)
	var fire: Building = sim.buildings[-1]
	_run_until(sim, func() -> bool: return not sim.workers_at(fire.id).is_empty(), 2)
	var cook := sim.settler_by_id(sim.workers_at(fire.id)[0])
	check(cook.shift > Shifts.LENGTH / 2, "the shift is only %d ticks" % cook.shift)
	_run_until(sim, func() -> bool: return cook.site != fire.id, 8)
	check(cook.site != fire.id, "the shift never ends")
	check(Shifts.is_off(sim, cook), "they aren't let go")


func test_shifts_starve_nobody() -> void:
	var sim := _with(Defs.COOK_FIRE)
	var one := sim.settlers[0]
	one.hunger = Shifts.WANTING
	check(Food.wants_meal(sim, one), "the hungry don't want to eat")
	check_eq(Food.portion(sim, one), Shifts.WANTING, "what they eat")
	one.site = sim.buildings[-1].id
	one.hunger = Shifts.AT_WORK - 5
	for i in 50:
		one.live(Shifts.hungriest(sim, one))
	check(one.hunger <= Shifts.AT_WORK + 1, "work makes them hungrier than it should")
	one.site = 0
	for i in 50:
		one.live(Shifts.hungriest(sim, one))
	check(one.hunger >= Shifts.AT_WORK + 50, "those with no work don't get hungry")


func test_shifts_board_the_walls() -> void:
	var sim := _with(Defs.BUNKHOUSE)
	var home: Building = sim.buildings[-1]
	check(not Clapboard.may_board(sim, home), "they think of it with no workshop")
	_shop(sim)
	check(Clapboard.may_board(sim, home), "a workshop isn't enough")
	var had := sim.total_stored(B.Good.TIMBER)
	check_eq(sim.apply_command({"type": "board_walls", "id": home.id, "on": true}), "", "beginning")
	check_eq(had - sim.total_stored(B.Good.TIMBER), B.WALL_BOARDS, "the lumber it takes")
	check(not home.boarded, "it is done at once")
	_run_until(sim, func() -> bool: return home.boarded, 40)
	check(home.boarded, "nobody comes to do it")


func test_shifts_carts() -> void:
	var sim := _with(Defs.LUMBER_CAMP)
	var camp: Building = sim.buildings[-1]
	_place(sim, camp.cell + Vector2i(3, 3), Defs.BUNKHOUSE)  # Or nobody would come for a second shift.
	_place(sim, camp.cell + Vector2i(-3, 3), Defs.COOK_FIRE)
	check(sim.apply_command({"type": "build_carts", "id": camp.id, "on": true}) != "", "carts with no workshop")
	_shop(sim)
	var had := sim.total_stored(B.Good.TIMBER)
	check_eq(sim.apply_command({"type": "build_carts", "id": camp.id, "on": true}), "", "beginning")
	check_eq(had - sim.total_stored(B.Good.TIMBER), Carts.COST, "the lumber they take")
	sim.apply_command({"type": "build_carts", "id": camp.id, "on": false})
	check_eq(sim.total_stored(B.Good.TIMBER), had, "all of it back")
	sim.apply_command({"type": "build_carts", "id": camp.id, "on": true})
	_run_until(sim, func() -> bool: return camp.carted, 20)
	check(camp.carted, "nobody builds them")
	var most := [0]
	_run_until(sim, func() -> bool:
		for settler in sim.settlers:
			if settler.site == camp.id and settler.carrying == B.Good.TIMBER:
				most[0] = maxi(most[0], settler.load)
		return most[0] == Carts.HOLDS
	, 15)
	check_eq(most[0], Carts.HOLDS, "the most in a cart")
	check_eq(Dismantling.lumber_back(camp), Carts.COST / 2, "lumber back")
	check(not Orders.lists(sim).any(func(each: Array) -> bool: return each.has(Orders.Order.CLAPBOARD)), "London orders clapboard")
	check_eq(Construction.waits_for(sim, Defs.CLAPBOARD_YARD), Defs.Unlock.LATER, "a clapboard yard")


func test_shifts_saved() -> void:
	var sim := _with(Defs.COOK_FIRE)
	_run(sim, 12)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	_run(sim, 3)
	_run(loaded, 3)
	check(loaded.to_json() == sim.to_json(), "it goes on differently after loading")


func test_shifts_weir() -> void:
	var sim := _with(Defs.FISHING_STAGE)
	var dock: Building = sim.buildings[-1]
	var order := {"type": "build_weir", "id": dock.id, "on": true}
	check(sim.apply_command(order) != "", "a weir that nobody has taught them")
	var net := Fishing.ticks_for_a_barrel(sim)
	sim.apply_command({"type": "dev_learn", "gift": Gifts.Gift.WEIRS})
	check_eq(Fishing.ticks_for_a_barrel(sim), net, "a lesson alone does nothing for the nets")
	var had := sim.total_stored(B.Good.TIMBER)
	check_eq(sim.apply_command(order), "", "beginning")
	check_eq(had - sim.total_stored(B.Good.TIMBER), Weirs.PRICE["lumber"], "the lumber it takes")
	_run_until(sim, func() -> bool: return dock.has_weir, 20)
	check(dock.has_weir and not dock.staking, "nobody builds it")
	_run_until(sim, func() -> bool: return not sim.workers_at(dock.id).is_empty(), 5)
	check(sim.workers_at(dock.id).size() <= B.WEIR_HANDS, "%d work it" % sim.workers_at(dock.id).size())
	var again := Colony.new()
	again.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(again.building_by_id(dock.id).has_weir, "it isn't saved")
	sim.apply_command({"type": "dismantle", "id": dock.id})
	check(not dock.has_weir, "it outlasts the landing")
