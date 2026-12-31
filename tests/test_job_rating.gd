extends "res://tests/test_colony.gd"
## How good a place is to work at, and how people choose by it, where they choose their own work.

const Choosing := preload("res://scripts/sim/choosing.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const RatingLook := preload("res://scripts/view/rating_look.gd")

const FAR_OFF := 40  ## Cells inland, too far from the landing place for anything there to count.


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_rating_")


func _choosers() -> Colony:
	var sim := _colony()
	sim.unlock_all = true
	sim.picks_work = true
	sim.needs_off = false
	sim.apply_command({"type": "dev_reveal"})
	return sim


## Something finished, as near to a cell as there is room for it.
func _stands(sim: Colony, kind: String, near: Vector2i) -> Building:
	for reach in 14:
		for cell in WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(reach)):
			if Construction.placement_problem(sim, kind, cell) == "":
				var made := Construction.add_building(sim, kind, cell, 0)
				made.delivered = int(made.def()["timber"])
				Construction.finish(sim, made)
				return made
	check(false, "no room for a %s" % kind)
	return null


func test_rating_parts() -> void:
	var sim := _choosers()
	var town := sim.map.landing + sim.map.inland() * 6
	var shop := _stands(sim, Defs.SMOKEHOUSE, town)
	check(JobRating.parts(sim, shop.rect()).is_empty(), "what tents and barrels give")
	_stands(sim, Defs.COOK_FIRE, town)
	check_eq(JobRating.parts(sim, shop.rect()), [JobRating.Part.FOOD] as Array[JobRating.Part], "what a cook fire gives")
	check(JobRating.served(sim, Defs.BUNKHOUSE, shop.rect().grow(1)).has(shop), "a bunkhouse there would serve nobody")
	var bunks := _stands(sim, Defs.BUNKHOUSE, town)
	var sail := _stands(sim, Defs.SAIL_CHURCH, town)
	var house := _stands(sim, Defs.PUBLIC_HOUSE, town)
	check_eq(Choosing.rating(sim, shop), 3, "with a bed, a fire and a sail to pray under")
	check(house.done and JobRating.part_of(Defs.PUBLIC_HOUSE) < 0, "a public house counts")
	check_eq(RatingLook.words(JobRating.parts(sim, shop.rect())), "Prime", "in words")
	sail.closed = true
	check_eq(Choosing.rating(sim, shop), 2, "with the sail shut")
	check_eq(RatingLook.words(JobRating.parts(sim, shop.rect())), "Good. No place to pray nearby", "in words")
	bunks.closed = true
	check_eq(RatingLook.missing(JobRating.parts(sim, shop.rect())), "bed or place to pray", "what is missing")


## Nobody goes where there is nothing, until something is built there, and a sign says so after some days.
func test_rating_too_far() -> void:
	var sim := _choosers()
	sim.buildings[0].add(B.Good.TIMBER, -sim.buildings[0].amount(B.Good.TIMBER) + 40)
	sim.buildings[0].add(B.Good.FOOD, 600)
	var camp := _stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * FAR_OFF)
	check_eq(Choosing.rating(sim, camp), 0, "its rating")
	_run(sim, 2)
	check(sim.workers_at(camp.id).is_empty(), "people go to a place with nothing near")
	check(not Crews.needs_people(sim, camp), "the sign comes at once")
	check_eq(Choosing.held(sim, camp), Choosing.Held.FAR, "why nobody comes")
	_run(sim, 2)
	check(Crews.needs_people(sim, camp), "no sign says that nobody comes")
	check_eq(JobRating.served(sim, Defs.BUNKHOUSE, camp.rect().grow(2)), [camp] as Array[Building], "what a bunkhouse there would serve")
	var site := Construction.add_building(sim, Defs.HOUSE, _room_near(sim, Defs.HOUSE, camp.cell), 0)
	check(not Choosing.is_too_far(sim, site), "nobody would build there")
	Construction.finish(sim, site)
	check_eq(Choosing.rating(sim, camp), 1, "its rating with a house")
	_run(sim, 1)
	check(not sim.workers_at(camp.id).is_empty(), "nobody comes when there are beds")
	check(not Crews.needs_people(sim, camp), "the sign stays")


