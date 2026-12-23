extends "res://tests/test_colony.gd"
## Turning buildings round as they are placed.

const Burial := preload("res://scripts/sim/burial.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Trading := preload("res://scripts/sim/trading.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_turning_")


## Places one turned round, on an allowed spot near the landing place, and finishes it.
func _turned(sim: Colony, kind: String, facing: int) -> Building:
	var near := sim.map.landing + sim.map.inland() * 9
	var cells := WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(25))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - near).length_squared() < (b - near).length_squared())
	for cell: Vector2i in cells:
		if sim.map.in_bounds(cell) and Construction.placement_problem(sim, kind, cell, false, facing) == "":
			var order := _order(sim, kind, cell)
			order["facing"] = facing
			check_eq(_start_unpaid(sim, order), "", "placing a %s, turned %d" % [kind, facing])
			var building: Building = sim.buildings.back()
			_send(sim, building, [])
			sim.apply_command({"type": "dev_finish", "id": building.id})
			return building
	check(false, "no room for a %s, turned %d" % [kind, facing])
	return null


func test_turning_covers_other_cells() -> void:
	for facing in 4:
		var sim := _colony()
		for kind: String in Defs.CAN_BUILD:
			var size: Vector2i = Defs.DEFS[kind]["size"]
			var plan := Construction.plan_building(sim, kind, Vector2i(60, 60), facing)
			var expected := Vector2i(size.y, size.x) if facing % 2 == 1 else size
			check_eq(plan.rect(), Rect2i(Vector2i(60, 60), expected), "what a %s covers, turned %d" % [kind, facing])
			check_eq(plan.facing, facing if Defs.can_turn(kind) else 0, "how a %s is turned" % kind)
		var chapel := _turned(sim, Defs.CHAPEL, facing)
		check_eq(chapel.facing, facing, "how the chapel was built")
		for cell in WorldMap.cells_in(chapel.rect()):
			check(not sim.map.is_walkable(cell), "people walk through the chapel at %s" % cell)
			check(sim.building_at(cell) == chapel, "the chapel isn't at %s" % cell)
		for cell in sim.map.cells_beside(chapel.rect()):
			check(sim.building_at(cell) != chapel, "the chapel sticks out at %s" % cell)
		var loaded := Colony.new()
		loaded.from_dict(JSON.parse_string(sim.to_json()))
		check_eq(loaded.building_by_id(chapel.id).rect(), chapel.rect(), "what it covers after loading")
		check_eq(loaded.to_json(), sim.to_json(), "after loading")


## Turning one has to fit the way it is turned, and not only the way it is drawn.
func test_turning_needs_room() -> void:
	var sim := _colony()
	var house := _turned(sim, Defs.BUNKHOUSE, 0)
	var beside := house.cell + Vector2i(1, -2)  # Long, it would be clear of the house. Turned, it isn't.
	check(Construction.placement_problem(sim, Defs.BUNKHOUSE, beside) != "Something is already there.", "long, it is in the way")
	check_eq(Construction.placement_problem(sim, Defs.BUNKHOUSE, beside, false, 1), "Something is already there.", "turned")
	# Nonsense comes round again.
	check_eq(Construction.plan_building(sim, Defs.BUNKHOUSE, beside, 7).facing, 3, "turned seven times")


## What stands before a building goes round with it.
func test_turning_the_front() -> void:
	var fronts := [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]
	for facing in 4:
		var sim := _colony()
		var front: Vector2 = fronts[facing]
		var store := _turned(sim, Defs.STOREHOUSE, facing)
		check_eq(store.turned_round(Vector2(0, 1)), front, "the way it faces, turned %d" % facing)
		var ahead := sim.map.cells_beside(store.rect()).filter(func(cell: Vector2i) -> bool: return store.is_beyond(cell, Vector2(0, 1)))
		check(ahead.size() >= 3 and ahead.all(func(cell: Vector2i) -> bool: return (Vector2(cell) - store.middle()).dot(front) > 1.0), "what is before it, turned %d: %s" % [facing, ahead])
		var house := _turned(sim, Defs.WATCH_HOUSE, facing)
		var thief := sim.settlers[0]
		Discipline._lead_to_stocks(sim, thief, house)
		var can_stand := sim.map.cells_beside(house.rect()).any(func(cell: Vector2i) -> bool:  # Not if trees fill it.
			return house.is_beyond(cell, Vector2(0, 1)) and sim.map.is_walkable(cell) and sim.map.reachable(thief.cell(), cell)
		)
		if can_stand:
			check(house.is_beyond(thief.path[-1], Vector2(0, 1)), "the thief isn't taken to the front, turned %d" % facing)
		# Each grave has a place of its own, inside.
		var yard := _turned(sim, Defs.GRAVEYARD, facing)
		var dug := {}
		for i in 9:
			yard.graves = i
			dug[Burial._grave_for(yard)] = true
		check(dug.size() == 9 and dug.keys().all(func(cell: Vector2i) -> bool: return yard.rect().has_point(cell)), "graves, turned %d: %s" % [facing, dug.keys()])


## People can work, sleep and carry at buildings turned any way.
func test_turning_and_using_them() -> void:
	for facing in 4:
		var sim := _hungry_colony()
		sim.apply_command({"type": "dev_unlock", "on": true})
		sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
		_turned(sim, Defs.WELL, facing)
		var kitchen := _turned(sim, Defs.KITCHEN, facing)
		var house := _turned(sim, Defs.BUNKHOUSE, facing)
		var store := _turned(sim, Defs.STOREHOUSE, facing)
		_staff(sim, kitchen, 4)
		_staff(sim, sim.buildings[0], 12)
		_run(sim, 4)
		check(sim.barrels_cooked > 0, "nothing cooked, turned %d" % facing)
		check(store.food() > 20, "only %d barrels stored, turned %d" % [store.food(), facing])
		check(sim.settlers.any(func(each: Settler) -> bool: return each.home == house.id), "nobody lives in the bunkhouse, turned %d" % facing)
