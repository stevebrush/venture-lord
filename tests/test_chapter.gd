extends "res://tests/test_case.gd"
## The First Winter: its goal, its objectives before each ship, the great fire, how it ends, and the ways back. See chapter.gd.

const B := preload("res://scripts/sim/balance.gd")
const Chapter := preload("res://scripts/sim/chapter.gd")
const ChapterWindow := preload("res://scripts/view/chapter_window.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const Building := preload("res://scripts/sim/building.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Fire := preload("res://scripts/sim/fire.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Story := preload("res://scripts/sim/story.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Health := preload("res://scripts/sim/health.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Place := preload("res://scripts/sim/place.gd")
const Saves := preload("res://scripts/view/saves.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")


func _jamestown() -> Colony:
	var place := Place.jamestown()
	place.picks_work = true
	place.fighting = true
	var sim := Colony.new()
	sim.setup(3, place)
	return sim


## On a day with so many alive, and so many ships from England come and gone.
func _stands(day: int, alive: int, ships: int) -> Colony:
	var sim := _jamestown()
	sim.tick_count = day * B.TICKS_PER_DAY
	sim.ship.at = Ship.At.SEA
	for i in ships:
		sim.ship.landings.append({"day": 227, "found": 60})
	while sim.settlers.size() < alive:
		sim.settlers.append(sim.settlers[0])
	sim.settlers.resize(alive)
	return sim


func test_it_ends_on_10_april() -> void:
	check_eq(Chapter.last_day(), 332, "the day")
	for alive: int in [Chapter.WANTED, Chapter.WANTED + 30]:
		var sim := _stands(331, alive, 1)
		Chapter.new_day(sim)
		check_eq(sim.ending, Standing.Ending.PLAYING, "the day before")
		sim.tick_count += B.TICKS_PER_DAY
		Chapter.new_day(sim)
		check_eq(sim.ending, Standing.Ending.WON, "with %d" % alive)


func test_it_is_lost_with_too_few() -> void:
	for each: Array in [[150, 0, Orders.ALIVE], [240, 1, Chapter.WANTED]]:  # Before the first supply, and after it.
		var sim := _stands(each[0], each[2], each[1])
		Chapter.new_day(sim)
		check_eq(sim.ending, Standing.Ending.PLAYING, "with just enough on day %d" % each[0])
		sim.settlers.pop_back()
		Chapter.new_day(sim)
		check_eq(sim.ending, Standing.Ending.LOST, "with one fewer on day %d" % each[0])


func test_nothing_ends_after_it() -> void:
	var sim := _stands(445, 20, 2)
	Chapter.new_day(sim)
	check_eq(sim.ending, Standing.Ending.PLAYING, "an old game that is past it")
	check(not Chapter.is_on(sim) and not Orders.current(sim).is_empty(), "it has no goal, but things to do")


func test_objectives_are_for_the_next_ship() -> void:
	var before := _stands(120, 90, 0)
	check_eq(Orders.current(before), [Orders.Order.SURVIVORS, Orders.Order.COOK_FIRE, Orders.Order.WELL, Orders.Order.STOREHOUSE, Orders.Order.HOUSES] as Array[Orders.Order], "until she comes")
	var after := _stands(240, 120, 1)
	check_eq(Orders.current(after), [Orders.Order.SPRING, Orders.Order.HOUSES, Orders.Order.FIELDS, Orders.Order.LOAD] as Array[Orders.Order], "until Newport sails")
	for sim: Colony in [before, after]:
		check(Orders.is_vital(sim, Orders.current(sim)[0]), "the first is what it is lost by")
		for order in Orders.current(sim):
			check(Widgets.order_text(sim, order) != "", "the words for %d" % order)
			Widgets.order_note(sim, order)


## With a storehouse, a bunkhouse and the meeting house in the fort, and another bunkhouse far outside.
func test_the_great_fire() -> void:
	var sim := _stands(232, 60, 1)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.ship.at = Ship.At.HERE
	sim.ship.hold = 40
	sim.ship.sails_by = Chapter.last_day()
	var inside := Vector2i(Fort.middle_of(sim).round())
	var store := Story._put(sim, Defs.STOREHOUSE, inside)
	var home := Story._put(sim, Defs.BUNKHOUSE, inside)
	var church := Story._put(sim, Defs.MEETING_HOUSE, inside)
	store.add(B.Good.FOOD, 100)
	for settler in sim.settlers:
		settler.sick = 100  # Nobody to carry water.
	Fire.start(sim, home)
	check(Fire.is_great(sim) and sim.fire["also"] == [store.id], "it takes the storehouse at once")
	check(Fire.fight(sim, [], [church.id]) != "", "nothing can be pulled down")
	while Fire.is_burning(sim):
		sim.tick_count += 1
		Fire.update(sim)
	check(store.is_ruin() and home.is_ruin() and church.is_ruin() and store.food() == 0, "all of it stands in ruins")
	var wall := Palisade.standing(sim)[0]
	check(wall.is_ruin() and not wall.rising.is_empty() and wall.bulwarks.all(func(cell: Vector2i) -> bool: return wall.up.has(cell)), "so does the wall, but for the bulwarks")
	check(Story.is_written(sim, Story.Page.ALARM) and Story.is_written(sim, Story.Page.FIRE), "somebody shouts, and then it is told")
	check_eq(sim.apply_command({"type": "renew", "id": wall.id, "on": true}), "", "the wall is begun again")
	check(not wall.is_ruin() and not wall.done, "on the same lines")
	Palisade.finish_now(sim, wall)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	check_eq(sim.apply_command({"type": "renew", "id": church.id, "on": true}), "", "and the meeting house")
	church.delivered = int(church.def()["timber"])
	sim.ship.step = Voyages.Step.REBUILD
	var had := sim.total_stored(B.Good.TIMBER)
	for day in 20:
		Arrival._help_rebuild(sim)
	check_eq(sim.total_stored(B.Good.TIMBER) - had, 20 * B.SAILORS_FELL, "his sailors cut lumber")
	check(church.done, "his sailors build it")
	check(_copy(sim).building_by_id(home.id).by_fire, "it is kept")


func _copy(sim: Colony) -> Colony:
	var made := Colony.new()
	made.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	return made


func test_newport_stays_until_it_ends() -> void:
	var sim := _stands(300, 120, 1)
	sim.ship.at = Ship.At.HERE
	sim.ship.hold = 40
	sim.ship.sails_by = Chapter.last_day()
	sim.buildings[0].add(B.Good.FOOD, 50)
	Lading.new_day(sim)
	check_eq(sim.ship.eaten, 1, "his sailors eat the colony's food")
	sim.ship.lumber = 40
	Lading.new_day(sim)
	check(Lading.stays_on(sim) and sim.ship.eaten == 1, "with a full hold he stays, and they eat their own")
	Chapter.finish(sim, true)
	check(not Lading.stays_on(sim) and sim.ship.ticks_left == 1 and sim.saluted_on == sim.day(), "he sails as it ends, with a salute")


func test_ways_back() -> void:
	Saves.folder = "user://test_chapter"
	var sim := _stands(Chapter.begins_on(Chapter.Season.AUTUMN), 90, 0)
	check(Chapter.is_turning(sim), "autumn begins")
	check(Saves.write(Saves.of_season(Chapter.Season.AUTUMN), sim), "it is kept")
	sim.tick_count += 60 * B.TICKS_PER_DAY
	check(not Chapter.is_turning(sim), "only on its first day")
	check(ChapterWindow.has_kept(sim, Chapter.Season.AUTUMN), "there is a way back")
	check(not ChapterWindow.has_kept(sim, Chapter.Season.SPRING), "but not to what hasn't been")
	sim.rng.seed = 99
	check(not ChapterWindow.has_kept(sim, Chapter.Season.AUTUMN), "nor to another game's")
	DirAccess.remove_absolute("user://test_chapter/%s.json" % Saves.of_season(Chapter.Season.AUTUMN))
	Saves.folder = "user://saves"


func test_window() -> void:
	Saves.folder = "user://test_chapter"
	var sim := _stands(240, 30, 1)
	sim.settlers[0].sick_of = Settler.Cause.COLD
	Health.die(sim, sim.settlers[0], "sickness")
	sim.dead.append({"name": "A", "day": 3, "of": "sickness"})  # From a save made before causes were kept.
	check_eq(Chapter.died_of(sim)[0][1], 1, "each apart")
	sim.dead.append({"name": "B", "day": 3, "of": "sickness", "group": float(Health.Group.COLD)})
	check_eq(Chapter.died_of(sim)[0], [int(Health.Group.COLD), 2], "what killed the most")
	Chapter.finish(sim, false)
	var window := ChapterWindow.new()
	window.open(sim)
	check_eq(window._title.text, "DEFEAT", "the title")
	check(window.tip.text.begins_with("The cold"), "what to try: %s" % window.tip.text)
	Chapter.finish(sim, true)
	window.open(sim)
	check(window._title.text == "VICTORY!" and not window.tip.visible, "nothing to try after a victory")
	window.free()
	Saves.folder = "user://saves"


func test_nothing_breaks_down() -> void:
	var sim := _stands(120, 90, 0)
	sim.apply_command({"type": "dev_finish", "id": 0})
	var home := Story._put(sim, Defs.BUNKHOUSE, Vector2i(Fort.middle_of(sim).round()))
	home.built_on = 0
	for day in 30:
		sim.tick_count += B.TICKS_PER_DAY
		Repairs.new_day(sim)
	check(home.wear == 0 and not home.broken, "nothing wears out")
	check(Construction.waits_for(sim, Defs.WORKSHOP) != Defs.Unlock.NONE, "so nobody thinks of a workshop")
	check(Crime.to_smash(sim, sim.settlers[0]) == null, "nor smashes anything")
	Repairs.burn(sim, home)
	check(Repairs.neglected(sim).has(home), "what raiders burn waits for the player")
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	check_eq(sim.apply_command({"type": "renew", "id": home.id, "on": true}), "", "who has it rebuilt")
	for i in 20000:
		if home.broken:
			Repairs.rebuild(sim, sim.settlers[0], home)
	check(not home.broken and not home.renewing, "by anyone")


func test_lumber_in_the_woods_can_be_loaded() -> void:
	var sim := _stands(300, 120, 1)
	sim.ship.at = Ship.At.HERE
	sim.ship.hold = 40
	sim.ship.sails_by = Chapter.last_day()
	Construction.take_lumber(sim, 10000)
	check_eq(Construction.lumber_in_hand(sim), 0, "nothing is left")
	sim.piles[Vector3i(sim.map.landing.x, sim.map.landing.y, B.Good.TIMBER)] = 7
	check_eq(sim.apply_command({"type": "load_lumber", "count": 5}), "", "it goes straight aboard")
	check_eq([sim.ship.lumber, sim.total_on_ground(B.Good.TIMBER)], [5, 2], "and out of the pile")


func test_building_comes_first() -> void:
	var sim := _stands(300, 120, 1)
	var site := Construction.add_building(sim, Defs.STOREHOUSE, Vector2i(Fort.middle_of(sim).round()))
	check(Choosing.is_building(site), "a site")
	var place := {"building": site, "there": 0, "most": 10, "urgent": false, "rating": 3}
	check(Choosing.score(sim, sim.settlers[0], place) > Choosing.SERVICE + 200, "before any service")
	Construction.finish(sim, site)
	check(not Choosing.is_building(site), "not once it stands")
