extends "res://tests/test_case.gd"
## Fighting as the player meets it: drawing the palisade, the alarm, and the windows that go
## with them, through mouse events.

const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Main := preload("res://scripts/view/main.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Town := preload("res://scripts/sim/town.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rings := preload("res://tools/rings.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const War := preload("res://scripts/sim/war.gd")
const WallMenu := preload("res://scripts/view/wall_menu.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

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


## A palisade round the camp, with so many men at each bulwark.
func _guard(sim: Colony, men := 2) -> Building:
	var made := Rings.round_the_camp(sim)
	var why := sim.apply_command({
		"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": sim.workers_at(0).slice(0, 10),
	})
	check_eq(why, "", "a palisade is begun")
	sim.apply_command({"type": "dev_finish", "id": 0})
	for bulwark in Militia.bulwarks(sim):
		var free := sim.workers_at(0).filter(func(id: int) -> bool: return Militia.can_fight(sim.settler_by_id(id)))
		check_eq(sim.apply_command({"type": "send_workers", "id": bulwark.id, "workers": free.slice(0, men)}), "", "men are sent to it")
	return Palisade.standing(sim)[0]


func test_drawing_the_palisade() -> void:
	var sim := await _open()
	var made := Rings.round_the_camp(sim)
	var line := made.corners
	var middle := (line[0] + line[-1]) / 2
	_main.toggle_build()
	_main._hud.build.choose(Defs.PALISADE)
	await _frames(3)
	check(_main._hud.build._is_offered(Defs.PALISADE), "it can be built once there has been trouble")
	await _click(_main._hud.build.build_button.get_global_rect().get_center())
	check(_main._tool == Hud.Tool.WALL and _main._hud.palisade.visible, "it has a window of its own")
	_main._map.eye.look(_main._map.land.place(Vector2(middle)), 1, 0)
	await _frames(2)
	var walls := _main._walls
	for i in 3:
		await _click(_main._map.screen_at(line[i]))
	check_eq(walls.corners, line.slice(0, 3), "a corner for each click")
	await _undo()
	check(walls.corners.size() == 2 and walls.doing == WallTool.Doing.DRAWING, "the last is taken back")
	for i in range(2, line.size()):
		await _click(_main._map.screen_at(line[i]))
	_key(KEY_ESCAPE)
	await _frames(2)
	check(walls.doing == WallTool.Doing.LOOKING and _main._hud.palisade.visible, "Escape ends the drawing and not the window")
	check_eq(walls.corners, line, "all of it is there")
	check(Palisade.standing(sim).is_empty(), "nothing is started yet")

	# A corner, and what can be done with it.
	var menu := _main._hud.wall_menu
	check_eq(walls.made.bulwarks.size(), Dictionary(line.reduce(func(all: Dictionary, each: Vector2i) -> Dictionary:
		all[each] = true
		return all, {})).size(), "a bulwark at each corner")
	await _click(_main._map.screen_at(line[1]))
	check(menu.visible and menu.buttons[WallMenu.What.MOVE].visible and not menu.buttons[WallMenu.What.GATE].visible, "a click on a corner asks what to do with it")
	menu.hide()
	check(_labels().contains("2 at"), "it says how many men that takes")
	var bare := Palisade.stretches(walls.made, walls.covered).filter(func(each: Dictionary) -> bool: return each["covered"]).size()
	check(bare > 0 and _main._map.signs.count("wall_safe") == bare, "the signs show what they protect")

	# Moving it.
	var from := walls.corners[1]
	var to := from + Vector2i(sim.map.inland()) * 2
	await _drag(_main._map.screen_at(from), _main._map.screen_at(to))
	check(walls.corners[1] == to and walls.made.bulwarks.has(to) and not walls.made.bulwarks.has(from), "it is dragged, and its bulwark with it")
	check(walls.doing == WallTool.Doing.LOOKING and not menu.visible, "and left there")
	await _click(_main._map.screen_at(to))
	await _click(menu.buttons[WallMenu.What.MOVE].get_global_rect().get_center())
	check_eq(walls.doing, WallTool.Doing.MOVING, "it follows the mouse")
	await _move(_main._map.screen_at(from))
	await _frames(2)
	check_eq(walls.corners[1], from, "to wherever that is")
	_key(KEY_ESCAPE)
	await _frames(2)
	check(walls.corners[1] == to and walls.made.bulwarks.has(to), "Escape puts it back")
	await _drag(_main._map.screen_at(to), _main._map.screen_at(from))

	# A gate.
	for gate in walls.gates.duplicate():
		walls.turn_gate(sim, gate)
	var spot := Palisade.gate_near(sim, walls.made, (line[1] + line[2]) / 2, 5.0)
	await _click(_main._map.screen_at(spot))
	await _click(menu.buttons[WallMenu.What.GATE].get_global_rect().get_center())
	check_eq(walls.gates.size(), 1, "a gate is put in")
	await _click(_main._map.screen_at(walls.gates[0]))
	check_eq(menu.buttons[WallMenu.What.GATE].text, "Take out the gate", "and can be taken out")
	_key(KEY_ESCAPE)
	await _frames(2)
	check(not menu.visible and _main._tool == Hud.Tool.WALL, "Escape closes the menu first")

	# It is kept while something else is done.
	var kept := walls.corners.duplicate()
	_key(KEY_ESCAPE)
	await _frames(2)
	check(_main._tool == Hud.Tool.LOOK and not _main._hud.palisade.visible, "and then the window")
	check(not _main._map.palisade.is_planning(), "the picture is gone")
	_main._choose_place_for(Defs.PALISADE)
	await _frames(2)
	check(walls.corners == kept and walls.gates.size() == 1 and walls.made.bulwarks.size() >= 2, "it is still there")

	# Building it, with far too little lumber.
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": -235})
	await _frames(2)
	check(_labels().contains("as it comes in"), "it says that there isn't enough")
	check_eq(walls.problem, "", "nothing is in its way")
	await _click(_button("Build it"))
	check_eq(Palisade.standing(sim).size(), 1, "it is begun all the same")
	await _frames(3)
	var wall := Palisade.standing(sim)[0]
	check(_main._hud.window.visible and _main._hud.window._building == wall and walls.corners.is_empty(), "its own window opens")
	check(not sim.workers_at(wall.id).is_empty(), "people were sent")
	sim.apply_command({"type": "dev_finish", "id": 0})
	await _frames(3)
	check(Approach.is_walled(sim) and _main._hud.window.visible, "its window stays open once it is up")
	check(_labels().contains("Raiders can walk to") and _labels().contains("Nothing, once the gates are shut"), "it says that they can walk to nothing")
	check(_main._map.signs.count("people") == Militia.bulwarks(sim).size(), "each bulwark asks for men")
	_main.open_building(Militia.bulwarks(sim)[0].id)
	await _frames(2)
	check(_labels().contains("Matchlocks") and _labels().contains("Nothing, with nobody here"), "a bulwark's window says what it is short of")

	# Changing it.
	await _click(_button("Change the wall"))
	check(_main._tool == Hud.Tool.WALL and walls.edits == wall.id and walls.corners == wall.corners, "it can be drawn again")
	check(_main._map.palisade.hidden == wall.id, "in place of the real one")
	check(_main._hud.palisade.build.disabled, "there is nothing to change yet")
	for step: Vector2i in [Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		walls.take_corner(1)
		walls.hover(sim, line[1] + step)
		if walls.problem == "":
			break
		walls.drop_corner()
	walls.set_corner()
	await _frames(2)
	check(not _main._hud.palisade.build.disabled and _labels().contains("has to come down"), "now there is: %s" % walls.problem)
	await _click(_button("Make the changes"))
	await _frames(2)
	check(not wall.done and not wall.falling.is_empty() and not wall.bulwarks.has(line[1]), "that is done to it")
	check_eq(_main._map.palisade.hidden, 0, "and it is drawn as it is again")
	_main.queue_free()
	await _frames(2)


## Nothing happens, and nobody interrupts, while the player plans.
func test_everything_waits_while_building() -> void:
	var sim := await _open()
	_main.set_speed(10)
	await _frames(10)
	check(sim.tick_count > 0, "time goes by")
	_main.toggle_build()
	await _frames(2)
	var opened := sim.tick_count
	await _frames(10)
	check(_main._hud.build.visible and sim.tick_count > opened, "the clock stops while the Build window is only open")
	_main._hud.build.hide()
	for plans: Callable in [func() -> void: _main.set_tool(Hud.Tool.WALL, Defs.PALISADE), func() -> void: _main.set_tool(Hud.Tool.BUILD, Defs.STOREHOUSE)]:
		plans.call()
		await _frames(2)
		var began := sim.tick_count
		sim.ship.landings.append({"day": sim.day(), "met": [], "missed": [], "food": 0, "people": 0, "wives": 0})  # Which would stop the game.
		await _frames(10)
		check_eq(sim.tick_count, began, "the clock while planning")
		check(not _main._hud.is_telling() and _main._hud._speed_buttons[1].disabled, "the player is interrupted")
		sim.ship.landings.pop_back()
		_main._hud.build.hide()
		_main.put_tool_away()
		await _frames(10)
		check(sim.tick_count > began and not _main._hud._speed_buttons[1].disabled, "it goes on afterwards")
	_main.queue_free()
	await _frames(2)


## Builders are drawn by the part that they are at, however long the wall is.
func test_builders_stand_at_the_wall() -> void:
	var sim := await _open()
	var made := Rings.round_the_camp(sim)
	sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": sim.workers_at(0).slice(0, 30)})
	_main.set_speed(10)
	var seen := 0
	var worst := 0.0
	for i in 1500:
		if seen > 300:
			break
		await _frames(1)
		for settler in sim.settlers:
			if settler.task == Settler.Task.BUILD and settler.path.is_empty():
				seen += 1
				worst = maxf(worst, _main._map.people._toward_site(sim, settler).length())
	check(seen > 0 and worst < 1.5, "of %d builders, one leans %.1f cells toward the wall" % [seen, worst])
	_main.queue_free()
	await _frames(2)


## One stretch of wall that goes round nothing, with a bulwark at each end. A click anywhere on one
## of those, from any side, is for it and not for the wall.
func test_choosing_a_bulwark() -> void:
	var sim := await _open()
	var ends: Array[Vector2i] = []
	for cell in Tasks.cells_around(sim, Rect2i(sim.map.landing + Vector2i(sim.map.inland()) * 8, Vector2i.ONE), 200):
		for way: Vector2i in [Vector2i(0, 9), Vector2i(9, 0)]:
			var line: Array[Vector2i] = [cell, cell + way]
			if ends.is_empty() and WorldMap.cells_in(Rect2i(cell, way + Vector2i.ONE).grow(2)).all(func(each: Vector2i) -> bool: return sim.building_at(each) == null) \
					and Palisade.wrong(sim, Palisade.plan(sim, line, [] as Array[Vector2i], line)).is_empty():
				ends = line
	check(not ends.is_empty(), "there is room for it")
	check_eq(sim.apply_command({
		"type": "raise_palisade", "corners": ends, "gates": [] as Array[Vector2i], "bulwarks": ends, "workers": sim.workers_at(0).slice(0, 10),
	}), "", "it is begun")
	sim.apply_command({"type": "dev_finish", "id": 0})
	var wall := Palisade.standing(sim)[0]
	check_eq(Militia.bulwarks(sim).size(), 2, "there are two bulwarks")
	var map := _main._map
	var middle := (ends[0] + ends[1]) / 2
	for side in 4:
		map.eye.look(map.land.place(Vector2(middle)), 1, side)
		await _frames(2)
		for bulwark in Militia.bulwarks(sim):
			var foot := map.land.place(Vector2(bulwark.cell))
			for up: float in [0.0, 0.55, 1.0]:
				_main.open_building(0)
				await _click(map.eye.unproject_position(foot + Vector3.UP * up))
				check_eq(_main._selected, bulwark.id, "side %d, %s up the bulwark at %s" % [side, up, bulwark.cell])
		_main.open_building(0)
		await _click(map.screen_at(Vector2(middle)))
		check_eq(_main._selected, wall.id, "the wall between them is the wall")
	_main.open_building(0)
	await _click(map.screen_at(Vector2(ends[0])))
	await _click(_button("Choose workers"))
	check(_main._hud.window.is_choosing_workers(), "men can be sent to it")
	_main.queue_free()
	await _frames(2)


## All that the tool knows, without the map.
func test_going_right_round() -> void:
	var sim := await _open()
	var walls := WallTool.new()
	var at := Colony.NOWHERE
	for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 3000):
		if WorldMap.cells_in(Rect2i(cell, Vector2i.ONE * 11)).all(func(each: Vector2i) -> bool: return sim.map.is_walkable(each) and not sim.map.is_water(each) and sim.building_at(each) == null):
			at = cell + Vector2i.ONE
			break
	check(at != Colony.NOWHERE, "there is open ground")
	for cell in WorldMap.cells_in(Rect2i(at, Vector2i.ONE * 9)):
		if sim.map.trees.has(cell):
			sim.map.fell_tree(cell)
	walls.open(sim)
	for step: Vector2i in [Vector2i.ZERO, Vector2i(8, 0), Vector2i(8, 8), Vector2i(0, 8), Vector2i(1, 0)]:
		walls.press(sim, at + step)
	check(walls.is_round() and walls.doing == WallTool.Doing.LOOKING, "it closes on the first corner")
	walls.take_corner(0)
	walls.hover(sim, at + Vector2i(1, 1))
	walls.set_corner()
	check(walls.corners[0] == at + Vector2i(1, 1) and walls.corners[-1] == walls.corners[0], "the first corner is the last too")
	check(walls.made.bulwarks.has(at + Vector2i(1, 1)) and not walls.made.bulwarks.has(at), "its bulwark goes with it")
	check_eq(walls.add_corner(sim, at + Vector2i(8, 4)), 2, "one more")
	walls.remove_corner(sim, 0)
	check(walls.is_round() and walls.corners.size() == 5 and walls.made.bulwarks.size() == 4, "one less")
	for i in 3:
		walls.remove_corner(sim, 1)
	check(walls.corners.size() < 4 and not walls.is_round(), "too few to go round")
	walls.clear()
	walls.open(sim)
	walls.press(sim, at)
	walls.press(sim, at + Vector2i(6, 0))
	walls.press(sim, at + Vector2i(6, 0))
	check(walls.doing == WallTool.Doing.LOOKING and walls.corners.size() == 2, "a double click ends it")
	_main.queue_free()
	await _frames(2)


func test_the_alarm() -> void:
	var sim := await _open()
	_main.set_speed(10)
	_main._send_raid(30, Vector2i.ZERO)
	await _frames(3)
	var window := _main._hud.war
	check(not window.visible and sim.war.battle.order == Battle.Order.SHUT, "somebody is asked what to do")
	check(_main._hud.news_text().contains("Raiders"), "nobody hears of it: %s" % _main._hud.news_text())
	var ticks := sim.war.battle.tick
	await _frames(10)
	check(sim.war.battle.tick > ticks, "it goes on by itself")
	check_eq(_main._speed, 1, "it goes on slowly enough to watch")
	await _frames(3)
	check(_main._hud._fight.visible, "a line says how it is going")
	var day := sim.tick_count
	for i in 4000:
		if sim.war.battle == null:
			break
		sim.tick()
	check_eq(sim.tick_count, day, "no time passes in the colony")
	while sim.war.leaving != null and sim.tick_count < day + 4000:  # They run off first.
		sim.tick()
	await _frames(3)
	check(window.visible and window.done.visible, "then he says how it ended")
	check(not _main._hud._fight.visible, "and the line is gone")
	await _click(window.done.get_global_rect().get_center())
	await _frames(2)
	check(window.visible and window.building.visible and window._build == Defs.WATCHTOWER, "nobody thinks of a watchtower")
	await _click(window.done.get_global_rect().get_center())
	check(not window.visible, "it stayed open")
	_main.queue_free()
	await _frames(2)


## Raiders who have set something alight are gone before the player is asked what to save from it.
func test_a_fire_that_raiders_set() -> void:
	var sim := await _open()
	var spots := Tasks.cells_around(sim, sim.buildings[0].rect(), 900)
	for i in 2:
		for cell in spots:
			if sim.apply_command({"type": "place_building", "kind": Defs.BUNKHOUSE, "cell": cell, "workers": sim.workers_at(0).slice(0, 12), "trees": [] as Array[Vector2i]}) == "":
				break
	sim.apply_command({"type": "dev_finish", "id": 0})
	Fire.start_raid(sim, [sim.buildings.back().id])
	_main.set_speed(1)
	await _frames(3)
	check(_main._hud.fire.visible, "the player is asked")
	check_eq(_main._fire_seen, sim.fire["began"], "and only once")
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
					"hurt": lost, "barrels": lost, "trampled": lost * 20, "guns": lost,
					"lit": lost / 2, "forced": lost / 3, "by_water": lost > 0, "barred": lost == 0, "over": lost, "back": lost > 0,
					"broke": lost > 0, "target": 0, "day": 0,
					"burned": lost == 0 and kind == Battle.Kind.TOWN, "came_to_burn": lost == 0, "left": lost == 0, "revenge": kind == Battle.Kind.ATTACK and lost == 0,
				}
				var said := WarWords.notice(sim, result)
				check(said["title"] != "" and said["say"] != "", "how fight %d ended" % kind)
	for kind: WarState.Notice in [WarState.Notice.BROKE_WORD, WarState.Notice.LEFT, WarState.Notice.FRIENDS]:
		check(WarWords.notice(sim, {"kind": kind, "day": 0})["say"] != "", "notice %d" % kind)
	for cause in Patience.GROWTH:
		check(WarWords.COMPLAINTS.has(cause), "a complaint for %d" % cause)
	for cause: int in Settler.Cause.values():
		check(_main.Widgets.CAUSES.has(cause), "a word for sickness %d" % cause)
	sim.settlers[0].sick = 5
	sim.settlers[0].sick_of = Settler.Cause.WOUND
	sim.news_count += 1
	sim.tell({"kind": "sniped", "hurt": 1, "dead": 0})
	sim.tell({"kind": "peace", "name": "Paspahegh"})
	for asks: int in Patience.Asks.values():
		sim.tell({"kind": "word_kept", "name": "Paspahegh", "asks": asks})
	sim.tell({"kind": "town_rebuilt", "name": "Paspahegh"})
	await _frames(3)
	check(_main._hud.news_text().contains("long grass"), "the news of it")
	_main.queue_free()
	await _frames(2)


func test_drill_and_marching() -> void:
	var sim := await _open()
	_main.toggle_explore()
	await _frames(2)
	var cards := _main._hud.explore.war
	check(not cards._marching.is_visible_in_tree(), "nobody marches without a bulwark")
	_guard(sim, 4)
	await _frames(2)
	check(cards._marching.is_visible_in_tree(), "now they can")
	check(not cards._peace.is_visible_in_tree(), "there is nothing to make peace about")
	sim.war.blood = 30
	sim.copper = 100
	await _frames(2)
	check(cards._peace.is_visible_in_tree(), "now there is")
	sim.war.blood = 0
	sim.neighbors.visit = _main.Neighbors.Visit.AWAY
	sim.neighbors.ticks_left = 90 * B.TICKS_PER_DAY
	await _frames(2)
	await _click(cards.demand.get_global_rect().get_center())
	var party := Exploring.party_to(sim, Expedition.Goal.TOWN)
	check(party != null and party.aim == Expedition.Aim.DEMAND, "they set out")
	_main._close_windows()
	_main.toggle_desk()
	await _frames(2)
	var desk := _main._hud.desk
	check(not desk.switches["drill"].disabled, "the switch for drilling")
	desk.switches["drill"].button_pressed = true
	check(sim.war.drills, "it is kept")
	await _frames(2)
	desk.switches["drill"].button_pressed = false
	check(not sim.war.drills, "and can be stopped")
	_main.queue_free()
	await _frames(2)


## They go to the town under a white flag, and the game stops for the governor to say what to offer.
func test_talks() -> void:
	var sim := await _open()
	sim.war.is_truce = false
	sim.war.notice(WarState.Notice.TALKS, sim.day())
	_main.set_speed(1)
	await _frames(3)
	var window := _main._hud.war
	check(window.visible and window.building.visible, "an adviser brings it up")
	await _click(window.done.get_global_rect().get_center())
	_main.toggle_explore()
	await _frames(2)
	await _click(_main._hud.explore.war.send.get_global_rect().get_center())
	check(sim.parties.size() == 1 and sim.parties[0].aim == Expedition.Aim.PEACE, "they set out")
	_main._close_windows()
	for i in 30 * B.TICKS_PER_DAY:
		if War.talks(sim) != null:
			break
		sim.tick()
	await _frames(3)
	check_eq(window.choices.keys(), [War.Terms.COPPER, War.Terms.HALF, War.Terms.WORD, -1], "what can be offered")
	check(root.get_visible_rect().encloses(window.panel.get_global_rect()), "it runs off the screen")
	await _click(window.choices[War.Terms.WORD].get_global_rect().get_center())
	check(not window.visible and not War.is_at_war(sim) and not sim.war.word.is_empty(), "there is peace")
	_main.queue_free()
	await _frames(2)


## Whoever is sent to seize corn has their order already, so nobody is asked, but it is shown.
func test_a_fight_in_their_town() -> void:
	var sim := await _open()
	_guard(sim, 4)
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


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)


