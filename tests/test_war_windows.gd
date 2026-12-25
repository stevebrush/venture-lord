extends "res://tests/test_case.gd"
## Fighting as the player meets it: drawing the palisade, the alarm, and the windows that go
## with them, through mouse events.

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Forts := preload("res://scripts/sim/forts.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Main := preload("res://scripts/view/main.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rings := preload("res://tools/rings.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")

var _main: Main


func _init() -> void:
	Main.is_quiet = true


## The game at Jamestown, after the first war is over.
func _open(fighting := true) -> Colony:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.place = Place.jamestown()
	_main.place.fighting = fighting
	_main.game_seed = 1
	root.add_child(_main)
	await _frames(3)
	_main._map.eye.edge_pans = false
	var sim := _main.sim
	sim.needs_off = true
	for order: Dictionary in [
		{"type": "dev_reveal"}, {"type": "dev_boat"}, {"type": "dev_stock", "good": B.Good.TIMBER, "count": 200},
	]:
		sim.apply_command(order)
	sim.neighbors.is_met = true
	sim.neighbors.visits = 2
	sim.neighbors.ticks_left = 90 * B.TICKS_PER_DAY
	if fighting:
		sim.war.quarrel = 0
		sim.war.attacks = 1
		sim.war.is_truce = true
	await _frames(2)
	return sim


func _guard(sim: Colony) -> Building:
	for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 900):
		if sim.apply_command({"type": "place_building", "kind": Defs.GUARDHOUSE, "cell": cell, "workers": sim.workers_at(0).slice(0, 12), "trees": [] as Array[Vector2i]}) == "":
			sim.apply_command({"type": "dev_finish", "id": 0})
			return sim.buildings.back()
	check(false, "nowhere to put a guardhouse")
	return null


func test_drawing_the_palisade() -> void:
	var sim := await _open()
	var made := Rings.round_the_camp(sim)
	var middle := (made.corners[0] + made.corners[2]) / 2
	_main.toggle_build()
	_main._hud.build.choose(Defs.PALISADE)
	await _frames(3)
	check(_main._hud.build._is_offered(Defs.PALISADE), "it can be built once there has been trouble")
	await _click(_main._hud.build.build_button.get_global_rect().get_center())
	check_eq(_main._tool, Hud.Tool.WALL, "what the button starts")
	_main._map.eye.look(_main._map.land.place(Vector2(middle)), 1, 0)
	await _frames(2)
	for i in 3:
		await _click(_main._map.screen_at(made.corners[i]))
	check(_main._plan == null and _main._walls.line.size() == 3, "a corner for each click")
	await _undo()
	check(_main._walls.line.size() == 2 and _main._tool == Hud.Tool.WALL, "the last is taken back")
	check(_labels().contains(" lumber. "), "it says what that would take")
	for i in [2, 3, 0]:
		await _click(_main._map.screen_at(made.corners[i]))
	check(_main._plan != null and _main._plan.corners == made.corners, "it is marked out once it has come round")
	if _main._plan == null:
		_main.queue_free()
		return
	check(_main._hud.window.visible and _main._map.palisade._plan.visible, "with its window, and a picture of it")
	check_eq(_main._hud.window.problem, "", "it can be started")
	check(_labels().contains("Inside"), "the window says what it would hold")
	var gate := _main._plan.gates[0]
	await _click(_main._map.screen_at(gate))
	check(not _main._plan.gates.has(gate), "a click on a gate takes it out")
	if _main._plan.gates.is_empty():
		check(_main._hud.window.problem == Palisade.NEEDS_GATE, "and says so if nobody could get in")
	await _click(_main._map.screen_at(gate))
	check(_main._plan.gates.has(gate) and _main._hud.window.problem == "", "another puts it back")
	check(Palisade.standing(sim).is_empty(), "nothing is started yet")
	await _click(_button("Build here"))
	check_eq(Palisade.standing(sim).size(), 1, "now it is")
	await _frames(3)
	check(not _main._map.palisade._plan.visible, "the picture is gone")
	sim.apply_command({"type": "dev_finish", "id": 0})
	await _frames(3)
	check(Forts.camp(sim) != Forts.OUTSIDE and _main._hud.window.visible, "its window stays open once it is up")

	# A gate, in the wall that stands.
	var wall := Palisade.standing(sim)[0]
	var spot := Colony.NOWHERE
	for post in wall.posts:
		if Palisade.takes_gate(sim, wall, post):
			spot = post
	_main.set_tool(Hud.Tool.BUILD, Defs.GATE)
	_main._place(Defs.GATE, spot)
	await _frames(3)
	check(sim.buildings.back().kind == Defs.GATE and sim.buildings.back().cell == spot, "a gate is begun at once")

	# Two ends, and a double click.
	_main.set_tool(Hud.Tool.WALL, Defs.PALISADE)
	var walls := _main._walls
	check(not walls.press(sim, middle) and not walls.press(sim, middle + Vector2i(4, 1)), "not finished yet")
	check(walls.press(sim, middle + Vector2i(4, 1)) and walls.line.size() == 2, "the same place again finishes it")
	_main.queue_free()
	await _frames(2)