func _room_near(sim: Colony, kind: String, near: Vector2i) -> Vector2i:
	for reach in 10:
		for cell in WorldMap.cells_in(Rect2i(near, Vector2i.ONE).grow(reach)):
			if Construction.placement_problem(sim, kind, cell) == "":
				return cell
	return near


## Urgent work comes first, wherever it is, and then the best-rated.
func test_rating_order() -> void:
	var sim := _choosers()
	var landing := sim.buildings[0]
	landing.add(B.Good.FOOD, 900)
	landing.add(B.Good.TIMBER, -landing.amount(B.Good.TIMBER) + 40)
	landing.closed = true
	var hunters := _stands(sim, Defs.HUNTING_CAMP, sim.map.landing + sim.map.inland() * FAR_OFF)
	Choosing.look_round(sim)
	check(sim.workers_at(hunters.id).is_empty(), "they hunt far off with plenty to eat")
	var near := _stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * 7)
	_stands(sim, Defs.SAIL_CHURCH, near.cell)
	_stands(sim, Defs.HOUSE, near.cell)
	var far := _stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * FAR_OFF - sim.map.leftward() * 12)
	_stands(sim, Defs.HOUSE, far.cell)
	check_eq([Choosing.rating(sim, near), Choosing.rating(sim, far)], [2, 1], "their ratings")
	for settler: Settler in sim.settlers.slice(12):
		settler.refuses = true
	Choosing.look_round(sim)
	check(sim.workers_at(near.id).size() > sim.workers_at(far.id).size(), "the better place gets no more people")
	for settler in sim.settlers:
		Crews.send_home(sim, settler)
	landing.add(B.Good.FOOD, -landing.amount(B.Good.FOOD) + 5)
	Choosing.look_round(sim)
	check(Choosing.is_urgent(sim, hunters), "getting food isn't urgent with next to none")
	check_eq(sim.workers_at(hunters.id).size(), Choosing.limit(sim, hunters), "hunters when it is urgent")


func test_rating_enough() -> void:
	var sim := _choosers()
	var camp := _stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * 7)
	sim.buildings[0].add(B.Good.TIMBER, 400)
	Choosing.look_round(sim)
	check_eq(Choosing.held(sim, camp), Choosing.Held.NOT_NEEDED, "why nobody comes")
	check(sim.workers_at(camp.id).is_empty(), "they fell more than anyone needs")
	camp.missed = 9
	check(not Crews.needs_people(sim, camp), "a sign asks for people that nobody needs")


func test_rating_saved() -> void:
	var sim := _choosers()
	_stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * FAR_OFF)
	_run(sim, 4)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")


## A place never lacks what it gives itself, what is being built counts for the lines, and people go to a hot meal if it is near.
func test_rating_lines() -> void:
	var sim := _choosers()
	var town := sim.map.landing + sim.map.inland() * 6
	var house := _stands(sim, Defs.PUBLIC_HOUSE, town)
	var kitchen := _stands(sim, Defs.OUTPOST, town)
	check(JobRating.parts_for(sim, kitchen).has(JobRating.Part.FOOD), "an outpost has no food nearby")
	kitchen.done = false
	check(JobRating.parts_for(sim, kitchen).has(JobRating.Part.FOOD), "nor while it is being built")
	sim.buildings.erase(kitchen)
	var bunks := _stands(sim, Defs.BUNKHOUSE, town)
	bunks.done = false
	check_eq(JobRating.closest(sim, house.rect(), JobRating.Part.BED), null, "a bed that isn't built")
	check_eq(JobRating.closest(sim, house.rect(), JobRating.Part.BED, true), bunks, "one that is being built, for the lines")
	check(not JobRating.parts_for(sim, house).has(JobRating.Part.BED) and JobRating.parts_for(sim, house, true).has(JobRating.Part.BED), "the rating to come")
	check(not JobRating.served(sim, Defs.BUNKHOUSE, bunks.rect()).has(house), "a bunkhouse serves a public house")
	check(JobRating.wants(bunks).is_empty() and JobRating.wants(house).is_empty(), "a service needs something near it")
	check_eq(JobRating.closest(sim, house.rect(), JobRating.Part.FOOD), null, "the landing place counts as a meal")
	var fire := _stands(sim, Defs.COOK_FIRE, house.cell + sim.map.inland() * 8)
	check_eq(JobRating.closest(sim, house.rect(), JobRating.Part.FOOD), fire, "where they eat with a fire near")
	check(JobRating.is_rated(_stands(sim, Defs.HOG_PEN, town)), "a hog pen has no rating")