## They come with a demand, and the game waits for the governor's answer.
func test_a_demand() -> void:
	var sim := await _open()
	var window := _main._hud.war
	sim.trees_felled = 800
	sim.copper = 0
	sim.apply_command({"type": "dev_demand"})
	_main.set_speed(5)
	await _frames(3)
	check(window.visible, "it stops for them")
	check(window._words.text.contains("axes") and window._who.text.contains("Okaning"), "it says '%s' %s" % [window._words.text, window._who.text])
	check_eq(window.choices.keys(), Patience.Answer.values(), "what can be said")
	check(window.choices[Patience.Answer.PAY].disabled, "there is no copper")
	check(root.get_visible_rect().encloses(window.panel.get_global_rect()), "it runs off the screen")
	var ticks := sim.tick_count
	await _frames(10)
	check_eq(sim.tick_count, ticks, "nothing happens while it waits")
	await _click(window.choices[Patience.Answer.AGREE].get_global_rect().get_center())
	check(not window.visible and not sim.war.word.is_empty(), "the word is given")
	_main.set_speed(0)
	var explore := _main._hud.explore
	_main.toggle_explore()
	explore._tab = explore.Tab.NEIGHBORS
	await _frames(3)
	check(explore._about_neighbors().any(func(row: Dictionary) -> bool: return row["heading"] == "Your word"), "it can be looked up")
	check(explore._history.visible, "what became of the Paspahegh")
	# A plan that would break it says so.
	_main._hud.window._sim = sim
	_main._hud.window._building = sim.buildings[0]
	var plan := Building.new()
	plan.kind = Defs.FIELD
	plan.cell = sim.map.landing
	_main._hud.window._building = plan
	check(_main._hud.window._plan_rows().any(func(row: Dictionary) -> bool: return row["heading"] == "Your word"), "the plan of a field says so")
	_main.queue_free()
	await _frames(2)


