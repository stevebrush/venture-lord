extends "res://tests/test_colony.gd"
## Hard frosts, snow, and the fires that keep people warm at home.

const Advice := preload("res://scripts/view/advice.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Health := preload("res://scripts/sim/health.gd")
const SeasonView := preload("res://scripts/view/map/season_view.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Winter := preload("res://scripts/sim/winter.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_winter_")


## Moves the calendar on, with nothing happening in between, to the next time a date comes round.
func _go_to(sim: Colony, month: int, day: int) -> void:
	sim.tick_count = (sim.day() + Calendar.days_until(sim.day(), Vector2i(month, day))) * B.TICKS_PER_DAY


## A finished bunkhouse full of people, with food by it and this much lumber to spare.
func _bunkhouse(sim: Colony, lumber: int) -> Building:
	var hut := _place(sim, sim.map.landing + sim.map.inland() * 6, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": hut.id})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": lumber - sim.total_stored(B.Good.TIMBER)})
	sim.needs_off = false
	sim.buildings[0].add(B.Good.FOOD, 400)
	Housing.house_people(sim)
	return hut


func test_winter_frosts_come_every_year() -> void:
	var counts := {}
	for seed_value in 40:
		var sim := Colony.new()
		sim.setup(seed_value)
		var frosts := Winter.frosts(sim, 240)
		counts[frosts.size()] = counts.get(frosts.size(), 0) + 1
		check_eq(Winter.frosts(sim, 290), frosts, "the same winter, asked about later")
		check(Winter.frosts(sim, 240 + 365) != frosts, "every winter is the same")
		for frost in frosts:
			check(Calendar.date(frost.x)["month"] in B.SNOWS_IN, "a frost in %s" % Calendar.text(frost.x))
			check(frost.y - frost.x >= B.FROST_DAYS.x and frost.y - frost.x <= B.FROST_DAYS.y, "one of %d days" % (frost.y - frost.x))
	check(counts.keys().min() >= 2 and counts.keys().max() <= 4, "how many in a winter: %s" % counts)


func test_winter_snow_falls_lies_and_thaws() -> void:
	var sim := _colony()
	sim.weather.hold = Weather.Hold.NONE
	_go_to(sim, 12, 1)
	var frost := Winter.frosts(sim, sim.day())[0]
	sim.tick_count = frost.x * B.TICKS_PER_DAY - 1
	sim.weather.raining = false
	sim.weather.ticks_left = 60 * B.TICKS_PER_DAY
	sim.weather.snow = 0
	check(not Winter.is_frost(sim), "a frost before its day")
	_run(sim, 1)
	check(Winter.is_frost(sim) and Winter.is_snowing(sim) and Winter.is_deep(sim), "no snow with the frost")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "hard_frost"), "no word of it")
	_run(sim, frost.y - frost.x - 1.5)
	check(Winter.is_deep(sim), "it thawed in the frost")
	sim.weather.raining = false
	sim.weather.ticks_left = 60 * B.TICKS_PER_DAY
	_run(sim, 1 + B.SNOW_DEEP / float(B.TICKS_PER_DAY) + 1)
	check_eq(sim.weather.snow, 0, "snow left after a thaw")
	# In summer it only rains.
	_go_to(sim, 7, 1)
	sim.weather.set_hold(Weather.Hold.RAIN, sim.rng)
	_run(sim, 1)
	check(not Winter.is_snowing(sim) and sim.weather.snow == 0, "snow in July")


func test_winter_snow_slows_people() -> void:
	var gone := []
	for snow: int in [0, B.SNOW_DEEP]:
		var sim := _colony()
		sim.weather.snow = snow
		var man := sim.settlers[0]
		man.path = sim.map.find_path(man.cell(), sim.map.landing + sim.map.inland() * 12)
		var before := man.path.size()
		_run(sim, 0.9)
		gone.append(before - man.path.size())
	check(gone[1] < gone[0] and gone[1] > gone[0] / 2, "cells walked without snow, and with it: %s" % [gone])


## People fetch their own wood, and stay warm. It is only burned from November to March.
func test_winter_homes_burn_wood() -> void:
	var sim := _colony()
	var hut := _bunkhouse(sim, 200)
	_go_to(sim, 9, 20)
	_run(sim, 5)
	check_eq(hut.amount(B.Good.TIMBER), 0, "wood fetched in September")
	check(Winter.until_spring(sim) > 40, "what a winter takes: %d" % Winter.until_spring(sim))
	_go_to(sim, 10, 21)
	_run(sim, 6)
	check_eq(hut.amount(B.Good.TIMBER), B.WOODPILE, "wood laid in by the end of October")
	_go_to(sim, 1, 5)
	var had := sim.total_stored(B.Good.TIMBER) + hut.amount(B.Good.TIMBER)
	_run(sim, 20)
	var burned := had - sim.total_stored(B.Good.TIMBER) - hut.amount(B.Good.TIMBER)
	check(absi(burned - B.HEARTH[0] * 20 / 100) <= 5, "loads burned in 20 days of January: %d" % burned)
	check(not hut.is_cold, "a cold hut, with lumber to spare")
	var man: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == hut.id)[0]
	check_eq(man.taints[Settler.Cause.COLD], 0, "cold in someone with a fire")
	check(not Winter.is_short(sim), "short of wood, with %d to spare" % Construction.lumber_to_spare(sim))
	# And twice as much in a frost.
	check_eq(Winter.burns(hut, sim.day(), true), Winter.burns(hut, sim.day()) * 2, "what a frost burns")


