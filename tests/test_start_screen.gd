extends "res://tests/test_case.gd"
## The start screen, played through the mouse: a scenario, back to the start, and a
## run of Survival.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Place := preload("res://scripts/sim/place.gd")
const Saves := preload("res://scripts/view/saves.gd")
const B := preload("res://scripts/sim/balance.gd")


func test_start_screen() -> void:
	var players := Saves.folder
	Saves.folder = "user://test_start_saves"  # Empty, so there is nothing to carry on.
	var start: Control = load("res://scenes/start.tscn").instantiate()
	root.add_child(start)
	current_scene = start
	await _frames(3)
	check(_find("Survival") != null and _find("Scenarios") != null and _find("Quit") != null, "the buttons on the start screen")
	check(_find("Carry on", true) == null, "there is a game to carry on")

	# Jamestown, from the list of scenarios.
	await _press_button("Scenarios")
	check(_find("Jamestown: The First Winter", false, "Label") != null, "Jamestown isn't in the list")
	await _press_button("Begin")
	await _frames(4)
	var game: Node = current_scene
	check_eq(game.name, "Main", "the scene after Begin")
	check(not game.sim.map.creek.is_empty(), "that isn't Jamestown")

	# It opens on the first page of the journal, with the clock stopped and the ship at anchor.
	check(game._hud.journal.visible and not game._hud.desk.visible, "the opening isn't told")
	check_eq(game._speed, 0, "the speed with the page open")
	await _frames(10)
	check_eq(Calendar.text(game.sim.day()), "8 June 1607", "the day it opens, and stays while the page is open")
	check(game._map.sea.ship.visible and game._map.sea.ship.transparency < 0.01, "the ship isn't at anchor")
	game._hud.journal.go_button.pressed.emit()
	await _frames(4)
	check(not game._hud.journal.visible, "the page didn't close")
	check_eq(game._speed, 1, "the speed once it is read")
	check(game._map.sea.ship.visible, "the ship sailed at once")
	check(not game.opening, "it is still opening")

	# Back to the start screen from the game's menu.
	await _press_button("Menu")
	await _press_button("Main menu")
	if _find("Leave it") != null:
		await _press_button("Leave it")
	await _frames(4)
	check(current_scene != game and current_scene.scene_file_path == "res://scenes/start.tscn", "not back at the start screen")

	# A run of Survival, chosen by its seed.
	await _press_button("Survival")
	var typed: LineEdit = current_scene.find_children("*", "LineEdit", true, false)[0]
	typed.text = "12345"
	await _press_button("Use this seed")
	var run: Place = Place.survival(12345)
	await _press_button("Begin")
	await _frames(4)
	game = current_scene
	check_eq(game.sim.settlers.size(), run.settlers, "settlers in the run")
	check_eq(game.sim.total_food(), run.food, "food in the run")

	# Starting again plays the same sort of run.
	await _press_button("Menu")
	await _press_button("Start again")
	if _find("Start again") != null:
		await _press_button("Start again")
	await _frames(4)
	check(current_scene != game, "it didn't start again")
	check_eq(current_scene.sim.total_food(), run.food, "food after starting again")
	current_scene.queue_free()
	await _frames(2)
	Saves.folder = players


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _find(text: String, starts := false, kind := "Button") -> Control:
	for each: Control in root.find_children("*", kind, true, false):
		var says: String = each.text
		if (says.begins_with(text) if starts else says == text) and each.is_visible_in_tree():
			return each
	return null


## Clicks it with the mouse, as a player would.
func _press_button(text: String) -> void:
	var button := _find(text)
	check(button != null, "no button says '%s'" % text)
	if button == null:
		return
	var at := button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
		await process_frame
	await _frames(3)
