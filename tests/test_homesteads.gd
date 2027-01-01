extends "res://tests/test_colony.gd"
## Cabins for crews, weddings, and the couples who live off their own ground, where people choose their own work.

const Advice := preload("res://scripts/view/advice.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Place := preload("res://scripts/sim/place.gd")
const Winter := preload("res://scripts/sim/winter.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_homesteads_")


func _survival() -> Colony:
	var place: Place = Place.survival(42)
	place.picks_work = true
	place.temper = Place.Temper.FRIENDLY
	var sim := Colony.new()
	sim.setup(42, place)
	sim.apply_command({"type": "dev_reveal"})
	sim.buildings[0].add(B.Good.TIMBER, 100)
	sim.buildings[0].add(B.Good.FOOD, 600)
	return sim


func _room(sim: Colony, kind: String, from := 10) -> Vector2i:
	for away in range(from, 40):
		for along in range(-20, 21):
			var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
			if Construction.placement_problem(sim, kind, cell) == "":
				return cell
	check(false, "no room for a %s" % kind)
	return Vector2i.ZERO


func _begun(sim: Colony) -> Building:
	sim.ranked_on = [1, 2]
	Cards.take(sim, Cards.Card.PLANTERS, "Thomas Savage")
	sim.cards.clear()  # Only the two of them.
	var none: Array[int] = []
	var trees: Array[Vector2i] = []
	check_eq(Construction.place_building(sim, Defs.HOMESTEAD, _room(sim, Defs.HOMESTEAD), none, trees), "", "placing one")
	return sim.buildings.back()


func test_homesteads_take_a_couple() -> void:
	var sim := _survival()
	var before := sim.settlers.size()
	check(Homesteads.couple_free(sim).is_empty(), "there is a couple at the landing")
	var place := _begun(sim)
	check_eq(sim.settlers.size(), before + 2, "who came")
	var there := sim.workers_at(place.id).map(func(id: int) -> Settler: return sim.settler_by_id(id))
	check(there.size() == 2 and there[0].spouse == there[1].id and there[0].name.get_slice(" ", 1) == there[1].name.get_slice(" ", 1), "it isn't theirs")
	check(Construction.start_problem(sim, Construction.plan_building(sim, Defs.HOMESTEAD, place.cell), [] as Array[int], [] as Array[Vector2i]) != "", "a second for the same couple")
	_run_until(sim, func() -> bool: return place.done, 80)
	check(place.done, "they never built it")
	check_eq(sim.workers_at(place.id).size(), 2, "who works there")
	check(there.all(func(each: Settler) -> bool: return each.home == place.id), "they don't live there")
	check(WorldMap.cells_in(place.house_rect()).all(func(cell: Vector2i) -> bool: return place.rect().has_point(cell) and not sim.map.is_walkable(cell)), "their house isn't where it is")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


## They eat nothing of the colony's, want for nothing, and stay. In October they send what is left over.
func test_homesteads_look_after_themselves() -> void:
	var sim := _survival()
	var place := _begun(sim)
	_run_until(sim, func() -> bool: return place.done, 80)
	var there := sim.workers_at(place.id).map(func(id: int) -> Settler: return sim.settler_by_id(id))
	var others := sim.settlers.filter(func(each: Settler) -> bool: return not there.has(each))
	_run(sim, 30)
	check(there.all(func(each: Settler) -> bool: return each.home == place.id and each.site == place.id), "they left")
	check(there.all(func(each: Settler) -> bool: return each.hunger <= B.TICKS_PER_DAY and each.task != Settler.Task.EAT), "they went hungry")
	check(there.all(func(each: Settler) -> bool: return each.morale >= 80 or each.sick > 0 or each.grief > 0), "they aren't content: %s" % [there.map(func(each: Settler) -> int: return each.morale)])
	check(others.size() > 0 and Food.eaten_a_day(sim) > 0.0, "nobody else eats")
	var corn := sim.total_stored(B.Good.CORN)
	place.built_on = sim.day() - 200
	sim.needs_off = true
	while true:
		sim.tick_count += B.TICKS_PER_DAY
		var date := preload("res://scripts/sim/calendar.gd").date(sim.day())
		if Vector2i(date["month"], date["day"]) == Homesteads.PICKED_ON:
			break
	Homesteads.new_day(sim)
	check_eq(sim.total_stored(B.Good.CORN) - corn, Homesteads.a_year(sim, place), "what they sent")
	sim.needs_off = false
	check(not Winter.fetch_wood(sim, there[0]), "they burn the colony's lumber in winter")
	place.crop.soil = B.SOIL_DARK
	var without := Homesteads.a_year(sim, place)
	var church := Construction.add_building(sim, Defs.CHAPEL, place.cell + Vector2i(0, 6), 0)
	check_eq(Homesteads.a_year(sim, place), without, "a church that isn't built")
	church.done = true
	check(Homesteads.a_year(sim, place) >= 14 and Homesteads.a_year(sim, place) == without * 2, "dark earth, or a church, is no better")


func test_homesteads_burned_or_left() -> void:
	var sim := _survival()
	var place := _begun(sim)
	_run_until(sim, func() -> bool: return place.done, 80)
	check(Approach.matters(place) and Approach.worth(sim, place) >= Homesteads.RAIDERS_WANT, "raiders don't care for it")
	Repairs.burn(sim, place)
	check(not place.done and sim.workers_at(place.id).size() == 2 and sim.map.is_walkable(place.house_rect().position), "it still stands")
	_run_until(sim, func() -> bool: return place.done, 80)
	check(place.done, "they never built it again")
	var wife := sim.settler_by_id(sim.workers_at(place.id)[1])
	var husband := sim.settler_by_id(wife.spouse)
	sim.settlers.erase(husband)
	Homesteads.new_day(sim)
	check(wife.site != place.id and wife.home != place.id, "one stays on alone")
	Cards.take(sim, Cards.Card.PLANTERS, "John Rolfe")
	Homesteads.new_day(sim)
	check(sim.workers_at(place.id).size() == 2 and not sim.workers_at(place.id).has(wife.id), "nobody else took it")
	check_eq(sim.apply_command({"type": "dismantle", "id": place.id}), "", "taking it down")
	check(not Homesteads.is_planter(sim, sim.settlers.back()), "it is still theirs")


## A crew sleeps where it works, and nobody else does, until they go to other work.
func test_homesteads_cabins() -> void:
	var sim := _survival()
	var camp := Construction.add_building(sim, Defs.LUMBER_CAMP, _room(sim, Defs.LUMBER_CAMP, 25), 0)
	camp.done = true
	check(sim.apply_command({"type": "fit", "id": camp.id, "on": true}) != "", "a cabin with nobody who can build one")
	Cards.take(sim, Cards.Card.THATCHER, "Thomas Savage")
	check(not JobRating.parts_for(sim, camp).has(JobRating.Part.BED) and JobRating.wants(camp).has(JobRating.Part.BED), "it has a bed already")
	check_eq(sim.apply_command({"type": "fit", "id": camp.id, "on": true}), "", "building a cabin")
	_run_until(sim, func() -> bool: return camp.fitted, 30)
	check(camp.has_cabin(), "it never got one")
	check(JobRating.parts_for(sim, camp).has(JobRating.Part.BED) and not JobRating.wants(camp).has(JobRating.Part.BED), "it is no bed for the crew")
	check(not JobRating.parts(sim, camp.rect().grow(1)).has(JobRating.Part.BED), "it is a bed for others")
	for settler: Settler in sim.settlers.slice(0, 14):
		Crews.send_home(sim, settler)
		settler.site = camp.id
	Housing.house_people(sim)
	var there := sim.settlers.filter(func(each: Settler) -> bool: return each.home == camp.id)
	check_eq(there.size(), Defs.CABINS[Defs.LUMBER_CAMP], "who sleeps there")
	check(there.all(func(each: Settler) -> bool: return each.site == camp.id), "others do")
	_run(sim, 2)
	there = sim.settlers.filter(func(each: Settler) -> bool: return each.home == camp.id)
	check(not there.is_empty(), "nobody stays")
	Crews.send_home(sim, there[0])
	there[0].last_site = 0
	Housing.house_people(sim)
	check(there[0].home != camp.id, "one who left has a bed there still")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


## Building a roof comes first in winter, while anyone has none.
func test_homesteads_winter_homes() -> void:
	var sim := _survival()
	var site := Construction.add_building(sim, Defs.BUNKHOUSE, _room(sim, Defs.BUNKHOUSE, 5), 0)
	check(not Choosing.is_urgent(sim, site), "it is urgent in May")
	sim.tick_count = 170 * B.TICKS_PER_DAY
	check(Choosing.is_urgent(sim, site), "it isn't in November")
	for settler in sim.settlers:
		settler.home = site.id
	check(not Choosing.is_urgent(sim, site), "it is with a bed for everyone")


## Nobody marries without a chapel, and a few men mind. With one, there is a wedding on a Sunday.
func test_homesteads_weddings() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_women", "count": 3})
	check_eq(Weddings.single_women(sim), 3, "how many came")
	var men := sim.settlers.filter(func(each: Settler) -> bool: return Weddings.grumbles(sim, each)).size()
	check(men > 0 and men < sim.settlers.size() / 2, "%d men grumble" % men)
	check(Advice.for_colony(sim).size() > 0, "nothing to say")
	sim.needs_off = true
	_run(sim, 40)
	check_eq(Weddings.single_women(sim), 3, "after 40 days with no chapel")
	Construction.finish(sim, Construction.add_building(sim, Defs.CHAPEL, _room(sim, Defs.CHAPEL, 5), 0))
	check(not sim.settlers.any(func(each: Settler) -> bool: return Weddings.grumbles(sim, each)), "they grumble with a chapel")
	_run(sim, 8)
	check(Weddings.single_women(sim) in [1, 2] and sim.wed_on >= 0, "nobody was married")
	var couple := Homesteads.couple_free(sim)
	check(couple.size() == 2 and couple[0].spouse == couple[1].id and couple[1].spouse == couple[0].id, "they aren't a couple")
	check(Advice._weddings(sim).any(func(each: Array) -> bool: return each[1].contains(couple[0].name)), "nobody speaks of them")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")