func test_winter_without_wood_is_cold() -> void:
	var sim := _colony()
	var hut := _bunkhouse(sim, 0)
	_go_to(sim, 9, 20)
	check(Winter.is_short(sim) and Warnings.is_so(sim, Warnings.Kind.FIREWOOD), "nobody warns of it")
	var said := Advice.for_colony(sim).map(func(each: Array) -> String: return each[1])
	check(said.any(func(words: String) -> bool: return words.contains("wood enough laid in")), "no advice: %s" % [said])
	_go_to(sim, 1, 5)
	_run(sim, 3)
	check(hut.is_cold and Winter.needs_wood(sim, hut), "a fire with nothing to burn")
	var man: Settler = sim.settlers.filter(func(each: Settler) -> bool: return each.home == hut.id)[0]
	check(man.taints[Settler.Cause.COLD] > 0, "nobody feels it")
	check(Morale.complaints(sim, man).has(B.Complaint.NO_HEARTH), "nobody complains")
	var judged := Effectiveness.of(sim, hut)
	check_eq(judged["verdict"], Effectiveness.Verdict.STRUGGLING, "what is said of the hut")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.building_by_id(hut.id).is_cold, "it is warm again on loading")
	# Lumber puts it right by itself.
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
	_run(sim, 3)
	check(not hut.is_cold, "still cold, with %d lumber" % Construction.lumber_to_spare(sim))
	# Lumber set aside for building isn't burned.
	check_eq(Health.cold(sim), B.COLD[0], "how cold January is")


## An empty bunkhouse burns nothing, and wood set aside for a building stays where it is.
func test_winter_empty_homes_burn_nothing() -> void:
	var sim := _colony()
	var hut := _bunkhouse(sim, 50)
	for settler in sim.settlers:
		settler.home = 0
	_go_to(sim, 1, 5)
	Winter._new_day(sim)
	check(not hut.is_cold and Winter.until_spring(sim) == 0, "an empty hut wants a fire")


## How the land looks changes a little every day, and never jumps, even at New Year.
func test_winter_seasons_never_jump() -> void:
	var before := SeasonView.at(0)
	for day in range(1, 800):
		var look := SeasonView.at(day)
		check_eq(look.size(), 4, "no look for %s" % Calendar.text(day))
		for i in look.size():
			check(absf(look[i] - before[i]) < 0.09, "a jump on %s" % Calendar.text(day))
		before = look
	check_eq(SeasonView.at(Calendar.days_until(0, Vector2i(7, 1)))[1], 0.0, "leaves fallen in July")
	check_eq(SeasonView.at(Calendar.days_until(0, Vector2i(1, 15)))[1], 1.0, "leaves on the trees in January")


## A hard frost sickens people with no roof or no fire within days, and nobody else, and it
## kills more of them than of those got into the warm in time.
func test_winter_frost_strikes_those_outside() -> void:
	var sick := {}
	var lost := {}
	for where: String in ["warm", "cold", "outside", "rescued"]:
		var sim := _colony()
		var hut := _bunkhouse(sim, 0)
		_go_to(sim, 1, 5)
		sim.weather.set_hold(Weather.Hold.FROST, sim.rng)
		sick[where] = 0
		lost[where] = 0
		for night in 400:
			var man := sim.settlers[night % sim.settlers.size()]
			man.sick = 0
			man.tainted = 0
			man.morale = 100
			man.hunger = 0
			man.home = 0 if where == "outside" else hut.id
			hut.is_cold = where != "warm"
			for other in sim.settlers:
				other.sick = 0
			Health.update_health(sim, man)
			sick[where] += int(man.sick > 0)
			# And the last day of it, for someone who has it.
			var before := sim.settlers.size()
			man.sick = 1
			man.sick_of = Settler.Cause.COLD
			hut.is_cold = where not in ["warm", "rescued"]
			Health.update_health(sim, man)
			lost[where] += before - sim.settlers.size()
			if sim.settlers.size() < 40:
				sim = _colony()
				hut = _bunkhouse(sim, 0)
				_go_to(sim, 1, 5)
				sim.weather.set_hold(Weather.Hold.FROST, sim.rng)
	check_eq(sick["warm"], 0, "the frost got at someone by a fire")
	check(sick["cold"] >= 3 and sick["outside"] >= 3, "nobody took sick in 400 nights: %s" % sick)
	check(lost["outside"] > lost["rescued"] * 3 / 2, "being got into the warm did not help: %s" % lost)
	check(lost["cold"] > lost["warm"] * 3 / 2, "no fire is no worse than one: %s" % lost)


func test_winter_frost_says_who_is_in_danger() -> void:
	var sim := _colony()
	var hut := _bunkhouse(sim, 0)
	var housed := sim.settlers.filter(func(each: Settler) -> bool: return each.home == hut.id).size()
	check_eq(Winter.exposed(sim), sim.settlers.size() - housed, "those with no roof")
	hut.is_cold = true
	check_eq(Winter.exposed(sim), sim.settlers.size(), "those with no roof or no fire")
	sim.settlers[0].site = -1
	check_eq(Winter.exposed(sim), sim.settlers.size() - 1, "those away have what they need")
