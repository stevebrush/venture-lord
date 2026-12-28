extends "res://tests/test_colony.gd"
## The fresh catch, which goes bad in days, the seasons for fish, and smoking what the cooks
## can't use in time.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Smoking := preload("res://scripts/sim/smoking.gd")
const Verdicts := preload("res://scripts/view/verdicts.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_smoke_")


func _until(sim: Colony, when: Vector2i) -> void:
	sim.tick_count = (sim.day() + Calendar.days_until(sim.day(), when)) * B.TICKS_PER_DAY


## A finished smokehouse by the landing place, with its people and some firewood.
func _smokers(sim: Colony, people := 3) -> Building:
	sim.unlock_all = true
	var house := _place(sim, sim.map.landing + sim.map.inland() * 6, Defs.SMOKEHOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_staff(sim, house, people)
	return house


func test_smoke_catch_goes_bad_in_days() -> void:
	var sim := _hungry_colony()
	sim.settlers.clear()
	sim.tick_count = B.SPOIL_FROM * B.TICKS_PER_DAY
	var beach := sim.buildings[0]
	beach.stock.clear()
	beach.add(B.Good.CATCH, 40)
	_run(sim, 5)
	check(beach.amount(B.Good.CATCH) in range(16, 24), "%d of 40 barrels fresh after five days" % beach.amount(B.Good.CATCH))
	check_eq(sim.catch_gone_bad + beach.amount(B.Good.CATCH), 40, "barrels of the catch")
	check_eq(sim.barrels_gone_bad, 0, "provisions that went bad")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "catch_bad"), "no word of it")
	# At the stage where it came in it is still fresh.
	var other := _colony()
	other.tick_count = B.SPOIL_FROM * B.TICKS_PER_DAY
	var dock := _dock(other)
	dock.add(B.Good.CATCH, 6)
	_run(other, 5)
	check_eq(dock.amount(B.Good.CATCH), 6, "barrels at the stage")


func test_smoke_cooks_use_the_catch_first() -> void:
	var sim := _colony()
	var fire := _kitchen(sim, sim.map.landing - Vector2i(6, 0))
	sim.buildings[0].add(B.Good.CATCH, 6)
	var before := sim.buildings[0].amount(B.Good.FOOD)
	_staff(sim, fire, 2)
	_run(sim, 1.5)
	check(sim.buildings[0].amount(B.Good.CATCH) < 6, "the cooks left the catch")
	check_eq(sim.buildings[0].amount(B.Good.FOOD), before, "provisions while there is fish")
	# But whoever goes far takes what keeps.
	check_eq(Outposts.take_food(sim, 10), {B.Good.FOOD: 10} as Dictionary[B.Good, int], "what a party takes")


func test_smoke_takes_what_the_cooks_leave() -> void:
	var sim := _colony()
	var house := _smokers(sim)
	var beach := sim.buildings[0]
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 40})
	var kept := Smoking.for_the_cooks(sim)
	check(kept in range(1, 5), "%d barrels a day for the cooks" % kept)
	beach.add(B.Good.CATCH, kept)
	check(Smoking.has_nothing(sim, house), "it takes what the cooks need")
	check(not Crews.needs_people(sim, house), "it asks for people with nothing to smoke")
	_run(sim, 1)
	check_eq(sim.barrels_smoked, 0, "barrels smoked of what the cooks need")
	beach.add(B.Good.CATCH, 20)
	var food := _everywhere(sim, B.Good.FOOD)
	var loads := sim.loads_burned
	_run(sim, 8)
	check(sim.barrels_smoked >= 14, "only %d barrels smoked in eight days" % sim.barrels_smoked)
	check_eq(_everywhere(sim, B.Good.FOOD) - food, sim.barrels_smoked, "food that keeps")
	check_eq(sim.barrels_smoked + sim.catch_gone_bad + _everywhere(sim, B.Good.CATCH), kept + 20, "barrels in all")
	check(absi((sim.loads_burned - loads) * B.SMOKED_PER_LOAD - sim.barrels_smoked) <= B.SMOKED_PER_LOAD, "firewood burned")
	check(house.amount(B.Good.FOOD) <= B.LOAD[B.Good.FOOD], "it keeps what it has smoked")
	# What it says it does is what it did, near enough.
	var weekly := Smoking.a_week(Smoking.workings(sim, house))
	var busy := _colony()
	var other := _smokers(busy)
	busy.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	busy.buildings[0].add(B.Good.CATCH, 300)
	_run(busy, 14)
	check(absf(busy.barrels_smoked / 2.0 - weekly) <= weekly * 0.25, "%d smoked in two weeks, and it said %d a week" % [busy.barrels_smoked, weekly])
	check(other.slots_taken() <= 12, "more in it than it holds")