## The party stands before the town, and the governor can still think better of it.
func test_burning_their_town() -> void:
	var sim := await _open()
	_guard(sim, 5)
	sim.war.fighters = 14
	sim.neighbors.visit = _main.Neighbors.Visit.AWAY
	_main.toggle_explore()
	await _frames(2)
	var cards := _main._hud.explore.war
	cards._count = 18
	await _frames(2)
	await _click(cards.burn.get_global_rect().get_center())
	var party := Exploring.party_to(sim, Expedition.Goal.TOWN)
	check(party != null and party.aim == Expedition.Aim.BURN, "they set out to burn it")
	_main._close_windows()
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
		if sim.war.battle != null:
			break
	await _frames(3)
	var window := _main._hud.war
	check(window.visible and window.choices.keys() == [Battle.Order.STORM, Battle.Order.LEAVE], "it stops there")
	check_eq(window.choices[Battle.Order.STORM].text, "Burn the town", "what is to be done")
	await _click(window.choices[Battle.Order.STORM].get_global_rect().get_center())
	for i in 4000:
		if sim.war.battle == null:
			break
		sim.tick()
	check(Town.is_gone(sim), "they have left")
	await _frames(3)
	check_eq(window._title.text, "Their town is burned", "how it ended")
	await _click(window.done.get_global_rect().get_center())
	await _frames(2)
	check(not window.visible and sim.war.notices.back()["kind"] == WarState.Notice.LEFT, "the game stops again to say what came of it")
	check(not _main._map.journeys.smoke.visible, "the smoke is gone")
	_main.toggle_explore()
	_main._hud.explore._tab = _main._hud.explore.Tab.NEIGHBORS
	await _frames(3)
	check(not cards._marching.is_visible_in_tree(), "there is nothing to march on")
	check(_main._hud.explore._about_neighbors().any(func(row: Dictionary) -> bool: return row["heading"] == "Now"), "it says that they are gone")
	_main._close_windows()
	_main._hud.ending.open(sim)
	check(_main._hud.ending._truth.visible and _main._hud.ending._truth.text.contains("1610"), "what really happened")
	_main.queue_free()
	await _frames(2)
