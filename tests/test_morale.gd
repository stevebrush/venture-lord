extends "res://tests/test_colony.gd"
## What people are like, what they complain of, and what puts it right. Shares the
## helpers of the other colony tests, but only runs its own.


const Health := preload("res://scripts/sim/health.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_morale_")


## Someone with no strong feelings, so that the points are plain.
func _plain(sim: Colony) -> Settler:
	var settler := sim.settlers[0]
	settler.demeanor = B.Demeanor.STEADY
	settler.hates = Defs.Work.NONE
	return settler


func _has(sim: Colony, settler: Settler, complaint: B.Complaint) -> bool:
	return Morale.complaints(sim, settler).has(complaint)


## Moves the date on without anything happening.
func _jump(sim: Colony, days: int) -> void:
	sim.tick_count += days * B.TICKS_PER_DAY


func test_work_speed_can_be_changed() -> void:
	var sim := _colony()
	var settler := sim.settlers[0]
	var usual := Morale.pace(sim, settler)
	sim.apply_command({"type": "dev_work", "percent": 200})
	check_eq(Morale.pace(sim, settler), usual * 2, "how fast they work at twice the speed")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check_eq(loaded.work_speed, 200, "the speed once it is loaded")


func test_morale_everyone_is_different() -> void:
	for seed_value in 5:
		var sim := _colony(seed_value)
		var demeanors := {}
		var haters := 0
		for settler in sim.settlers:
			check_eq(settler.morale, 100, "morale to begin with")
			demeanors[settler.demeanor] = demeanors.get(settler.demeanor, 0) + 1
			haters += int(settler.hates != Defs.Work.NONE)
			check(settler.friends.size() in [2, 3], "%s has %d friends" % [settler.name, settler.friends.size()])
			check(not settler.friends.has(settler.id), "their own friend")
			for id in settler.friends:
				check(sim.settler_by_id(id).friends.has(settler.id), "a friend who isn't one back")
			check(settler.skill != B.Skill.WOODSMAN or settler.hates != Defs.Work.FELLING, "a woodsman who hates felling")
		check_eq(demeanors.size(), B.Demeanor.size(), "kinds of people")
		check(haters > 8 and haters < 32, "%d people hate some job" % haters)


func test_morale_only_falls_for_a_reason() -> void:
	var sim := _hungry_colony()
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	for settler in sim.settlers:
		settler.home = 0
	_run(sim, 25)
	for settler in sim.settlers:
		var points := 0
		for lost: int in Morale.complaints(sim, settler).values():
			check(lost < 0, "a complaint that cheers someone up")
			points += lost
		check_eq(Morale.morale_ahead(sim, settler), clampi(100 + points, 0, 100), "what the complaints come to")
		check_eq(Morale.complaints(sim, settler).keys(), [B.Complaint.OUTSIDE], "complaints on hot meals in May")
	check(Morale.average_morale(sim) > 92, "morale in May is %d" % Morale.average_morale(sim))


func test_morale_cold_food_and_a_cook_fire() -> void:
	var sim := _hungry_colony()
	_run(sim, 20)
	check(sim.settlers.all(func(each: Settler) -> bool: return _has(sim, each, B.Complaint.COLD_FOOD)), "nobody minds cold food")
	var low := Morale.average_morale(sim)
	check(low < 80 and low > 60, "morale on cold food is %d" % low)
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	_run(sim, 20)
	check(not sim.settlers.any(func(each: Settler) -> bool: return _has(sim, each, B.Complaint.COLD_FOOD)), "still complaining with a cook fire")
	check(Morale.average_morale(sim) > 90, "morale after hot meals is %d" % Morale.average_morale(sim))


func test_morale_outside_gets_worse_towards_winter() -> void:
	var sim := _colony()
	var settler := _plain(sim)
	var may: int = Morale.complaints(sim, settler)[B.Complaint.OUTSIDE]
	_jump(sim, 150)
	var october: int = Morale.complaints(sim, settler)[B.Complaint.OUTSIDE]
	_jump(sim, 80)
	var winter: int = Morale.complaints(sim, settler)[B.Complaint.OUTSIDE]
	check(may > -6 and october < may * 2 and winter < october, "May %d, autumn %d, winter %d" % [may, october, winter])
	settler.demeanor = B.Demeanor.HARDY
	check(Morale.complaints(sim, settler)[B.Complaint.OUTSIDE] > winter / 2, "the hardy mind as much as anyone")