## What the neighbors teach: twice as much, for half the wood.
func test_smoke_lesson_from_the_neighbors() -> void:
	var smoked: Array[int] = []
	var burned: Array[int] = []
	for is_taught: bool in [false, true]:
		var sim := _colony()
		var house := _smokers(sim)
		if is_taught:
			sim.learned.append(Gifts.Gift.SMOKING)
		sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 200})
		sim.buildings[0].add(B.Good.CATCH, 600)
		var weekly := Smoking.a_week(Smoking.workings(sim, house))
		var before := _everywhere(sim, B.Good.CATCH) + _everywhere(sim, B.Good.FOOD) + sim.catch_gone_bad + sim.barrels_gone_bad
		_run(sim, 14)
		check_eq(_everywhere(sim, B.Good.CATCH) + _everywhere(sim, B.Good.FOOD) + sim.catch_gone_bad + sim.barrels_gone_bad, before, "barrels in all")
		check(house.slots_taken() <= 12, "more in it than it holds")
		check(absf(sim.barrels_smoked / 2.0 - weekly) <= weekly * 0.25, "%d smoked in two weeks, and it said %d a week" % [sim.barrels_smoked, weekly])
		smoked.append(sim.barrels_smoked)
		burned.append(sim.loads_burned)
	check(smoked[1] * 100 / smoked[0] in range(170, 231), "%d smoked once taught, and %d before" % [smoked[1], smoked[0]])
	check(absi(burned[1] - burned[0]) <= burned[0] / 5 + 1, "%d loads burned for twice as much, and %d before" % [burned[1], burned[0]])


## With no hunter's camp either.
func test_smoke_is_thought_of_when_the_catch_rots() -> void:
	var sim := _colony()
	sim.unlock_all = false
	sim.apply_command({"type": "dev_needs", "on": true})
	check_eq(Construction.waits_for(sim, Defs.SMOKEHOUSE), Defs.Unlock.TROUBLE, "what it waits for")
	check(Widgets.waits_for(Defs.Unlock.TROUBLE)[1] != "", "it doesn't say why")
	sim.catch_gone_bad = B.WARN_ROT
	sim.tick_count = B.ADVISERS_FROM * B.TICKS_PER_DAY
	_run(sim, 4)  # They say one thing a day.
	check_eq(Construction.waits_for(sim, Defs.SMOKEHOUSE), Defs.Unlock.PLANS, "once the catch has rotted")


func test_smoke_fish_have_seasons() -> void:
	var sim := _colony()
	var dock := _dock(sim)
	_staff(sim, dock, 6)
	var usual := Fishing.ticks_for_a_barrel(sim)
	check_eq(Fishing.season(sim), Fishing.Season.USUAL, "in May")
	_until(sim, B.RUN_FROM)
	check_eq(Fishing.season(sim), Fishing.Season.RUN, "in June")
	check_eq(Fishing.ticks_for_a_barrel(sim), usual * 100 / B.RUN_CATCH, "how long a barrel takes in the run")
	sim.map.fish[dock.spot] = 0
	var caught := sim.barrels_caught
	_run(sim, 10)
	check(sim.barrels_caught - caught >= 14, "%d barrels in ten days of the run" % (sim.barrels_caught - caught))
	check(sim.map.fish[dock.spot] >= 0 and not dock.spent, "the run emptied the spot")
	# In winter there are none, and nobody is asked for.
	sim.map.fish[dock.spot] = B.MOST_FISH
	_until(sim, B.FISH_LEAVE)
	check_eq(Fishing.season(sim), Fishing.Season.NONE, "in November")
	_run(sim, 3)
	check(sim.workers_at(dock.id).is_empty() and dock.spent, "fishers kept where there are no fish")
	check_eq(dock.food(), 0, "what they left on the stage")
	check(not Crews.needs_people(sim, dock), "the stage asks for people in winter")
	sim.tick_count += 60 * B.TICKS_PER_DAY
	check_eq(Fishing.season(sim), Fishing.Season.NONE, "in January")
	_until(sim, B.FISH_RETURN)
	check_eq(Fishing.season(sim), Fishing.Season.USUAL, "in March")
	_run(sim, 1.1)
	check(not dock.spent and sim.workers_at(dock.id).size() == 6, "nobody goes back to the stage in spring")


func test_smoke_verdicts() -> void:
	var sim := _colony()
	var house := _smokers(sim, 1)
	check_eq(Effectiveness.of(sim, house)["verdict"], Effectiveness.Verdict.NONE, "with nothing to smoke")
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 20})
	sim.buildings[0].add(B.Good.CATCH, 40)
	var found := Effectiveness.of(sim, house)
	check(found["reasons"].any(func(each: Dictionary) -> bool: return each["why"] == Effectiveness.Why.SHORT), "it doesn't say it is short: %s" % found)
	for reason: Dictionary in found["reasons"]:
		var words := Verdicts.text(house, reason)
		check(words.contains("a week") and not words.contains("%"), "it says '%s'" % words)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "after loading")