func test_the_alarm() -> void:
	var sim := await _open()
	_guard(sim)
	_main.set_speed(10)
	sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.STORES})
	await _frames(3)
	var window := _main._hud.war
	check(window.visible, "it stops for the governor")
	check_eq(window.choices.keys(), [Battle.Order.SHUT, Battle.Order.MEET, Battle.Order.PAY], "what can be done")
	check_eq(window.choices[Battle.Order.SHUT].text, "Fall back to the houses", "with no palisade")
	check(root.get_visible_rect().encloses(window.panel.get_global_rect()), "it runs off the screen")
	var ticks := sim.war.battle.tick
	await _frames(10)
	check_eq(sim.war.battle.tick, ticks, "nothing happens while it waits")
	await _click(window.choices[Battle.Order.SHUT].get_global_rect().get_center())
	check(not window.visible and sim.war.battle.order == Battle.Order.SHUT, "the order is given")
	check_eq(_main._speed, 1, "it goes on slowly enough to watch")
	await _frames(3)
	check(_main._hud._fight.visible, "a line says how it is going")
	var day := sim.tick_count
	for i in 4000:
		if sim.war.battle == null:
			break
		sim.tick()
	check_eq(sim.tick_count, day, "no time passes in the colony")
	await _frames(3)
	check(window.visible and window.done.visible, "then he says how it ended")
	check(not _main._hud._fight.visible, "and the line is gone")
	await _click(window.done.get_global_rect().get_center())
	check(not window.visible, "it stayed open")
	_main.queue_free()
	await _frames(2)


## Everything that can be said has words for it.
func test_there_are_words_for_it() -> void:
	var sim := await _open()
	for cause: int in War.Cause.values():
		check(WarWords.CAUSES.has(cause) and WarWords.REASONS.has(cause), "cause %d" % cause)
		check(WarWords.notice(sim, {"kind": WarState.Notice.STRANGERS, "cause": cause, "day": 0})["say"] != "", "the warning for %d" % cause)
	for kind: Battle.Kind in [Battle.Kind.ATTACK, Battle.Kind.STORES, Battle.Kind.FIELDS, Battle.Kind.TOWN]:
		for order: Battle.Order in Battle.Order.values():
			for lost: int in [0, 3]:
				var result := {
					"kind": WarState.Notice.RESULT, "fight": kind, "order": order, "size": 20, "down": lost * 2, "dead": ["A Man", "Another"].slice(0, lost),
					"hurt": lost, "barrels": lost, "trampled": lost * 20, "paid": 10 if order == Battle.Order.PAY else 0, "guns": lost,
					"broke": lost > 0, "refused": lost > 0, "target": 0, "day": 0,
				}
				var said := WarWords.notice(sim, result)
				check(said["title"] != "" and said["say"] != "", "how fight %d ended" % kind)
	for cause: int in Settler.Cause.values():
		check(_main.Widgets.CAUSES.has(cause), "a word for sickness %d" % cause)
	sim.settlers[0].sick = 5
	sim.settlers[0].sick_of = Settler.Cause.WOUND
	sim.news_count += 1
	sim.tell({"kind": "sniped", "hurt": 1, "dead": 0})
	sim.tell({"kind": "peace", "name": "Paspahegh"})
	await _frames(3)
	check(_main._hud.news_text().contains("long grass"), "the news of it")
	_main.queue_free()
	await _frames(2)


