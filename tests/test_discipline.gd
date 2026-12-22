extends "res://tests/test_colony.gd"
## Theft, the watch house, desertion and the rules at the desk. Shares the helpers of
## the other colony tests, but only runs its own.

const Discipline := preload("res://scripts/sim/discipline.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_discipline_")


## Someone hungry and as unhappy as can be.
func _desperate(sim: Colony) -> Settler:
	var settler := sim.settlers[0]
	settler.morale = 0
	settler.hunger = B.STARVING_AT
	return settler


func _watch(sim: Colony, near: Vector2i) -> Building:
	var house := _place(sim, near, Defs.WATCH_HOUSE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_staff(sim, house, 3)
	return house


func test_discipline_who_steals() -> void:
	var sim := _colony()
	var settler := _desperate(sim)
	check_eq(Discipline.theft_odds(sim, settler), B.THEFT_ODDS * B.HUNGRY_STEALS / 100, "the odds for the desperate")
	settler.morale = B.STEALS_BELOW
	check_eq(Discipline.theft_odds(sim, settler), 0, "the odds for the content")
	settler.morale = 0
	sim.deterred_until = sim.day() + 5
	check_eq(Discipline.theft_odds(sim, settler), B.THEFT_ODDS * B.HUNGRY_STEALS / 100 * B.DETERRED / 100, "the odds after a whipping")
	sim.deterred_until = 0
	var chapel := _place(sim, sim.map.landing - Vector2i(12, 0), Defs.CHAPEL)
	sim.apply_command({"type": "dev_finish", "id": chapel.id})
	sim.apply_command({"type": "keep_sabbath", "on": true})
	check_eq(Discipline.theft_odds(sim, settler), B.THEFT_ODDS * B.HUNGRY_STEALS / 100 * B.SABBATH_STEADIES / 100, "the odds with the Sabbath kept")


func test_discipline_a_theft() -> void:
	var sim := _colony()
	sim.needs_off = false
	var thief := _desperate(sim)
	var beach := sim.buildings[0]
	var food := beach.food()
	for day in 400:
		Discipline.update(sim, thief)
		if thief.task == Settler.Task.STEAL:
			break
	check_eq(thief.task, Settler.Task.STEAL, "nobody set out to steal in four hundred days")
	var looked := false
	for tick in 2 * B.TICKS_PER_DAY:
		sim.tick()
		looked = looked or sim.tick_count < thief.bandit_until
		if thief.task != Settler.Task.STEAL:
			break
	check(looked, "the thief never looked like a bandit")
	check_eq(sim.thefts, 1, "thefts")
	check(beach.food() < food, "nothing was taken")
	check_eq(thief.hunger_state(), Settler.Hunger.FED, "the thief is still hungry")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "theft"), "no word of it")


func test_discipline_the_watch() -> void:
	var sim := _colony()
	var house := _watch(sim, sim.map.landing - Vector2i(6, 0))
	check(Discipline.guard_of(sim, sim.buildings[0]) == house, "the landing place isn't guarded")
	_run(sim, 1)
	var watch := sim.workers_at(house.id).map(sim.settler_by_id)
	check(watch.all(func(each: Settler) -> bool: return each.tool == B.Good.MUSKET), "the watch without muskets")
	check(watch.any(func(each: Settler) -> bool: return each.task == Settler.Task.PATROL), "nobody is on their rounds")
	# Most thieves are caught, and whipped.
	var caught := 0
	for i in 20:
		var thief := sim.settlers[40 + i]
		thief.clear_task()
		thief.task = Settler.Task.STEAL
		thief.to_id = sim.buildings[0].id
		Discipline.steal(sim, thief)
		caught += int(sim.day() < thief.punished_until)
	check(caught >= 10 and caught < 20, "%d of 20 caught" % caught)
	check(sim.deterred_until > sim.day(), "nobody is put off")
	var whipped: Settler = sim.settlers.filter(func(each: Settler) -> bool: return sim.day() < each.punished_until)[0]
	whipped.demeanor = B.Demeanor.STEADY
	check(Morale.complaints(sim, whipped).has(B.Complaint.WHIPPED), "they don't hold it against you")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "differs on loading")
