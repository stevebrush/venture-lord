extends "res://tests/test_colony.gd"
## What London thinks of the governor, and how a game ends. Shares the helpers of the other
## colony tests, but only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Health := preload("res://scripts/sim/health.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Supply := preload("res://scripts/sim/supply.gd")

const Matter := Standing.Matter
const Ending := Standing.Ending


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_standing_")


## What one matter counts for now, or 0.
func _weight(sim: Colony, matter: Standing.Matter) -> int:
	for each in Standing.weigh(sim):
		if each[0] == matter:
			return each[1]
	return 0


func _kill(sim: Colony, count: int) -> void:
	for i in count:
		Health.die(sim, sim.settlers.back(), "a test")


func _land(sim: Colony) -> void:
	var before := sim.ship.landings.size()
	for i in 4:
		if not sim.ship.is_about() or sim.ship.at != 2:
			sim.apply_command({"type": "dev_ship"})
		_run(sim, 1.1)
		if sim.ship.landings.size() > before:
			return


func test_standing_what_is_weighed() -> void:
	var sim := _colony()
	check_eq(sim.reputation, B.REPUTATION, "what they think to begin with")
	check_eq(_weight(sim, Matter.ORDERS_MISSED), 3 * B.AGAINST_AN_ORDER, "three orders missed")
	check_eq(_weight(sim, Matter.ORDERS_DONE), B.FOR_AN_ORDER, "only that most are alive")
	check_eq(_weight(sim, Matter.MEMORY), 0, "nothing to forget")
	check_eq(_weight(sim, Matter.DEATHS), B.FOR_NO_DEATHS, "nobody dead")
	_kill(sim, 5)
	check_eq(_weight(sim, Matter.DEATHS), 0, "a few dead")
	_kill(sim, 35)
	check_eq(_weight(sim, Matter.DEATHS), -(40 - B.DEATHS_EXPECTED) / B.DEATHS_FOR_ONE, "forty dead of a hundred")
	check_eq(_weight(sim, Matter.STORES), B.FOR_STORES, "plenty in store")
	_empty_the_stores(sim)
	check_eq(_weight(sim, Matter.STORES), B.AGAINST_STORES, "nothing in store")
	check_eq(_weight(sim, Matter.NEIGHBORS), 0, "neighbors nobody has met")
	sim.neighbors.is_met = true
	var weights: Array[int] = []
	for regard: int in [80, 50, 30, 10]:
		sim.neighbors.regard = regard
		weights.append(_weight(sim, Matter.NEIGHBORS))
	check_eq(weights, [B.FOR_NEIGHBORS, 0, B.AGAINST_NEIGHBORS, B.AGAINST_NEIGHBORS * 2] as Array[int], "friends and enemies")
	sim.corn_grown = 120
	check_eq(_weight(sim, Matter.CORN), 120 / B.CORN_FOR_ONE, "corn")
	sim.corn_grown = 5000
	check_eq(_weight(sim, Matter.CORN), B.MOST_FOR_CORN, "a great deal of corn")
	for settler in sim.settlers:
		settler.morale = 20
	check_eq(_weight(sim, Matter.SPIRITS), B.AGAINST_SPIRITS, "wretched settlers")


func test_standing_comes_with_each_ship() -> void:
	var sim := _colony()
	_kill(sim, 20)
	var expected := Standing.would_be(sim)
	_land(sim)
	check_eq(sim.evaluations.size(), 1, "judgments with the first ship")
	var first := sim.evaluations[0]
	check_eq([first["before"], first["after"], first["last"]], [B.REPUTATION, expected, false], "the first judgment")
	check_eq(sim.reputation, expected, "what they think now")
	var total: int = first["before"]
	for matter: Array in first["matters"]:
		total += int(matter[1])
	check_eq(total, first["after"], "what it all comes to")
	# Only what has happened since counts the next time, and what they thought fades.
	check_eq(Standing.deaths_since(sim), 0, "deaths since then")
	check(_weight(sim, Matter.MEMORY) > 0, "old faults weigh as much as ever")
	sim.reputation = 90
	check_eq(_weight(sim, Matter.MEMORY), -40 * B.FADES / 100, "old praise")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json() and loaded.evaluations == sim.evaluations, "differs on loading")


