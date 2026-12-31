extends "res://tests/test_colony.gd"
## Theft, the watch house, desertion and the rules at the desk. Shares the helpers of
## the other colony tests, but only runs its own.

const Discipline := preload("res://scripts/sim/discipline.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Worship := preload("res://scripts/sim/worship.gd")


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
	# The broken barrel lies where they ate, for a while.
	check_eq(sim.wrecks.size(), 1, "broken barrels")
	check_eq(Vector2i(sim.wrecks[0].x, sim.wrecks[0].y), thief.cell(), "where the barrel lies")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "differs on loading")
	var first := sim.wrecks[0]
	_run(sim, B.WRECK_DAYS + 1)  # They may well steal again meanwhile.
	check(not sim.wrecks.has(first), "the barrel was never cleared away")


## A thief takes the barrel that someone was on the way to fetch, who then goes without.
func test_discipline_nothing_left_to_fetch() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	var store := _place(sim, sim.map.landing + sim.map.inland() * 8, Defs.STOREHOUSE)
	sim.apply_command({"type": "dev_finish", "id": store.id})
	for good: int in B.FRESH:
		beach.stock.erase(good)
	beach.add(B.Good.FOOD, 1)
	var carrier := sim.settlers[0]
	Hauling.start_haul(sim, carrier, B.Good.FOOD, 1, beach.cell, beach.id, store.id)
	beach.add(B.Good.FOOD, -1)
	carrier.path.clear()
	Hauling.haul(sim, carrier)
	check_eq(beach.amount(B.Good.FOOD), 0, "barrels at the landing place")
	check_eq(carrier.carrying, B.Good.NONE, "what they carry")


## Whoever is given work while they are making off with a barrel eats it first.
func test_discipline_work_for_a_thief() -> void:
	var sim := _colony()
	sim.needs_off = false
	var camp := _place(sim, sim.map.landing - Vector2i(12, 0), Defs.LUMBER_CAMP)
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	var thief := _desperate(sim)
	thief.clear_task()
	thief.task = Settler.Task.STEAL
	thief.to_id = sim.buildings[0].id
	Discipline.steal(sim, thief)
	check_eq(thief.carrying, B.Good.FOOD, "what the thief has")
	var workers: Array[int] = [thief.id]
	check_eq(sim.apply_command({"type": "send_workers", "id": camp.id, "workers": workers}), "", "sending the thief to work")
	for tick in B.TICKS_PER_DAY:
		sim.tick()
		if thief.tool == B.Good.AXE:
			break
	check_eq(thief.tool, B.Good.AXE, "what the thief has a day later")
	check_eq(thief.carrying, B.Good.NONE, "what the thief carries a day later")
	check_eq(sim.wrecks.size(), 1, "broken barrels")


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
	# They are led to the stocks, held there half a day, and let go.
	var held := sim.settlers.slice(40, 60).filter(func(each: Settler) -> bool: return sim.day() < each.punished_until)
	check(held.all(func(each: Settler) -> bool: return each.task == Settler.Task.STOCKS and each.to_id == house.id), "the caught aren't taken to the stocks")
	var longest := 0
	var was_held := {}
	for tick in B.TICKS_PER_DAY * 2:
		sim.tick()
		for each: Settler in held:
			if Discipline.in_stocks(each):
				was_held[each.id] = int(was_held.get(each.id, 0)) + 1
				longest = maxi(longest, was_held[each.id])
				check(WorldMap.distance(each.cell(), house.rect().get_center()) < 3.0, "held far from the watch house")
	check_eq(was_held.size(), held.size(), "how many were held")
	check(longest >= B.STOCKS_TICKS - 1 and longest <= B.STOCKS_TICKS + 1, "held %d ticks" % longest)
	check(held.all(func(each: Settler) -> bool: return each.task != Settler.Task.STOCKS), "still in the stocks")
	check(sim.deterred_until > sim.day(), "nobody is put off")
	var whipped: Settler = sim.settlers.filter(func(each: Settler) -> bool: return sim.day() < each.punished_until)[0]
	whipped.demeanor = B.Demeanor.STEADY
	check(Morale.complaints(sim, whipped).has(B.Complaint.WHIPPED), "they don't hold it against you")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "differs on loading")


func test_discipline_desertion() -> void:
	var sim := _colony()
	var man := sim.settlers[3]
	man.morale = 0
	man.low_days = B.LOW_DAYS
	check_eq(Discipline.desert_odds(sim, man), 0, "running off to neighbors nobody has met")
	sim.neighbors.is_met = true
	check_eq(Discipline.desert_odds(sim, man), B.DESERT_ODDS, "the odds")
	var house := _watch(sim, sim.map.landing - Vector2i(6, 0))
	check_eq(Discipline.desert_odds(sim, man), B.DESERT_ODDS * B.WATCH_KEEPS / 100, "the odds with a watch")
	house.done = false
	man.tool = B.Good.AXE
	var regard := sim.neighbors.regard
	var people := sim.settlers.size()
	for day in 400:
		man.low_days = B.LOW_DAYS
		Discipline.update(sim, man)
		if man.task == Settler.Task.DESERT:
			break
	check_eq(man.task, Settler.Task.DESERT, "nobody ran off in four hundred days")
	_run(sim, 6)
	check_eq(sim.settlers.size(), people - 1, "people left")
	check(sim.deserted.size() == 1 and sim.deserted[0]["took"] == B.Good.AXE, "what was taken: %s" % [sim.deserted])
	check_eq(sim.neighbors.regard, regard - B.DESERTER_TELLS, "what the neighbors think")
	check(Standing.weigh(sim).any(func(each: Array) -> bool: return each[0] == Standing.Matter.DESERTED and each[1] == B.AGAINST_A_DESERTER), "London doesn't count it")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "deserted"), "no word of it")