func test_morale_rain_and_bunkhouses() -> void:
	var sim := _colony()
	var settler := _plain(sim)
	check(not _has(sim, settler, B.Complaint.RAIN), "complaining of rain on a dry day")
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
	_run(sim, 1)
	check(_has(sim, settler, B.Complaint.RAIN), "sleeping in the rain is nothing to complain of")

	# The unhappiest move in first, and stop complaining of either.
	for each in sim.settlers:
		each.morale = 60 + each.id % 30
	settler.morale = 5
	var bunkhouse := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
	_run(sim, 1)
	check_eq(Housing.housed(sim), int(bunkhouse.def()["homes"]), "people housed")
	check_eq(settler.home, bunkhouse.id, "where the unhappiest lives")
	check(not _has(sim, settler, B.Complaint.RAIN) and not _has(sim, settler, B.Complaint.OUTSIDE), "complaining with a roof over them")

	# A place that falls empty is filled.
	Health.die(sim, settler, "hunger")
	_run(sim, 1)
	check_eq(Housing.housed(sim), int(bunkhouse.def()["homes"]), "people housed after a death")
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	_run(sim, B.WET_FOR + 1)
	check(not sim.settlers.any(func(each: Settler) -> bool: return _has(sim, each, B.Complaint.RAIN)), "still wet")


func test_morale_hated_jobs() -> void:
	var sim := _colony()
	var camp := _camp(sim, sim.map.landing - Vector2i(14, 0))
	_mark(sim, camp)
	for settler in sim.settlers:
		if settler.hates == Defs.Work.FELLING or settler.demeanor == B.Demeanor.PROUD:
			check(not Crews.suggest_workers(sim, camp).has(settler.id), "suggested someone who would hate it")
	var hater := sim.settler_by_id(sim.workers_at(0)[0])
	hater.demeanor = B.Demeanor.STEADY
	hater.hates = Defs.Work.FELLING
	check_eq(_send(sim, camp, [hater.id]), "", "sending them anyway")
	check_eq(Morale.complaints(sim, hater)[B.Complaint.HATED_JOB], B.COMPLAINTS[B.Complaint.HATED_JOB], "what they think of it")
	_send(sim, camp, [])
	check(not _has(sim, hater, B.Complaint.HATED_JOB), "still complaining once off it")
	hater.hates = Defs.Work.NONE
	hater.demeanor = B.Demeanor.PROUD
	_send(sim, camp, [hater.id])
	check(_has(sim, hater, B.Complaint.HARD_LABOR), "the proud don't mind hard labor")


func test_morale_grief_is_for_friends() -> void:
	var sim := _hungry_colony()
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 2000)
	var lost := sim.settlers[10]
	var friend := sim.settler_by_id(lost.friends[0])
	var other := sim.settlers.filter(func(each: Settler) -> bool: return each != lost and not lost.friends.has(each.id))[0] as Settler
	for settler: Settler in [friend, other]:
		settler.demeanor = B.Demeanor.STEADY
	Health.die(sim, lost, "hunger")
	check_eq(friend.mourns, lost.name, "who they miss")
	check_eq(Morale.complaints(sim, friend)[B.Complaint.GRIEF], B.COMPLAINTS[B.Complaint.GRIEF], "how a friend takes it")
	check(not _has(sim, other, B.Complaint.GRIEF) and not _has(sim, other, B.Complaint.DEATHS), "how everyone else takes one death")
	for settler: Settler in sim.settlers.duplicate().slice(-35):
		if settler != friend and settler != other and not friend.friends.has(settler.id):
			Health.die(sim, settler, "hunger")
	check_eq(Morale.complaints(sim, other)[B.Complaint.DEATHS], B.MOST_DEATHS, "the most that others mind")
	friend.demeanor = B.Demeanor.MOODY
	var moody: int = Morale.complaints(sim, friend)[B.Complaint.GRIEF]
	friend.demeanor = B.Demeanor.JOLLY
	check(moody < Morale.complaints(sim, friend)[B.Complaint.GRIEF] * 2, "the moody take it no harder than the jolly")

	# Hot meals and time.
	var half := 0
	for day in 60:
		_run(sim, 1)
		if friend.grief == 0 or friend.mourns != lost.name:  # Another friend may die later.
			break
		half = day
	check(half >= 18 and half < 38, "grieved for %d days on hot meals" % half)