func test_standing_they_warn_before_they_recall() -> void:
	var sim := _colony()
	_kill(sim, 70)
	_empty_the_stores(sim)
	for settler in sim.settlers:
		settler.morale = 10
	Standing.judge(sim)
	check_eq([sim.reputation, sim.ending], [B.RECALLED_BELOW, Ending.PLAYING], "after the worst there could be")
	check_eq(Standing.standing_at(sim.reputation), Standing.Standing.WARNED, "how they put it")
	_kill(sim, 15)
	check(Standing.would_be(sim) < B.RECALLED_BELOW, "they would put up with it")
	Standing.judge(sim)
	check_eq(sim.ending, Ending.RECALLED, "after another as bad")
	Standing.judge(sim)
	check_eq(sim.evaluations.size(), 2, "letters to someone who has gone home")

	# Someone who mends things is kept on.
	sim = _colony()
	sim.reputation = B.WARNED_BELOW - 5
	sim.neighbors.is_met = true
	sim.neighbors.regard = 90
	sim.corn_grown = 400
	Standing.judge(sim)
	check_eq(sim.ending, Ending.PLAYING, "after a warning, and some improvement")


func test_standing_orders_cannot_be_ignored() -> void:
	# Everyone alive and well fed, but not one order carried out.
	var sim := _colony()
	for ship in 6:  # Each brings more orders than the colony landed with.
		if sim.ending == Ending.PLAYING:
			_land(sim)
			_run(sim, B.SHIP_STAYS + 2)
	check_eq(sim.ending, Ending.RECALLED, "after six ships of doing nothing they asked")
	check(sim.evaluations.size() >= 2 and sim.evaluations.size() <= 5, "it took %d letters" % sim.evaluations.size())


func test_standing_the_term_ends() -> void:
	for thinks: Array in [[95, Ending.PRAISED], [60, Ending.SERVED]]:
		var sim := _colony()
		sim.neighbors.is_met = true
		sim.neighbors.regard = 90
		sim.corn_grown = 400
		sim.tick_count = (B.TERM_DAYS - 1) * B.TICKS_PER_DAY
		sim.ship.due = 5000
		sim.reputation = thinks[0]
		if thinks[1] == Ending.PRAISED:  # The orders would all have to be done as well.
			var store := _finished_storehouse(sim, sim.map.landing - Vector2i(6, 0))
			check(store.done, "no storehouse")
			sim.reputation = 100
		var would_be := Standing.would_be(sim)
		_run(sim, 1.1)
		check_eq(Calendar.text(B.TERM_DAYS), "14 May 1610", "the day it ends")
		check(sim.evaluations.size() == 1 and sim.evaluations[0]["last"], "no last judgment")
		check_eq(sim.reputation, would_be, "what they think in the end")
		check_eq(sim.ending, Ending.PRAISED if would_be >= B.FAVORED_FROM else Ending.SERVED, "how it ended at %d" % would_be)
		# The game can go on, and they still write, but it can't end twice.
		var was := sim.ending
		sim.reputation = 5
		Standing.judge(sim)
		check_eq(sim.ending, was, "after more bad news")


func test_standing_changes_the_cargo() -> void:
	var sim := _colony()
	var changes: Array[int] = []
	for reputation: int in [25, 45, 60, 90]:
		sim.reputation = reputation
		changes.append(Standing.cargo_change(sim))
	check_eq(changes, [-1, 0, 0, 1] as Array[int], "more or less in the next ship")
	_land(sim)
	_run(sim, B.SHIP_STAYS + 2)
	sim.ship.landings.back()["met"] = [0, 1]
	sim.reputation = 90
	_land(sim)
	check_eq(sim.ship.landings.back()["food"], B.CARGO["food"][3], "food for two orders, for someone they are delighted with")


func test_standing_nobody_is_left_to_judge() -> void:
	var sim := _colony()
	sim.settlers.clear()
	Standing.judge(sim)
	check(sim.evaluations.is_empty() and sim.is_lost(), "they wrote to an empty shore")