## Services need nothing near them, and get their staff before any work site. Carpenters and nurses only come when they are needed.
func test_rating_services() -> void:
	var sim := _choosers()
	var landing := sim.buildings[0]
	landing.add(B.Good.FOOD, 900)
	landing.add(B.Good.TIMBER, -landing.amount(B.Good.TIMBER) + 40)
	landing.closed = true
	var town := sim.map.landing + sim.map.inland() * 7
	var camp := _stands(sim, Defs.LUMBER_CAMP, town)
	_stands(sim, Defs.BUNKHOUSE, town)
	var house := _stands(sim, Defs.PUBLIC_HOUSE, sim.map.landing + sim.map.inland() * FAR_OFF)
	var shop := _stands(sim, Defs.WORKSHOP, town)
	var ward := _stands(sim, Defs.SICK_HOUSE, town)
	check(JobRating.is_rated(camp) and not JobRating.is_service(camp), "a lumber camp is a service")
	check(JobRating.is_service(house) and not JobRating.is_rated(house), "a public house is a work site")
	check(not Choosing.is_too_far(sim, house), "a public house can be too remote")
	for settler in sim.settlers:
		settler.refuses = settler.id != sim.settlers[0].id
		settler.sick = 0
	Choosing.look_round(sim)
	check_eq(sim.settlers[0].site, house.id, "the only one who works goes to the public house")
	check(sim.workers_at(shop.id).is_empty() and sim.workers_at(ward.id).is_empty(), "somebody goes where the player hires")


## Whoever takes up work on their way to bed turns round at once, and a shift begins when they get there.
func test_rating_sets_off_at_once() -> void:
	var sim := _choosers()
	sim.buildings[0].add(B.Good.FOOD, 600)
	var fire := _stands(sim, Defs.COOK_FIRE, sim.map.landing + sim.map.inland() * 12)
	var someone := sim.settlers[0]
	someone.task = Settler.Task.WANDER
	someone.path = sim.map.find_path(someone.cell(), sim.map.landing + sim.map.inland() * 5)
	Choosing._go(sim, someone, {"building": fire, "there": 0, "names": {}})
	check(someone.task == Settler.Task.NONE and someone.path.is_empty(), "they go to bed first")
	var whole := someone.shift
	someone.task = Settler.Task.BUILD
	someone.path = [Vector2i.ZERO, Vector2i.ONE]
	Shifts.update(sim)
	check_eq(someone.shift, whole, "a shift, on the way")
	someone.path.clear()
	Shifts.update(sim)
	check_eq(someone.shift, whole - 1, "a shift, once there")


## Whoever spends all the lumber before there is a cook fire can still get more, however remote the camp is.
func test_rating_low_lumber_is_urgent() -> void:
	var sim := _choosers()
	sim.buildings[0].add(B.Good.FOOD, 600)
	var camp := _stands(sim, Defs.LUMBER_CAMP, sim.map.landing + sim.map.inland() * 12)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": -9999})
	check_eq(Choosing.rating(sim, camp), 0, "what is near the camp")
	check(Choosing.is_urgent(sim, camp), "felling can wait, with no lumber at all")
	Choosing.look_round(sim)
	check(not sim.workers_at(camp.id).is_empty(), "nobody fells trees")
	sim.buildings[0].add(B.Good.TIMBER, Choosing.LOW_LUMBER)
	check(Choosing.is_too_far(sim, camp), "it is urgent with lumber to spare")