func test_drill_and_marching() -> void:
	var sim := await _open()
	_main.toggle_explore()
	await _frames(2)
	var cards := _main._hud.explore.war
	check(not cards._marching.is_visible_in_tree(), "nobody marches without a guard")
	var house := _guard(sim)
	await _frames(2)
	check(cards._marching.is_visible_in_tree(), "now they can")
	check(not cards._peace.is_visible_in_tree(), "there is nothing to make peace about")
	sim.war.blood = 30
	sim.copper = 100
	await _frames(2)
	await _click(cards.pay.get_global_rect().get_center())
	check_eq(sim.war.blood, 0, "peace is made")
	sim.neighbors.visit = _main.Neighbors.Visit.AWAY
	sim.neighbors.ticks_left = 90 * B.TICKS_PER_DAY
	await _frames(2)
	await _click(cards.demand.get_global_rect().get_center())
	var party := Exploring.party_to(sim, Expedition.Goal.TOWN)
	check(party != null and party.aim == Expedition.Aim.DEMAND, "they set out")
	_main._close_windows()
	_main.open_building(sim.buildings[0].id)
	await _frames(2)
	var drill := _main._hud.window.drill
	check(not drill.is_visible_in_tree(), "nobody drills at the landing place")
	_main.open_building(house.id)
	await _frames(2)
	check(drill.is_visible_in_tree(), "the switch for drilling")
	await _click(drill.get_global_rect().get_center())
	check(sim.war.drills, "it is kept")
	await _click(drill.get_global_rect().get_center())
	check(not sim.war.drills, "and can be stopped")
	check(_labels().contains("Matchlocks"), "the guardhouse says what arms there are")
	_main.queue_free()
	await _frames(2)


## Whoever is sent to seize corn has their order already, so nobody is asked, but it is shown.
func test_a_fight_in_their_town() -> void:
	var sim := await _open()
	_guard(sim)
	check_eq(sim.apply_command({"type": "march", "aim": Expedition.Aim.SEIZE, "count": 18}), "", "they set out")
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
		if sim.war.battle != null:
			break
	check(sim.war.battle != null and sim.war.battle.order == Battle.Order.STORM, "they fight for it")
	_main.set_speed(10)
	await _frames(2)
	check_eq(_main._speed, 1, "it goes slowly enough to watch")
	check(sim.war.battle.men.all(func(man: Battle.Man) -> bool: return _main._map.boats.seat_of(sim, sim.settler_by_id(man.id)) == null), "nobody is still in the boat")
	_main.queue_free()
	await _frames(2)


## Survival asks what the neighbors are like.
func test_choosing_the_neighbors() -> void:
	var screen: Control = load("res://scenes/start.tscn").instantiate()
	root.add_child(screen)
	await _frames(2)
	screen._show_survival(5)
	await _frames(2)
	for temper: int in [Place.Temper.AGGRESSIVE, Place.Temper.FRIENDLY]:
		screen.tempers[temper].pressed.emit()
		check(screen.temper == temper and screen.tempers[temper].button_pressed, "it is chosen")
		check_eq(screen._about.text, screen.ABOUT_TEMPERS[temper], "and what it means")
	screen.queue_free()
	await _frames(2)


## With it turned off, nothing of it is to be seen.
func test_without_it() -> void:
	var sim := await _open(false)
	_main.toggle_build()
	await _frames(2)
	for kind in Defs.FOR_WAR:
		check(not _main._hud.build._is_offered(kind), "%s is offered" % kind)
	_main.toggle_explore()
	await _frames(2)
	check(not _main._hud.explore.war._marching.visible and not _main._hud.explore.war._peace.visible, "no marching")
	check(WarWords.advice(sim).is_empty(), "nobody speaks of it")
	check(not _main._hud._fight.visible, "no fight")
	_main.queue_free()
	await _frames(2)


func _labels() -> String:
	var text := ""
	for each: Label in _main._hud.find_children("*", "Label", true, false):
		if each.is_visible_in_tree():
			text += each.text + "\n"
	return text


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _click(at: Vector2) -> void:
	await _drag(at, at)


func _drag(from: Vector2, to: Vector2) -> void:
	await _move(from)
	_press(from, true)
	await process_frame
	await _move(to)
	_press(to, false)
	await _frames(2)


## The right button, wherever the mouse is.
func _undo() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.position = root.get_visible_rect().get_center()
	event.pressed = true
	root.push_input(event, true)
	await _frames(2)


func _move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	root.push_input(event, true)
	await process_frame


func _press(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.global_position = at
	event.pressed = pressed
	root.push_input(event, true)


func _button(text: String) -> Vector2:
	for button: Button in _main._hud.find_children("*", "Button", true, false):
		if button.text == text and button.is_visible_in_tree():
			return button.get_global_rect().get_center()
	check(false, "no button says '%s'" % text)
	return Vector2.ZERO