func test_morale_small_things_go_unsaid() -> void:
	var sim := _colony()
	var settler := _plain(sim)
	var outside := Widgets.COMPLAINTS[B.Complaint.OUTSIDE] as String
	check(_has(sim, settler, B.Complaint.OUTSIDE) and not Widgets.thoughts(sim, settler).has(outside), "complaining out loud of sleeping outside in May")
	check(Widgets.all_complaints(sim).is_empty(), "complaints on the first day: %s" % [Widgets.all_complaints(sim)])
	_jump(sim, 160)
	check(Widgets.thoughts(sim, settler).has(outside), "saying nothing about sleeping outside in October")
	settler.demeanor = B.Demeanor.HARDY
	check(not Widgets.thoughts(sim, settler).has(outside), "the hardy complain as soon as anyone")
	for each in sim.settlers:
		each.hunger = B.HUNGRY_AT
	var list := Widgets.all_complaints(sim)
	check_eq(list[0], [100, Widgets.COMPLAINTS[B.Complaint.HUNGRY]], "what comes first")


func test_morale_good_things_get_said() -> void:
	var sim := _hungry_colony()
	check(Widgets.all_pleasures(sim).is_empty(), "good thoughts on the first day")
	_kitchen(sim, sim.map.landing - Vector2i(6, 0), 900)
	var bunkhouse := _place(sim, sim.map.landing - Vector2i(12, 0), Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
	_run(sim, 11)
	var said := {}
	for group in Widgets.all_pleasures(sim):
		said[group[1]] = group[0]
	check(said.get(Widgets.PLEASURES[B.Pleasure.HOT_MEAL], 0) > 10, "nobody liked their dinner: %s" % said)
	check_eq(said.get(Widgets.PLEASURES[B.Pleasure.ROOF], 0), int(Defs.DEFS[Defs.BUNKHOUSE]["homes"]), "people glad of a roof")
	_run(sim, B.ROOF_IS_NEW)
	var tenant := sim.settlers.filter(func(each: Settler) -> bool: return each.home != 0)[0] as Settler
	check(not Morale.pleasures(sim, tenant).has(B.Pleasure.ROOF), "still going on about the roof on a dry day in May")
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.RAIN})
	_run(sim, 1)
	check(Morale.pleasures(sim, tenant).has(B.Pleasure.ROOF), "not glad of a roof in the rain")
	sim.apply_command({"type": "dev_weather", "hold": Weather.Hold.DRY})
	for settler in sim.settlers:
		if settler.skill == B.Skill.WOODSMAN:
			var camp := _camp(sim, sim.map.landing - Vector2i(18, 0))
			_send(sim, camp, [settler.id])
			check(Morale.pleasures(sim, settler).has(B.Pleasure.GOOD_AT_IT), "a woodsman who is indifferent to felling")
			break
	sim.last_harvest = sim.day()
	check_eq(sim.settlers.filter(func(each: Settler) -> bool: return Morale.pleasures(sim, each).has(B.Pleasure.HARVEST)).size(), 100, "people glad of the harvest")


func test_morale_moves_a_little_at_a_time() -> void:
	var sim := _hungry_colony()
	for settler in sim.settlers:
		settler.hunger = B.STARVING_AT
	_run(sim, 1)
	for settler in sim.settlers:
		check_eq(settler.morale, 100 - B.LOSES_A_DAY, "morale after a day")
	for settler in sim.settlers:
		settler.hunger = 0
	sim.apply_command({"type": "dev_morale", "percent": 50})
	_run(sim, 1)
	check_eq(Morale.average_morale(sim), 50 + B.REGAINS_A_DAY, "morale after a day of getting better")
	sim.last_harvest = sim.day()
	_run(sim, 1)
	check_eq(Morale.average_morale(sim), 50 + 2 * B.REGAINS_A_DAY + B.NEWS_CHEERS, "morale after a day of good news")


