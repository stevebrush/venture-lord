extends "res://tests/test_colony.gd"
## The lists of what people do and think, where they choose their own work.

const Faces := preload("res://scripts/view/faces.gd")
const PeopleWindow := preload("res://scripts/view/people_window.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_window_")


func test_window_groups() -> void:
	var sim := _colony()
	sim.picks_work = true
	_run(sim, 2)
	sim.settlers[0].sick = 5
	var window := PeopleWindow.new()
	root.add_child(window)
	window.open(sim)
	check_eq(window._rows.size(), sim.settlers.size(), "people listed")
	check(not window._filter_buttons[PeopleWindow.Filter.HUNGRY].visible, "a list that the groups replace")
	window._filter_buttons[PeopleWindow.Filter.DOING].pressed.emit()
	var total := 0
	for group in window._groups():
		total += group["looks"].size()
	check_eq(total, sim.settlers.size(), "everyone does one thing")
	check_eq(window._crowds.rows.size(), window._groups().size(), "a line for each")
	var first: Dictionary = window._groups()[0]
	window._crowds.chosen.emit(first["what"])
	check_eq(window._rows.size(), first["looks"].size(), "those who do it")
	window._filter_buttons[PeopleWindow.Filter.THOUGHTS].pressed.emit()
	check(window._crowds != null and window._groups().any(func(each: Dictionary) -> bool: return each["looks"].has(Faces.Look.SICK)), "nobody sick has anything to say")
	window.queue_free()
