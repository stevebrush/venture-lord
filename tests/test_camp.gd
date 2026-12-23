extends "res://tests/test_colony.gd"
## Tents for those without a roof, builders in line, and moving goods with everyone.

const Camp := preload("res://scripts/sim/camp.gd")
const Health := preload("res://scripts/sim/health.gd")


## Only its own tests: the rest are run with the script this extends.
func _runs(method_name: String) -> bool:
	return get_script().get_script_method_list().any(func(each: Dictionary) -> bool: return each["name"] == method_name) and not get_script().get_base_script().get_script_method_list().any(func(each: Dictionary) -> bool: return each["name"] == method_name)


func test_tents_hold_everyone_without_a_roof() -> void:
	var sim := _colony()
	_run(sim, 4)
	var tents := Camp.tents(sim)
	check_eq(tents.size(), 20, "tents for 100 people")
	var inside := {}
	for cell in tents:
		check(sim.map.is_walkable(cell) and sim.building_at(cell) == null, "a tent stands on something")
		for id: int in tents[cell]:
			inside[id] = true
	check_eq(inside.size(), 100, "people with a tent")
	var seen := sim.settlers.filter(func(each: Settler) -> bool: return not Camp.is_inside(sim, each, tents))
	check(seen.size() < 25, "%d of 100 idle people are standing about" % seen.size())

	var house := _place(sim, sim.map.landing + sim.map.inland() * 14, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_run(sim, 2)
	check_eq(Camp.tents(sim).size(), 14, "tents once 30 have a roof")


func test_nothing_is_kept_from_being_built_by_a_tent() -> void:
	var sim := _colony()
	_run(sim, 1)
	var fire := _place(sim, sim.map.landing + sim.map.inland() * 4, Defs.COOK_FIRE)
	for cell in Camp.tents(sim):
		check(not fire.rect().grow(1).has_point(cell), "a tent stands in the way of the fire")


func test_builders_line_the_border() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_weather", "hold": 1})
	var store := _place(sim, sim.map.landing + sim.map.inland() * 14)
	_staff(sim, store, 40)
	_supply(sim, store)
	_run(sim, 2.5)
	var by_cell := {}
	for settler in sim.settlers:
		if settler.task == Settler.Task.BUILD and settler.path.is_empty():
			by_cell[settler.cell()] = by_cell.get(settler.cell(), 0) + 1
	var border := sim.map.cells_beside(store.rect())
	check(by_cell.size() >= border.size() - 2, "they stand in %d of %d cells" % [by_cell.size(), border.size()])
	for cell: Vector2i in by_cell:
		check(border.has(cell), "someone builds from %s, away from the wall" % cell)
		check(by_cell[cell] <= ceili(40.0 / border.size()), "%d are crowded into one cell" % by_cell[cell])


## Winter nights sicken whoever has no roof, and nobody else. Summer ones do no harm.
func test_sleeping_out_in_the_cold() -> void:
	var sim := _colony()
	var out := sim.settlers[0]
	var housed := sim.settlers[1]
	var away := sim.settlers[2]
	var house := _place(sim, sim.map.landing + sim.map.inland() * 12, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	for when: Array in [["July", 75, 0], ["January", 260, B.COLD[0]]]:
		sim.tick_count = when[1] * B.TICKS_PER_DAY
		for settler in [out, housed, away]:
			settler.tainted = 0
			settler.home = 0
		housed.home = house.id
		away.site = -1  # Exploring: their food and care are paid for.
		for settler in [out, housed, away]:
			Health.update_health(sim, settler)
		check_eq(out.tainted, when[2], "what a night outside in %s does" % when[0])
		check_eq([housed.tainted, away.tainted], [0, 0], "what it does to those with a roof, or away, in %s" % when[0])
	# Night after night, it is enough to make them sick.
	var tainted := 0
	for night in 60:
		tainted = tainted * B.TAINT_LASTS / 100 + B.COLD[0]
	check(tainted > B.SICKENS_AT, "two months of January come to %d" % tainted)


func test_everyone_idle_moves_the_food() -> void:
	var sim := _colony()
	check(sim.apply_command({"type": "move_goods", "id": sim.buildings[0].id}) != "", "they were sent with no storehouse")
	_finished_storehouse(sim, sim.map.landing + sim.map.inland() * 14)
	sim.settlers[3].sick = 500
	var before := sim.buildings[0].fresh()
	check_eq(sim.apply_command({"type": "move_goods", "id": sim.buildings[0].id}), "", "sending them")
	check_eq(sim.workers_at(sim.buildings[0].id).size(), 99, "people sent")
	check_eq(sim.settlers[3].site, 0, "where the sick one is sent")
	_run(sim, 2)
	check(sim.buildings[0].fresh() < before / 4, "%d of %d barrels are still there" % [sim.buildings[0].fresh(), before])
	check(sim.apply_command({"type": "move_goods", "id": -5}) != "", "somewhere that isn't there")