## It takes a week without work. The chaplain has his at the chapel.
func test_discipline_the_rule_is_fair() -> void:
	var sim := _colony()
	_watch(sim, sim.map.landing - Vector2i(6, 0))
	sim.apply_command({"type": "no_work_no_food", "on": true})
	var chapel := _place(sim, sim.map.landing - Vector2i(14, 0), Defs.CHAPEL)
	sim.apply_command({"type": "dev_finish", "id": chapel.id})
	var priest := Worship.chaplain(sim)
	var man: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.is_idle() and each != priest)[0]
	check(Worship.serves(sim, priest) and not sim.workers_at(0).has(priest.id), "the chaplain at his chapel counts as idle")
	check(not Crews.able_to_carry(sim).has(priest.id), "he'd be sent to carry barrels")
	check_eq(Widgets.person_doing(sim, priest), "leading the prayers", "what he is doing")
	sim.apply_command({"type": "dev_needs", "on": true})
	_run(sim, B.IDLE_FED - 2)
	check(not Discipline.goes_without(sim, man), "someone goes without after %d days" % man.idle_days)
	_run(sim, 3)
	check(Discipline.goes_without(sim, man), "nobody goes without after %d days" % man.idle_days)
	check(not Discipline.goes_without(sim, priest), "the chaplain goes without")
	man.site = chapel.id
	_run(sim, 1)
	man.site = 0
	check(not Discipline.goes_without(sim, man), "it is held against someone who has worked since")


func test_discipline_no_work_no_food() -> void:
	var sim := _colony()
	check(sim.apply_command({"type": "no_work_no_food", "on": true}) != "", "the rule with no watch house")
	_watch(sim, sim.map.landing - Vector2i(6, 0))
	check_eq(sim.apply_command({"type": "no_work_no_food", "on": true}), "", "the rule with one")
	var idle: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.is_idle())[0]
	var working := sim.settler_by_id(sim.workers_at(sim.buildings.back().id)[0])
	check_eq(Food.ration_for(sim, idle), sim.ration, "what those who have only just run out of work get")
	idle.idle_days = B.IDLE_FED
	check_eq(Food.ration_for(sim, idle), B.Ration.STARVATION, "what the idle get")
	check_eq(Food.ration_for(sim, working), sim.ration, "what those at work get")
	idle.demeanor = B.Demeanor.STEADY
	check(Morale.complaints(sim, idle).has(B.Complaint.NO_WORK_NO_FOOD), "the idle don't mind")
	working.refuses = true
	check_eq(Food.ration_for(sim, working), B.Ration.STARVATION, "what those who won't work get")



## The idle go where people are missing, but not where the player sent them home from, nor to what they
## can't stand. In low spirits they only go under the rule.
func test_discipline_the_idle_fill_places() -> void:
	var sim := _colony()
	_watch(sim, sim.map.landing - Vector2i(6, 0))
	var fire := _place(sim, sim.map.landing - Vector2i(14, 0), Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	var camp := _place(sim, sim.map.landing - Vector2i(20, 0), Defs.LUMBER_CAMP)
	_send(sim, fire, Crews.suggest_workers(sim, fire).slice(0, 1))
	fire.fewer = 0
	_send(sim, camp, Crews.suggest_workers(sim, camp))
	_send(sim, camp, [])
	for settler in sim.settlers:
		settler.morale = 10
	Crews.fill_places(sim)
	check_eq(sim.workers_at(fire.id).size(), 1, "cooks before there is a rule, with everyone in low spirits")
	sim.apply_command({"type": "no_work_no_food", "on": true})
	_run(sim, 1.1)
	check_eq(sim.workers_at(fire.id).size(), fire.workers_fewest(), "cooks once there is")
	check(sim.workers_at(fire.id).all(func(id: int) -> bool: return not sim.settler_by_id(id).dislikes(Defs.Work.COOKING)), "sent to work they hate")
	check(sim.workers_at(camp.id).is_empty(), "they went to a camp the player had closed")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.building_by_id(camp.id).closed, "a closed camp isn't saved")
	# As few as the player chose is enough.
	_send(sim, fire, sim.workers_at(fire.id).slice(0, 2))
	_run(sim, 1.1)
	check_eq(sim.workers_at(fire.id).size(), 2, "cooks where the player chose two")
