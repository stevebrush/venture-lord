extends "res://tests/test_colony.gd"
## The engineer: what he works out, in what order, how fast, and what may be built then.
## Shares the helpers of the other colony tests, but only runs its own.

const Advice := preload("res://scripts/view/advice.gd")
const BuildWindow := preload("res://scripts/view/build_window.gd")
const Research := preload("res://scripts/sim/research.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_research_")


## A colony that has nothing worked out, and no troubles.
func _new_colony() -> Colony:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	return sim


func _days_for(kind: String) -> int:
	return Defs.DEFS[kind]["study"]


func _plans_told(sim: Colony) -> Array:
	return sim.warnings.filter(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.PLANS).map(func(given: Dictionary) -> String: return given["building"])


func test_research_what_is_ready_at_the_landing() -> void:
	var sim := _new_colony()
	for kind: String in [Defs.LUMBER_CAMP, Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.FISHING_STAGE, Defs.HUNTING_CAMP, Defs.OUTPOST]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.NONE, "what a %s waits for" % kind)
	for kind: String in [Defs.WELL, Defs.HOUSE, Defs.CHAPEL, Defs.WATCH_HOUSE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.PLANS, "what a %s waits for" % kind)
	check_eq(Construction.waits_for(sim, Defs.KITCHEN), Defs.Unlock.WELL, "what a kitchen waits for first")
	check_eq(Construction.waits_for(sim, Defs.SMOKEHOUSE), Defs.Unlock.HUNTERS, "what a smokehouse waits for first")
	for kind: String in Defs.DEFS:
		check_eq(Defs.DEFS[kind].has("study"), Research.ORDER.has(kind), "whether he works out a %s" % kind)


func test_research_he_works_it_out() -> void:
	var sim := _new_colony()
	var place := sim.map.landing + sim.map.inland() * 8
	var order := {"type": "place_building", "kind": Defs.WELL, "cell": place, "workers": [] as Array[int], "trees": [] as Array[Vector2i]}
	check(sim.apply_command(order).contains("yet"), "a well was dug before he knew how")
	_run(sim, _days_for(Defs.WELL) - 1)
	check_eq(sim.studying, Defs.WELL, "what he does first")
	check(Construction.waits_for(sim, Defs.WELL) == Defs.Unlock.PLANS and _plans_told(sim).is_empty(), "he was done too soon")
	check_eq(Research.days_left(sim, Defs.WELL), 1, "days left")
	_run(sim, 1)
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.NONE, "what a well waits for then")
	check_eq(_plans_told(sim), [Defs.WELL], "what he has told the governor")
	check(sim.studying != "" and sim.studying != Defs.WELL, "he stopped working")
	check(sim.apply_command({"type": "study", "kind": Defs.WELL}) != "", "he can be put to it again")


func test_research_the_player_chooses() -> void:
	var sim := _new_colony()
	_run(sim, 5)
	var before: int = sim.studied[Defs.WELL]
	check_eq(sim.apply_command({"type": "study", "kind": Defs.CHAPEL}), "", "putting him to a chapel")
	_run(sim, 3)
	check_eq([sim.studying, sim.studied[Defs.CHAPEL], sim.studied[Defs.WELL]], [Defs.CHAPEL, 3, before], "what he does, and what he has kept")
	# He isn't called away by troubles from what he was told to do.
	sim.thefts = 1
	_run(sim, 1)
	check_eq(sim.studying, Defs.CHAPEL, "what he does once there are thieves")
	check(sim.apply_command({"type": "study", "kind": Defs.KITCHEN}) != "", "he was put to a kitchen with no well")
	check(sim.apply_command({"type": "study", "kind": Defs.BUNKHOUSE}) != "", "he was put to a bunkhouse, which anyone can build")
	sim.studied[Defs.CHAPEL] = _days_for(Defs.CHAPEL) - 1  # While the water is still good.
	_run(sim, 1)
	check_eq(_plans_told(sim)[0], Defs.CHAPEL, "what he finished first")
	check_eq(sim.studying, Defs.WATCH_HOUSE, "what he turns to when he may choose, with thieves about")


func test_research_troubles_hurry_him() -> void:
	var sim := _new_colony()
	_run(sim, 2)
	check_eq(sim.studying, Defs.WELL, "what he does with no troubles")
	check(not Research.is_pressing(sim, Defs.WATCH_HOUSE), "a watch house is pressing with no thieves")
	var usual := Research.days_left(sim, Defs.WATCH_HOUSE)
	sim.thefts = 1
	check_eq(Research.days_left(sim, Defs.WATCH_HOUSE), ceili(usual / float(B.STUDY_HURRY)), "days for a watch house with thieves about")
	_run(sim, 1)
	check_eq([sim.studying, sim.studied[Defs.WATCH_HOUSE]], [Defs.WATCH_HOUSE, B.STUDY_HURRY], "what he does then, and how much of it")
	# Something else that is pressing doesn't call him away from this.
	sim.catch_gone_bad = B.WARN_ROT
	for i in B.STUDY_CAUGHT:
		sim.settlers[i].sick = 9
		sim.settlers[i].sick_of = Settler.Cause.WATER
	check(Research.is_pressing(sim, Defs.WELL), "a well isn't pressing with people sick of the water")
	_run(sim, 1)
	check_eq(sim.studying, Defs.WATCH_HOUSE, "what he does with two troubles")


func test_research_each_can_be_pressing() -> void:
	var sim := _new_colony()
	for kind in Research.ORDER:
		check(not Research.is_pressing(sim, kind), "a %s is pressing at the landing" % kind)
	sim.catch_gone_bad = B.WARN_ROT
	check(Research.is_pressing(sim, Defs.SMOKEHOUSE), "a smokehouse, with the catch gone bad")
	for i in B.STUDY_DEATHS:
		sim.deaths_lately.append(sim.day())
	check(Research.is_pressing(sim, Defs.CHAPEL), "a chapel, with so many dead")
	for settler in sim.settlers:
		settler.last_meal = Settler.Meal.COLD
	check(Research.is_pressing(sim, Defs.KITCHEN), "a kitchen, with everyone eating cold")
	sim.settlers[0].is_woman = true
	check(Research.is_pressing(sim, Defs.HOUSE), "a house, with families here")


func test_research_is_kept_in_a_save() -> void:
	var sim := _new_colony()
	sim.apply_command({"type": "study", "kind": Defs.HOUSE})
	_run(sim, 4)
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq([loaded.studying, loaded.study_ordered, loaded.studied], [sim.studying, true, sim.studied], "what he was at")
	for each: Colony in [sim, loaded]:
		_run(each, 30)
	check_eq(loaded.to_json(), sim.to_json(), "the two colonies a month later")


func test_research_has_words() -> void:
	var sim := _new_colony()
	for kind in Research.ORDER:
		check(BuildWindow.STUDIED.has(kind) and Advice.PLANS.has(kind), "nothing is said of a %s" % kind)
		var said := Advice.warning(sim, {"kind": Warnings.Kind.PLANS, "day": 0, "building": kind})
		check(said["title"] != "" and said["say"].length() > 40, "of a %s he says '%s'" % [kind, said["say"]])
	# Nobody is told to dig a well before it can be done.
	var foul := {"kind": Warnings.Kind.WATER, "day": 0}
	check(Advice.warning(sim, foul)["say"].contains("engineer"), "of the water, with no plans")
	sim.studied[Defs.WELL] = _days_for(Defs.WELL)
	check(not Advice.warning(sim, foul)["say"].contains("engineer"), "of the water, with plans")
