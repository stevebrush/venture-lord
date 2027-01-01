extends "res://tests/test_staff.gd"
## Where sickness comes from in Survival, and the sick house.

const Health := preload("res://scripts/sim/health.gd")
const Asks := preload("res://scripts/view/asks.gd")
const Signs := preload("res://scripts/view/map/signs.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_sickness_")


## Each of the sick is counted at the place that did it, under one of four causes.
func test_sickness_sources() -> void:
	var sim := _town()
	var fire := _built(sim, Defs.COOK_FIRE, 8)
	var home := _built(sim, Defs.BUNKHOUSE, 14)
	for i in 3:
		Health.taint(sim.settlers[i], Settler.Cause.WATER, 10, fire.id)
		Health.fall_sick(sim, sim.settlers[i], Settler.Cause.WATER)
	Health.taint(sim.settlers[3], Settler.Cause.MARSH, 10, home.id)
	Health.fall_sick(sim, sim.settlers[3], Settler.Cause.MARSH)
	Health.fall_sick(sim, sim.settlers[4], Settler.Cause.BODIES)
	Health.fall_sick(sim, sim.settlers[5], Settler.Cause.WOUND)
	sim.tick()
	var found := Health.sources(sim)
	check_eq(found.size(), 3, "how many places: %s" % [found])
	check(found[0]["place"] == fire.id and found[0]["count"] == 3 and found[0]["group"] == Health.Group.WATER, "the fire isn't blamed most: %s" % [found[0]])
	check(found.any(func(each: Dictionary) -> bool: return each["place"] == home.id and each["group"] == Health.Group.AIR), "the marsh isn't blamed")
	check_eq(Health.groups(sim), {Health.Group.WATER: 3, Health.Group.AIR: 2} as Dictionary[Health.Group, int], "by cause")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(Health.sources(loaded), found, "after loading")


## A meal is blamed on where it was eaten.
func test_sickness_meals_are_blamed() -> void:
	var sim := _town()
	sim.needs_off = false
	sim.tick_count = 90 * B.TICKS_PER_DAY  # In summer, when the shore is foul.
	_run(sim, 6)
	var tainted := sim.settlers.filter(func(each: Settler) -> bool: return each.taint_from[Settler.Cause.WATER] > 0)
	check(not tainted.is_empty(), "nobody has drunk anything bad")
	check(tainted.all(func(each: Settler) -> bool: return sim.building_by_id(each.taint_from[Settler.Cause.WATER]) != null), "no place to blame")


## Each foul meal is a chance of falling sick by the next morning, and nothing of it is left after that. Sweet water does no harm.
func test_sickness_by_the_meal() -> void:
	var sim := _town()
	var one := sim.settlers[0]
	check_eq(Water.harm(sim, B.Water.SWEET), 0, "harm in sweet water")
	check(Water.harm(sim, B.Water.POOR) < Water.harm(sim, B.Water.FOUL) and Water.harm(sim, B.Water.FOUL) < Water.harm(sim, B.Water.UNBEARABLE), "worse water isn't worse")
	one.since_meal = 0
	for water: B.Water in [B.Water.POOR, B.Water.FOUL]:
		one.drank = Water.harm(sim, water)
		check_eq(Morale.complaints(sim, one).has(B.Complaint.FOUL_WATER), water == B.Water.FOUL, "minding water of %d" % water)
	Health.drink(sim, one, 0, 1)
	check_eq(one.drank_foul, 0, "left by a clean meal")
	Health.drink(sim, one, 1, 1)
	Health.update_health(sim, one)
	check_eq([one.drank_foul, one.taints[Settler.Cause.WATER]], [0, 0], "left of a foul one the next day")
	one.sick = 0
	Health.drink(sim, one, 10000000, 1)
	Health.update_health(sim, one)
	check(one.sick > 0 and one.sick_of == Settler.Cause.WATER and one.sick_at == 1, "a meal that was sure to didn't sicken them")


## The next meal with clean water ends the complaint about the last one, whoever cooks it.
func test_sickness_complaint_ends() -> void:
	var sim := _town()
	var fire := _built(sim, Defs.COOK_FIRE, 8)
	var one := sim.settlers[0]
	for harm: int in [Water.harm(sim, B.Water.FOUL), 0]:
		fire.cooked = 20 * B.MEAL
		fire.taint = harm
		one.hunger = 10 * B.TICKS_PER_DAY
		one.burned = one.hunger
		check(Food._serve(sim, one, fire), "no meal")
		check_eq(Morale.complaints(sim, one).has(B.Complaint.FOUL_WATER), harm > 0, "minding the water after a meal with harm of %d" % harm)


## Cooks throw out foul water, and what was made with it, once they bring better. Worse, fetched before, is poured away.
func test_sickness_old_water_goes() -> void:
	var sim := _town()
	var fire := _built(sim, Defs.COOK_FIRE, 8)
	var best: int = Water.water_for(sim, fire)["water"]
	check(best < B.Water.UNBEARABLE, "no better water to be had")
	fire.add(B.Good.WATER, 5 - fire.amount(B.Good.WATER))
	fire.foul = 5 * B.Water.UNBEARABLE
	fire.cooked = 10 * B.MEAL
	fire.taint = Water.harm(sim, B.Water.UNBEARABLE)
	check(not Kitchens.pour(sim, fire, B.Water.UNBEARABLE), "they keep the worse")
	check(Kitchens.pour(sim, fire, best), "they don't keep the better")
	check_eq([fire.amount(B.Good.WATER), fire.foul, fire.cooked, fire.taint], [0, 0, 0, 0], "what is left of the old")
	fire.cooked = B.MEAL
	fire.taint = Water.harm(sim, best)
	check(Kitchens.pour(sim, fire, best) and fire.cooked == B.MEAL, "good meals are thrown out")


