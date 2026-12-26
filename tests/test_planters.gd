extends "res://tests/test_case.gd"
## The real people of Jamestown: who comes with which ship, and that their names change
## nothing about how the game goes.

const Defs := preload("res://scripts/sim/building_defs.gd")
const Crews := preload("res://scripts/sim/crews.gd")
const Building := preload("res://scripts/sim/building.gd")
const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Place := preload("res://scripts/sim/place.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Worship := preload("res://scripts/sim/worship.gd")


func _jamestown(seed_value := 1) -> Colony:
	var sim := Colony.new()
	sim.setup(seed_value, Place.jamestown())
	return sim


func _named(sim: Colony, name: String) -> Settler:
	for settler in sim.settlers:
		if settler.name == name:
			return settler
	return null


func _count(list: Dictionary) -> int:
	var total := 0
	for trade: String in list:
		total += list[trade].size()
	return total


func _all_different(sim: Colony) -> bool:
	var names := {}
	for settler in sim.settlers:
		names[settler.name] = true
	return names.size() == sim.settlers.size()


func test_the_lists() -> void:
	var names := Planters.names()
	var once := {}
	for name in names:
		check(not once.has(name), "%s is there twice" % name)
		once[name] = true
	check(not once.has("Robert Hunt"), "the chaplain is there as well as in place.gd")
	check(_count(Planters.LANDED) >= 80 and _count(Planters.LANDED) < 100, "%d who landed" % _count(Planters.LANDED))


func test_who_landed() -> void:
	for seed_value in 5:
		var sim := _jamestown(seed_value)
		var skills := {}
		for settler in sim.settlers:
			skills[settler.skill] = skills.get(settler.skill, 0) + 1
			if settler.trade != "":
				var skill: B.Skill = Planters.SKILLS.get(settler.trade, B.Skill.NONE)
				check(settler.skill == skill or settler.trade == Planters.OUTDOORS, "%s, a %s, has skill %d" % [settler.name, settler.trade, settler.skill])
		for trade: String in Planters.LANDED:
			for name: String in Planters.LANDED[trade]:
				var who := _named(sim, name)
				check(who != null and who.trade == trade, "game %d: no %s called %s" % [seed_value, trade, name])
		check_eq(sim.settlers.size(), 104, "everyone")
		check(_all_different(sim), "two have the same name")
		check_eq([skills[B.Skill.CARPENTER], skills[B.Skill.WOODSMAN]], [B.START_SKILLS[B.Skill.CARPENTER], B.START_SKILLS[B.Skill.WOODSMAN]], "carpenters and woodsmen")
		check_eq(Worship.chaplain(sim).name, "Robert Hunt", "the chaplain")
		var proud := sim.settlers.filter(func(each: Settler) -> bool: return each.demeanor == B.Demeanor.PROUD and each.skill == B.Skill.NONE)
		check(proud.all(func(each: Settler) -> bool: return each.trade in ["captain", "gentleman"]), "a proud man who is no gentleman")


func test_who_came_with_the_first_supply() -> void:
	var sim := _jamestown()
	for i in Planters.SHIPS.size():
		var before := sim.settlers.size()
		Newcomers.bring_settlers(sim, [60, 40][i], 0, true, Planters.aboard(i))
		var came := sim.settlers.slice(before)
		var known := came.filter(func(each: Settler) -> bool: return each.name in Planters.names())
		check_eq(known.size(), _count(Planters.SHIPS[i]), "ship %d: those whose names are known" % i)
		check_eq(came.filter(func(each: Settler) -> bool: return each.skill == B.Skill.COOPER).size(), 1, "ship %d: coopers" % i)
		check(_all_different(sim), "ship %d: two have the same name" % i)
	check_eq(_named(sim, "John Lewis").skill, B.Skill.COOPER, "the cooper's trade")
	check(_named(sim, "Matthew Scrivener").id < _named(sim, "Walter Russell").id, "who came first")
	check(Planters.aboard(2).is_empty(), "names for the second supply")


func test_the_ships_bring_them() -> void:
	var sim := _jamestown()
	sim.ship.at = sim.ship.At.SEA  # The one that brought them has gone.
	sim.apply_command({"type": "dev_ship"})
	for i in 5 * B.TICKS_PER_DAY:
		if not sim.ship.landings.is_empty():
			break
		sim.tick()
	check(_named(sim, "Matthew Scrivener") != null, "he isn't on the first ship")
	check(_named(sim, "Walter Russell") == null, "he is on the wrong one")


func test_survival_has_made_up_people() -> void:
	var sim := Colony.new()
	sim.setup(1)
	check(sim.settlers.all(func(each: Settler) -> bool: return each.trade == ""), "real trades")
	check(_named(sim, "Old Edward") == null, "real people")


func test_what_they_are_called() -> void:
	var sim := _jamestown()
	check_eq(Widgets.trade(_named(sim, "George Percy")), "gentleman", "a gentleman")
	check_eq(Widgets.trade(_named(sim, "Edward Brinto")), "mason", "a mason")
	check(Widgets.trade_note(_named(sim, "Edward Brinto")).contains("carpenter"), "what a mason is good for")
	check_eq(Widgets.trade_note(_named(sim, "William Laxton")), "", "a carpenter needs no explaining")
	check_eq(Widgets.trade(Worship.chaplain(sim)), "chaplain", "the chaplain")
	check_eq(Widgets.trade(_named(sim, "George Cassen")), "woodsman", "a laborer who fells trees")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json() and _named(loaded, "James Read").trade == "blacksmith", "on loading")


## Woodsmen go to a lumber camp before anyone, whatever they are like, and gentlemen last of
## those with no trade of their own here.
func test_woodsmen_go_first() -> void:
	for seed_value in 4:
		var sim := Colony.new()
		sim.setup(seed_value, Place.jamestown())
		var spot := sim.map.landing - Vector2i(12, 4)
		var plan := Building.new()
		plan.kind = Defs.LUMBER_CAMP
		plan.cell = spot
		var order := Crews.candidates(sim, plan).map(func(id: int) -> Settler: return sim.settler_by_id(id))
		var woodsmen := sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.WOODSMAN)
		check(order.slice(0, woodsmen.size()).all(func(each: Settler) -> bool: return each.skill == B.Skill.WOODSMAN), "map %d: someone goes before the woodsmen" % seed_value)
		for each: Settler in woodsmen:
			each.demeanor = B.Demeanor.PROUD
			check(not each.dislikes(Defs.Work.FELLING), "%s hates the work they know" % each.name)
		var next: Settler = order[woodsmen.size()]
		check(next.trade != "gentleman", "map %d: %s, a gentleman, is sent next" % [seed_value, next.name])
