extends "res://tests/test_colony.gd"
## The first autumn at Jamestown: the sail that they pray under, the governor's own store, and the
## watch after the first thief. Shares the helpers of the other colony tests, but only runs its own.

const Health := preload("res://scripts/sim/health.gd")
const Place := preload("res://scripts/sim/place.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Worship := preload("res://scripts/sim/worship.gd")

const SEPTEMBER := 112  ## The 3rd.


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_autumn_")


func _jamestown() -> Colony:
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	return sim


## In September, with this many dead and spirits like this.
func _in_september(dead: int, morale: int) -> Colony:
	var sim := _jamestown()
	sim.tick_count = SEPTEMBER * B.TICKS_PER_DAY
	for i in dead:
		Health.die(sim, sim.settlers.back(), "sickness")
	for settler in sim.settlers:
		settler.morale = morale
	return sim


func test_autumn_a_sail_to_pray_under() -> void:
	var sim := _colony()
	var early := _jamestown()
	check_eq(Construction.waits_for(early, Defs.SAIL_CHURCH), Defs.Unlock.TOLD, "what it waits for at Jamestown")
	Warnings.say(early, Warnings.Kind.SAIL, Defs.SAIL_CHURCH)
	check_eq(Construction.waits_for(early, Defs.SAIL_CHURCH), Defs.Unlock.NONE, "what it waits for once they ask")
	check(sim.apply_command({"type": "keep_sabbath", "on": true}) != "", "the Sabbath is kept with nowhere to pray")
	var sail := _place(sim, sim.map.landing - Vector2i(8, 0), Defs.SAIL_CHURCH)
	sim.apply_command({"type": "dev_finish", "id": sail.id})
	var priest := Worship.chaplain(sim)
	check_eq(priest.site, sail.id, "where the chaplain works")
	check_eq(Worship.eases_to(sim, sail), B.CHAPLAIN_SAIL_EASES, "how much it eases with him there")
	check(B.CHAPLAIN_SAIL_EASES > B.CHAPLAIN_EASES and B.SAIL_EASES > B.CHAPEL_EASES, "a sail does as much as a chapel")
	check_eq(sim.apply_command({"type": "keep_sabbath", "on": true}), "", "keeping the Sabbath under it")
	# A proper church takes its place, and its chaplain.
	var chapel := _place(sim, sim.map.landing - Vector2i(16, 0), Defs.CHAPEL)
	sim.apply_command({"type": "dev_finish", "id": chapel.id})
	check_eq(priest.site, chapel.id, "where he goes when there is a chapel")
	check(sim.building_by_id(sail.id) == null or sail.dismantling, "the sail is still up")
	check(sim.keeps_sabbath, "the Sabbath was given up")


func test_autumn_they_ask_for_the_sail() -> void:
	var sim := _jamestown()
	check(not Warnings.is_so(sim, Warnings.Kind.SAIL), "they ask for it while all is well")
	for settler in sim.settlers:
		settler.morale = B.WARN_SPIRITS - 1
	check(Warnings.is_so(sim, Warnings.Kind.SAIL), "nobody asks for it")
	sim.ship.landings.append({"day": 0, "met": [], "missed": [], "food": 0, "people": 0, "wives": 0})
	sim.ship.step = 99
	check(not Warnings.is_so(sim, Warnings.Kind.SAIL), "they ask for a sail when they could have a chapel")


## A guard needs no engineer, nor a ship: but it takes a theft for anyone to think of it.
func test_autumn_the_watch_after_a_thief() -> void:
	var sim := _jamestown()
	check_eq(Construction.waits_for(sim, Defs.WATCH_HOUSE), Defs.Unlock.TROUBLE, "what it waits for at first")
	sim.tick_count = SEPTEMBER * B.TICKS_PER_DAY
	sim.thefts = 1
	for i in 12:
		Warnings.new_day(sim)
	check(sim.warnings.any(func(given: Dictionary) -> bool: return given["kind"] == Warnings.Kind.THEFT), "nobody speaks of the thief")
	check_eq(Construction.waits_for(sim, Defs.WATCH_HOUSE), Defs.Unlock.NONE, "what it waits for after a theft")


func test_autumn_who_is_accused() -> void:
	for each: Array in [[B.STORE_DEATHS, 20, true], [B.STORE_DEATHS - 1, 20, false], [B.STORE_DEATHS, 90, false]]:
		var sim := _in_september(each[0], each[1])
		PrivateStore.new_day(sim)
		check_eq(PrivateStore.is_asked(sim), each[2], "whether they ask, with %d dead and spirits at %d" % [each[0], each[1]])
	var summer := _in_september(B.STORE_DEATHS, 20)
	summer.tick_count = 77 * B.TICKS_PER_DAY
	PrivateStore.new_day(summer)
	check(not PrivateStore.is_asked(summer), "they ask in July")
	var survival := _colony()
	survival.tick_count = SEPTEMBER * B.TICKS_PER_DAY
	for i in B.STORE_DEATHS:
		Health.die(survival, survival.settlers.back(), "sickness")
	PrivateStore.new_day(survival)
	check(not PrivateStore.is_asked(survival), "they ask in Survival")


func test_autumn_each_answer() -> void:
	for how: PrivateStore.Answer in [PrivateStore.Answer.SHARE, PrivateStore.Answer.KEEP, PrivateStore.Answer.LOOK]:
		var sim := _in_september(B.STORE_DEATHS, 20)
		check(sim.apply_command({"type": "answer_store", "answer": how}) != "", "an answer before anyone asked")
		PrivateStore.new_day(sim)
		var food := sim.buildings[0].food()
		var ahead := Morale.morale_ahead(sim, sim.settlers[0])
		check_eq(sim.apply_command({"type": "answer_store", "answer": how}), "", "the answer")
		check(sim.apply_command({"type": "answer_store", "answer": PrivateStore.Answer.SHARE}) != "", "a second answer")
		var is_share := how == PrivateStore.Answer.SHARE
		check_eq(sim.buildings[0].food() - food, B.STORE_BARRELS if is_share else 0, "barrels shared by answer %d" % how)
		check_eq(PrivateStore.feeds_the_sick(sim), not is_share, "whether the sick have it")
		check_eq(Morale.complaints(sim, sim.settlers[0]).has(B.Complaint.PRIVATE_STORE), how == PrivateStore.Answer.KEEP, "whether they resent it")
		check(not is_share or Morale.morale_ahead(sim, sim.settlers[0]) >= ahead, "sharing did nothing for them")
		var matters := Standing.weigh(sim).map(func(matter: Array) -> int: return matter[0])
		check_eq(matters.has(Standing.Matter.SEARCHED), how == PrivateStore.Answer.LOOK, "whether London hears of it")
		var again := Colony.new()
		again.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
		check_eq([again.store_answer, again.store_answered], [sim.store_answer, sim.store_answered], "what a save keeps")
		sim.tick_count += maxi(B.STORE_REMEMBERED, B.STORE_LASTS) * B.TICKS_PER_DAY
		check(not PrivateStore.is_cheered(sim) and not PrivateStore.is_resented(sim) and not PrivateStore.feeds_the_sick(sim), "it is never forgotten")
