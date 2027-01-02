extends "res://tests/test_colony.gd"
## The chapel, the chaplain and the Sabbath. Shares the helpers of the other colony
## tests, but only runs its own.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Place := preload("res://scripts/sim/place.gd")
const Worship := preload("res://scripts/sim/worship.gd")
const Health := preload("res://scripts/sim/health.gd")
const Orders := preload("res://scripts/sim/orders.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_worship_")


## A colony with a finished chapel near the landing place.
func _with_chapel(sim: Colony) -> Building:
	var chapel := _place(sim, sim.map.landing - Vector2i(8, 0), Defs.CHAPEL)
	sim.apply_command({"type": "dev_finish", "id": chapel.id})
	return chapel


## Runs on to the start of the next day that is or isn't a Sunday.
func _run_to(sim: Colony, sunday: bool) -> void:
	_run(sim, 1)
	while Worship.is_sabbath(sim) != sunday or sim.tick_count % B.TICKS_PER_DAY != 0:
		sim.tick()


func test_worship_one_chaplain() -> void:
	var jamestown := Colony.new()
	jamestown.setup(4, Place.jamestown())
	var priest := Worship.chaplain(jamestown)
	check(priest != null and priest.name == "Robert Hunt", "the chaplain at Jamestown")
	check_eq(priest.demeanor, B.Demeanor.STEADY, "what he is like")
	var sim := _colony()
	check_eq(sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.CHAPLAIN).size(), 1, "chaplains")
	for skill: B.Skill in B.START_SKILLS:
		check_eq(sim.settlers.filter(func(each: Settler) -> bool: return each.skill == skill).size(), B.START_SKILLS[skill], "how many of skill %d" % skill)
	check_eq(Calendar.weekday(0), 4, "14 May 1607 was a Thursday")
	check_eq(Calendar.weekday(3), Calendar.SUNDAY, "and 17 May a Sunday")


func test_worship_the_chapel_eases_grief() -> void:
	var sim := _colony()
	var mourner := sim.settlers[0]
	mourner.demeanor = B.Demeanor.STEADY
	mourner.grief = B.GRIEVES_FOR
	mourner.pos = Vector2(sim.map.landing - Vector2i(3, 0))
	var alone: int = Morale.complaints(sim, mourner)[B.Complaint.GRIEF]
	var chapel := _with_chapel(sim)
	var priest := Worship.chaplain(sim)
	check(Worship.serves(sim, priest) and sim.workers_at(chapel.id) == [priest.id], "the chaplain didn't go to the new chapel")
	check_eq(Morale.complaints(sim, mourner)[B.Complaint.GRIEF], alone * B.CHAPLAIN_EASES / 100, "grief with the chaplain serving")
	check(Morale.pleasures(sim, mourner).has(B.Pleasure.PRAYERS), "they don't find it a comfort")
	var camp := _place(sim, sim.map.landing - Vector2i(20, 0), Defs.LUMBER_CAMP)
	_send(sim, chapel, [])
	check_eq(Morale.complaints(sim, mourner)[B.Complaint.GRIEF], alone * B.EMPTY_CHAPEL_EASES / 100, "grief at the chapel alone")
	check(Crews.needs_people(sim, chapel), "the chapel doesn't ask for anyone")
	_send(sim, camp, [priest.id])
	check_eq(Crews.candidates(sim, chapel).find(priest.id), 99, "the chaplain is busy, and comes last")
	_send(sim, camp, [])
	check_eq(Crews.candidates(sim, chapel)[0], priest.id, "the first choice for a chapel")
	var clerk: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each != priest and each != mourner)[0]
	check_eq(_send(sim, chapel, [clerk.id]), "", "sending someone to read the prayers")
	check_eq(Morale.complaints(sim, mourner)[B.Complaint.GRIEF], alone * B.CHAPEL_EASES / 100, "grief with a layman there")
	check_eq(chapel.workers_full(), 2, "how many can work there")
	mourner.pos = Vector2(chapel.cell + Vector2i(int(B.CHAPEL_REACH) + 4, 0))
	check_eq(Morale.complaints(sim, mourner)[B.Complaint.GRIEF], alone, "grief out of reach of it")
	check(not Morale.pleasures(sim, mourner).has(B.Pleasure.PRAYERS), "a comfort out of reach")


