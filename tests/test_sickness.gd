extends "res://tests/test_staff.gd"
## Where sickness comes from in Survival, and the sick house.

const Health := preload("res://scripts/sim/health.gd")
const Needs := preload("res://scripts/sim/needs.gd")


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
	var tainted := sim.settlers.filter(func(each: Settler) -> bool: return each.taints[Settler.Cause.WATER] > 0)
	check(not tainted.is_empty(), "nobody has drunk anything bad")
	check(tainted.all(func(each: Settler) -> bool: return sim.building_by_id(each.taint_from[Settler.Cause.WATER]) != null), "no place to blame")


## However many are sick, the sick house takes a surgeon off a ship. One always offers while there are many.
func test_sickness_waits_for_a_surgeon() -> void:
	var sim := _survival()
	for i in sim.settlers.size() / 4:
		sim.settlers[i].sick = 99
	_run(sim, 2)
	check_eq(Construction.waits_for(sim, Defs.SICK_HOUSE), Defs.Unlock.CARD, "with many sick, and no surgeon")
	sim.hands = 0
	Cards.deal(sim, false)
	check(not _dealt(sim).has(Cards.Card.SURGEON), "one comes with the first three")
	sim.tick_count = 230 * B.TICKS_PER_DAY
	for i in 4:
		Cards.deal(sim, false)
		check(_dealt(sim).has(Cards.Card.SURGEON) and sim.hand.size() <= 4, "none offers, with many sick")
	Cards.take(sim, Cards.Card.SURGEON, "Somebody New")
	check_eq(Construction.waits_for(sim, Defs.SICK_HOUSE), Defs.Unlock.NONE, "once there is one")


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
