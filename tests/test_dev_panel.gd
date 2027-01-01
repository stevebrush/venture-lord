extends "res://tests/test_case.gd"
## The testing controls: what each sort of game has, and that they do what they say.

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const DevPanel := preload("res://scripts/view/dev_panel.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Widgets := preload("res://scripts/view/widgets.gd")

var _panel: DevPanel


func _colony(place: Place) -> Colony:
	var sim := Colony.new()
	sim.setup(1, place)
	sim.needs_off = true
	return sim


func _survival(temper: Place.Temper) -> Colony:
	var place := Place.survival(1)
	place.fighting = true
	place.temper = temper
	return _colony(place)


func _jamestown() -> Colony:
	var place := Place.jamestown()
	place.fighting = true
	return _colony(place)


func _show(sim: Colony) -> void:
	await process_frame
	if _panel != null:
		_panel.free()
	_panel = DevPanel.new()
	_panel.theme = Widgets.make_theme()
	_panel.position = Vector2(12, 52)
	root.add_child(_panel)
	_panel.ordered.connect(func(order: Dictionary) -> void: sim.apply_command(order))
	_panel.show()
	_panel.refresh(sim, false)


func _button(text: String) -> Button:
	for button: Button in _panel.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null


func _is_open(sim: Colony, text: String) -> bool:
	_panel.refresh(sim, false)
	return _button(text) != null and not _button(text).disabled


## The headings, with the rows and buttons under each.
func _text() -> String:
	var said := ""
	for each in _panel.find_children("*", "Control", true, false):
		if each is Label or each is Button:
			said += each.text + "\n"
	return said


func test_each_game_has_its_own() -> void:
	var sim := _jamestown()
	await _show(sim)
	var said := _text()
	var last := -1
	for heading: String in [
		"Testing Jamestown", "Year 1, from May 1607", "The first visit", "The great attack", "Newport sails", "January 1608", "The first supply", "Fire",
		"10 April 1608", "Victory", "Defeat", "The Phoenix", "Year 2, from May 1608", "The second supply", "Year 3, from May 1609", "August 1609", "The third supply",
		"After May 1610", "Gates", "Any year", "People",
	]:
		var at := said.find(heading + "\n")
		check(at > last, "%s, in its place" % heading)
		last = at
	check_eq(DevPanel.SHIPS.size(), Voyages.JAMESTOWN.size(), "a button for each ship")

	await _show(_survival(Place.Temper.AGGRESSIVE))
	said = _text()
	check(said.contains("Testing Survival") and said.contains("Told to go") and said.contains("The first attack"), "aggressive neighbors")
	check(not said.contains("The Phoenix") and not said.contains("Newport") and not said.contains("Chickahominy"), "nothing out of Jamestown")
	var friendly := _survival(Place.Temper.FRIENDLY)
	await _show(friendly)
	said = _text()
	check(said.contains("The first ship") and not said.contains("Told to go") and not said.contains("The first attack"), "friendly ones")
	check(not _is_open(friendly, "The first ship"), "the first ship can't come yet")
	for i in 2:
		_button("The ship sails" if i == 0 else "Next thing now").pressed.emit()
		friendly.tick()
	check(_is_open(friendly, "The first ship") and not _is_open(friendly, "The ship sails"), "until the one that brought them has gone")


func test_it_scrolls() -> void:
	await _show(_jamestown())
	await process_frame
	await process_frame
	var tall := root.get_visible_rect().size.y
	check(_panel.get_global_rect().end.y <= tall, "it goes off the screen: %s of %s" % [_panel.get_global_rect(), tall])
	check(_panel._scroll.get_v_scroll_bar().visible, "there is no scroll bar")


## Each ship can only be called once the one before has gone.
func test_ships_come_in_turn() -> void:
	var sim := _jamestown()
	await _show(sim)
	check(not _is_open(sim, "The first supply"), "not while the ship that brought them is there")
	for i in DevPanel.SHIPS.size():
		var name: String = DevPanel.SHIPS[i]
		var before: String = "Newport sails" if i == 0 else "Next thing now"
		for step in 4:  # Until it is out of sight.
			if sim.ship.at != Ship.At.SEA:
				_button(before).pressed.emit()
				sim.tick()
		check_eq(sim.ship.at, Ship.At.SEA, "the one before %s is gone" % name)
		for other in DevPanel.SHIPS.size():
			check_eq(_is_open(sim, DevPanel.SHIPS[other]), other == i, "%s, before %s" % [DevPanel.SHIPS[other], name])
		_button(name).pressed.emit()
		for step in B.TICKS_PER_DAY * 3:
			if sim.ship.landings.size() == i + 1:
				break
			sim.tick()
		check_eq(sim.ship.landings.size(), i + 1, "%s lands" % name)


func test_the_attack() -> void:
	for sim: Colony in [_jamestown(), _survival(Place.Temper.AGGRESSIVE)]:
		await _show(sim)
		var name := "The great attack" if sim.ship.is_real else "The first attack"
		check(_is_open(sim, name), "it can come")
		_button(name).pressed.emit()
		var fight := sim.war.battle
		check(fight != null and fight.kind == Battle.Kind.ATTACK, "they come")
		check_eq(fight.size, 200 if sim.ship.is_real else 110, "all of them")
		check(not _is_open(sim, name), "and only once")
	var warned := _survival(Place.Temper.AGGRESSIVE)
	await _show(warned)
	_button("Told to go").pressed.emit()
	check(warned.war.next_raid > warned.day() and not _is_open(warned, "Told to go"), "they say so, and will come")
	warned.apply_command({"type": "dev_war", "on": false})
	check_eq(warned.war.temper, Place.Temper.AGGRESSIVE, "they are the same with fighting off")


func test_more_and_fewer_people() -> void:
	var sim := _jamestown()
	await _show(sim)
	var count := sim.settlers.size()
	var spots := Tasks.cells_around(sim, sim.buildings[0].rect(), 900)
	for cell in spots:
		if sim.apply_command({"type": "place_building", "kind": Defs.STOREHOUSE, "cell": cell, "workers": sim.workers_at(0).slice(0, 10), "trees": [] as Array[Vector2i]}) == "":
			break
	var site := sim.buildings.back().id as int
	check_eq(sim.workers_at(site).size(), 10, "some are at work")
	sim.apply_command({"type": "dev_people", "count": 10})
	check(sim.settlers.size() == count + 10 and sim.landed == count + 10, "ten more")
	for i in 3:
		sim.apply_command({"type": "dev_people", "count": -10})
	check(sim.settlers.size() == count - 20 and sim.landed == count - 20, "and thirty fewer")
	check(sim.dead.is_empty() and sim.bodies.is_empty() and sim.deserted.is_empty(), "with nobody dead or run off")
	check_eq(sim.workers_at(site).size(), 10, "the idle went first")
	sim.apply_command({"type": "dev_people", "count": -1000})
	check_eq(sim.settlers.size(), 1, "somebody is always left")
	for i in B.TICKS_PER_DAY:
		sim.tick()
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(again.to_json(), sim.to_json(), "it can be saved")


## Survival, where people choose their own work, hides some of it but not the rest.
func test_it_is_there_in_survival() -> void:
	var sim := _survival(Place.Temper.FRIENDLY)
	sim.picks_work = true
	await _show(sim)
	check(_button("Wear them") == null or _button("Wear them").is_visible_in_tree(), "wearing buildings out")
	var shown := _panel.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.is_visible_in_tree()).size()
	check(shown > 20, "only %d buttons show" % shown)