func test_morale_sets_how_fast_people_work() -> void:
	var done: Array[int] = []
	for morale: int in [0, 100]:
		var sim := _hungry_colony()
		var store := _place(sim, sim.map.landing - Vector2i(6, 0))
		_supply(sim, store)
		_staff(sim, store, 30)
		_run(sim, 2)
		var before := store.work
		for i in 2 * B.TICKS_PER_DAY:
			for settler in sim.settlers:
				settler.morale = morale
				settler.refuses = false
				settler.burned = 0  # Or some would stop to eat.
			sim.tick()
		done.append(store.work - before)
	check(absf(done[0] / float(done[1]) - B.SLOWEST / 100.0) < 0.03, "work with no morale and with all of it: %s" % [done])
	var settler := Settler.new()
	var fed := settler.pace()
	check_eq(fed, 100, "how fast people work at their best")
	settler.hunger = B.STARVING_AT
	check_eq(settler.pace(), fed / 2, "how fast the starving work")


func test_morale_at_the_end_of_their_tether_they_refuse_to_work() -> void:
	var sim := _hungry_colony()
	var store := _place(sim, sim.map.landing - Vector2i(6, 0))
	_supply(sim, store)
	_staff(sim, store, 30)
	_run(sim, 2)
	for settler in sim.settlers:
		settler.grief = 1000
	sim.apply_command({"type": "dev_morale", "percent": 5})
	_run(sim, 1.1)
	var before := store.work
	_run(sim, 1)
	check_eq(store.work, before, "work done by people who refuse")
	check_eq(Crews.work_under_way(sim, store)["refusing to work"] + Crews.work_under_way(sim, store)["eating"], 30, "people refusing")
	check_eq(sim.workers_at(store.id).size(), 30, "people who still belong there")
	for settler in sim.settlers:
		settler.grief = 0
	_run(sim, 12)
	check(store.work > before, "they never went back to work")


func test_morale_saves() -> void:
	var sim := _colony(4, true)
	var bunkhouse := _place(sim, sim.map.landing - Vector2i(6, 0), Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": bunkhouse.id})
	_run(sim, 12)
	Health.die(sim, sim.settlers[3], "hunger")
	_run(sim, 2)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "differs on loading")
	for i in sim.settlers.size():
		check_eq(Morale.complaints(loaded, loaded.settlers[i]), Morale.complaints(sim, sim.settlers[i]), "complaints after loading")
	_run(sim, 12)
	_run(loaded, 12)
	check(loaded.to_json() == sim.to_json(), "drifts after loading")


## Everyone would sooner do one kind of work than the rest: their trade, if they have one, and
## never what they can't stand. It cheers them a little, and they are asked for it first.
func test_morale_what_people_would_sooner_do() -> void:
	var sim := _colony()
	var wishes := {}
	for settler in sim.settlers:
		var wish := settler.prefers()
		wishes[wish] = wishes.get(wish, 0) + 1
		check(wish == Defs.Work.NONE or not settler.dislikes(wish) or settler.is_good_at(wish), "%s would sooner do what they hate" % settler.name)
		check(settler.skill == B.Skill.WOODSMAN or not settler.is_woman or wish != Defs.Work.FELLING, "a woman would sooner fell trees")
	check(wishes.size() >= 6, "people want %s" % wishes)
	var fisher: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.prefers() == Defs.Work.FISHING)[0]
	var dock := Building.new()
	dock.kind = Defs.FISHING_STAGE
	dock.done = true
	dock.id = 77
	sim.buildings.append(dock)
	check_eq(sim.settler_by_id(Crews.candidates(sim, dock)[0]).prefers(), Defs.Work.FISHING, "the first choice for a fishing stage")
	fisher.site = 77
	check(Morale.pleasures(sim, fisher).has(B.Pleasure.LIKES_IT), "they don't like it")