func test_worship_keeping_the_sabbath() -> void:
	var sim := _colony()
	sim.needs_off = false
	check(sim.apply_command({"type": "keep_sabbath", "on": true}) != "", "kept with no chapel")
	check(not Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.NO_SABBATH), "a grievance with no chapel")
	var chapel := _with_chapel(sim)
	check(not Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.NO_SABBATH), "a grievance on a Friday")
	_run_to(sim, true)
	check(Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.NO_SABBATH), "no grievance at working through it")
	var camp := _place(sim, sim.map.landing - Vector2i(20, 0), Defs.LUMBER_CAMP)
	_staff(sim, camp, 5)
	_mark(sim, camp, Rect2i(camp.cell, Vector2i.ONE).grow(12))
	var fire := _place(sim, sim.map.landing - Vector2i(4, 6), Defs.COOK_FIRE)
	sim.apply_command({"type": "dev_finish", "id": fire.id})
	check_eq(sim.apply_command({"type": "keep_sabbath", "on": true}), "", "keeping it")
	check(not Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.NO_SABBATH), "a grievance once it is kept")

	# On Sunday the camp rests and people go to the chapel. Cooks don't rest.
	_run_to(sim, true)
	check(Worship.rests_from(sim, camp) and not Worship.rests_from(sim, fire), "who rests")
	var stage := Building.new()
	stage.kind = Defs.FISHING_STAGE
	stage.done = true
	var hunters := Building.new()
	hunters.kind = Defs.HUNTING_CAMP
	hunters.done = true
	check(not Worship.rests_from(sim, stage) and not Worship.rests_from(sim, hunters), "fishers and hunters rest")
	_run(sim, 0.5)
	var crew := sim.workers_at(camp.id).map(sim.settler_by_id)
	check(crew.all(func(each: Settler) -> bool: return each.task != Settler.Task.CHOP), "felling on the Sabbath")
	var near := sim.settlers.filter(func(each: Settler) -> bool: return WorldMap.distance(each.cell(), chapel.cell) < 10).size()
	check(near > 50, "only %d at the chapel" % near)
	check(Morale.pleasures(sim, sim.settlers[0]).has(B.Pleasure.SABBATH), "nobody is glad of the rest")
	_run_to(sim, false)
	_run(sim, 0.5)
	check(crew.any(func(each: Settler) -> bool: return each.task == Settler.Task.CHOP), "nobody fells on Monday")
	# And they work the faster for it, less so as the week goes on.
	var worker: Settler = crew[0]
	var since := sim.day() - sim.rested_on
	check(since >= 1 and since <= 2 and Calendar.weekday(sim.rested_on) == Calendar.SUNDAY, "rested %d days ago" % since)
	var boost := B.SABBATH_BOOST - (since - 1) * B.SABBATH_FADES
	check_eq(Worship.rested_boost(sim, sim.settlers[0]), boost, "how much faster, %d days on" % since)
	check_eq(Morale.pace(sim, worker), worker.pace() * (100 + boost) / 100, "their pace")
	check(Morale.pleasures(sim, worker).has(B.Pleasure.RESTED), "nobody feels rested")
	_run(sim, 1)
	check_eq(Worship.rested_boost(sim, sim.settlers[0]), boost - B.SABBATH_FADES, "how much faster a day later")
	_run_to(sim, true)
	check_eq(Worship.rested_boost(sim, sim.settlers[0]), 0, "faster on the Sabbath itself")

	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.keeps_sabbath, "the rule is lost on loading")


## Being glad of things adds up to good spirits, for someone content, which makes them
## work faster and keeps sickness off. Low spirits bring it on.
func test_worship_good_spirits() -> void:
	var sim := _colony()
	sim.needs_off = false
	var settler := sim.settlers[0]
	settler.demeanor = B.Demeanor.STEADY
	settler.last_meal = Settler.Meal.HOT
	settler.since_meal = 0
	settler.morale = 100
	check_eq(Morale.good_spirits(sim, settler), B.GLAD[B.Pleasure.HOT_MEAL], "spirits after a hot meal")
	settler.spirits = Morale.good_spirits(sim, settler)
	check_eq(Morale.pace(sim, settler), 100 + settler.spirits, "pace in good spirits")
	check(Health.in_spirits(settler) < 100, "good spirits don't keep sickness off")
	settler.morale = B.SPIRITS_FROM - 1
	check_eq(Morale.good_spirits(sim, settler), 0, "spirits with something to complain of")
	settler.spirits = 0
	settler.morale = 0
	check_eq(Health.in_spirits(settler), 100 + B.GLOOM_SICKENS, "the odds of sickness for the miserable")
	settler.morale = 100
	check_eq(Health.in_spirits(settler), 100, "the odds of sickness for the content")


func test_worship_london_wants_it() -> void:
	var sim := _colony()
	check(Orders.LISTS[1].has(Orders.Order.SABBATH), "London doesn't ask for it")
	check_eq(Orders.progress(sim, Orders.Order.SABBATH), Vector2i(0, 2), "with no church")
	_with_chapel(sim)
	check_eq(Orders.progress(sim, Orders.Order.SABBATH), Vector2i(1, 2), "with a church")
	sim.apply_command({"type": "keep_sabbath", "on": true})
	check(Orders.is_met(sim, Orders.Order.SABBATH), "a church, and the Sabbath kept")