## With one in ten sick, an adviser thinks of a tent for them. It takes a surgeon off a ship to make it a sick house, and one
## always offers while there are many sick.
func test_sickness_tent() -> void:
	var sim := _survival()
	check_eq(Construction.waits_for(sim, Defs.SICK_TENT), Defs.Unlock.TROUBLE, "before anyone is sick")
	sim.tick_count = 12 * B.TICKS_PER_DAY
	sim.needs_off = false
	for i in sim.settlers.size() / 4:
		sim.settlers[i].sick = 99
	_run(sim, 8)
	sim.needs_off = true
	check_eq(Construction.waits_for(sim, Defs.SICK_TENT), Defs.Unlock.NONE, "with many sick")
	check_eq(Construction.waits_for(sim, Defs.SICK_HOUSE), Defs.Unlock.LATER, "nobody builds a sick house from nothing")
	sim.hands = 0
	Cards.deal(sim, false)
	check(not _dealt(sim).has(Cards.Card.SURGEON), "one comes with the first three")
	sim.tick_count = 230 * B.TICKS_PER_DAY
	for i in 4:
		Cards.deal(sim, false)
		check(_dealt(sim).has(Cards.Card.SURGEON) and sim.hand.size() <= 4, "none offers, with many sick")
	sim.ship.is_real = true
	Cards.deal(sim, false)
	check(not _dealt(sim).has(Cards.Card.SURGEON), "one offers at Jamestown")


## The tent takes in the sick and saves none of them. Once it is a sick house, it does.
func test_sickness_tent_becomes_a_house() -> void:
	var sim := _town()
	var tent := _built(sim, Defs.SICK_TENT, 12)
	sim.unlock_all = false
	sim.needs_off = false
	for i in 3:
		Health.fall_sick(sim, sim.settlers[i], Settler.Cause.WATER, Vector2i(60, 60))
	_run(sim, 4)
	var lying := sim.settlers.filter(Needs.in_a_ward)
	check(not lying.is_empty() and lying.all(func(each: Settler) -> bool: return each.to_id == tent.id), "nobody lies there")
	check(lying.all(func(each: Settler) -> bool: return Needs.danger(sim, each) == 100), "it saves them")
	check(not Staff.is_place(sim, tent) and not tent.takes_workers(), "a tent wants nurses")
	sim.buildings[0].add(B.Good.TIMBER, 100)
	check(sim.apply_command({"type": "upgrade", "id": tent.id, "on": true}) != "", "with no surgeon")
	Cards.take(sim, Cards.Card.SURGEON, "Somebody New")
	var lumber := sim.total_stored(B.Good.TIMBER)
	check_eq(sim.apply_command({"type": "upgrade", "id": tent.id, "on": true}), "", "with one")
	check_eq(lumber - sim.total_stored(B.Good.TIMBER), Upgrades.cost(tent), "what it takes")
	sim.tick()
	check(Needs.visitors(sim, tent).is_empty(), "somebody lies there while it is built")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")
	_run(sim, 40)
	check_eq(tent.kind, Defs.SICK_HOUSE, "what it is now")
	check(tent.done and not tent.upgrading and Staff.is_place(sim, tent), "it isn't open")
	check(Needs.danger(sim, sim.settlers[0]) < 100 or not Needs.in_a_ward(sim.settlers[0]), "it saves nobody")
	check(sim.settlers.any(func(each: Settler) -> bool: return Staff.is_trade(each, tent)), "nobody knows nursing")


func test_sickness_beds() -> void:
	var sim := _town()
	var ward := _built(sim, Defs.SICK_HOUSE, 20)
	sim.needs_off = false
	var beds: int = Needs.SEATS[Defs.SICK_HOUSE]
	for i in beds + 3:
		Health.fall_sick(sim, sim.settlers[i], Settler.Cause.WATER, Vector2i(30, 30))
	_run(sim, 3)
	check_eq(Needs.visitors(sim, ward).size(), beds, "beds taken")
	check(Needs.sick_at_home(sim) >= 3, "nobody is sick at home")


## Once every tent is full, one sign says how many have no bed. How long the walk is goes by how far off a tent is.
func test_sickness_full_tents_ask_for_more() -> void:
	var sim := _town()
	var near := _built(sim, Defs.SICK_TENT, 12)
	var far := _built(sim, Defs.SICK_TENT, 30)
	sim.needs_off = false
	check(Needs.walk_to_ward(sim, near.rect()) > 0.0, "it takes the sick no time")
	check(Needs.walk_to_ward(sim, far.rect()) > Needs.walk_to_ward(sim, near.rect()), "the farther one is no longer a walk")
	var beds: int = Needs.SEATS[Defs.SICK_TENT] * 2
	for i in beds:
		Health.fall_sick(sim, sim.settlers[i], Settler.Cause.WATER, Vector2i(30, 30))
	_run(sim, 1)
	check_eq(Needs.without_a_bed(sim), 0, "without a bed while there is room")
	for i in 4:
		Health.fall_sick(sim, sim.settlers[beds + i], Settler.Cause.WATER, Vector2i(30, 30))
	sim.revision += 1
	var asked := Asks.all(sim, []).filter(func(one: Array) -> bool: return one[0] == Signs.Kind.NO_SICK_BED)
	check_eq(asked, [[Signs.Kind.NO_SICK_BED, near, Needs.without_a_bed(sim)]], "the signs")
	check(Needs.without_a_bed(sim) >= 4, "everyone has a bed")
	check_eq(Widgets.bedless(12), "Full. 12 more sick have no bed. Build 2 more tents", "what it says")
	check(Widgets.not_for_a_tent(sim).contains("foul water"), "it doesn't say what a tent can't stop")
