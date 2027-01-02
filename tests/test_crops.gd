extends "res://tests/test_colony.gd"
## What the player chooses to plant, where people choose their own work: nothing is sown again without being asked.

const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Choosing := preload("res://scripts/sim/choosing.gd")
const Farms := preload("res://scripts/sim/farms.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Crop := preload("res://scripts/sim/crop.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Place := preload("res://scripts/sim/place.gd")
const SeedWindow := preload("res://scripts/view/seed_window.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_crops_")


func _with_field() -> Array:
	var place := Place.survival(42)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(42, place)
	sim.needs_off = true
	sim.apply_command({"type": "dev_reveal"})
	sim.ranked_on = [1]
	var field: Building = null
	for away in range(4, 24):
		for along: int in [0, -8, 8, 16]:
			var cell := sim.map.landing + sim.map.inland() * away + sim.map.leftward() * along
			if field == null and Construction.placement_problem(sim, Defs.FARM, cell) == "" and Construction.plan_building(sim, Defs.FARM, cell).land.size() >= 48:
				field = _place(sim, cell, Defs.FARM)
	return [sim, field]


## As if all of it had been dug already.
func _dig(farm: Building) -> void:
	for cell in farm.land:
		farm.land[cell] = Farms.TILL


func _on(sim: Colony, day: int) -> void:
	sim.tick_count = day * B.TICKS_PER_DAY


func test_crops_ask_the_player() -> void:
	var made := _with_field()
	var sim: Colony = made[0]
	var field: Building = made[1]
	check(field.crop.is_undecided() and Crops.undecided(sim).is_empty(), "they ask before it is dug")
	check_eq(field.title(), "Field", "what it is called")
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(Crops.undecided(sim).has(field), "nobody asks what to plant")
	check(Crops.wants_people(sim, field), "nobody digs until somebody says what to plant")
	_dig(field)
	check(not Crops.wants_people(sim, field), "people come before anyone has said what to plant")
	check(sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.Kind.MAIZE}) != "", "corn with no seed")
	check(sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.Kind.WHEAT}) != "", "wheat in May")
	check_eq(sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.Kind.PEAS}), "", "peas in May")
	check(Crops.wants_people(sim, field) and Crops.undecided(sim).is_empty(), "it isn't settled")
	check_eq(sim.apply_command({"type": "choose_crop", "id": field.id, "crop": -1}), "", "letting it rest")
	check(field.crop.fallow and not Crops.wants_people(sim, field) and Crops.undecided(sim).is_empty(), "it doesn't rest")
	sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.Kind.PEAS})
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json() == sim.to_json(), true, "the same after loading")
	_run_until(sim, func() -> bool: return field.crop.state == Crop.State.GROWING, 20)
	check_eq(field.crop.state, Crop.State.GROWING, "nobody sowed it")
	field.crop.ripen()
	_run_until(sim, func() -> bool: return field.crop.state == Crop.State.NONE, 30)
	check(field.crop.is_undecided(), "it is sown again without being asked")
	check_eq(field.crop.soil, field.crop.natural, "the soil after peas")


## Whatever the frost would kill can't be planted, nor what can't be dug in time.
func test_crops_too_late() -> void:
	var made := _with_field()
	var sim: Colony = made[0]
	var field: Building = made[1]
	for kind: int in Crops.KINDS:
		sim.seeds[kind] = 2
	field.done = true
	_dig(field)
	for day in 365:
		_on(sim, day)
		for kind: int in Crops.KINDS:
			if Crops.problem(sim, field, kind) != "" or Crops.days_left(sim, kind) < 0 or Crops.KINDS[kind].get("hardy", false):
				continue
			var ripe := 3 + int(Crops.KINDS[kind]["days"])
			check(ripe < Calendar.days_until(day, B.FROST), "%s planted on day %d would freeze" % [Crops.Kind.find_key(kind), day])
	_on(sim, Calendar.days_until(0, Vector2i(6, 29)))
	check_eq(Crops.problem(sim, field, Crops.Kind.MAIZE), "", "corn in a field that is dug")
	field.done = false
	check(Crops.problem(sim, field, Crops.Kind.MAIZE) != "", "corn in a field that has yet to be dug")
	field.done = true
	_on(sim, Calendar.days_until(0, Vector2i(9, 20)))
	check_eq(Crops.suggest(sim, field), Crops.Kind.WHEAT, "what to sow in September")
	_on(sim, Calendar.days_until(0, Vector2i(12, 20)))
	check(not Crops.has_choice(sim, field) and Crops.undecided(sim).is_empty(), "the player is asked in December")


## On ordinary ground corn gives 100, 66 and 31 of 100 in its first three years. Beans mend some of it, but never past what it was, and a
## whole year of rest all of it.
func test_crops_soil() -> void:
	var made := _with_field()
	var sim: Colony = made[0]
	var field: Building = made[1]
	var crop: Crop = field.crop
	field.done = true
	crop.natural = 70
	crop.soil = 70
	crop.kind = Crops.Kind.MAIZE
	var gives: Array[int] = []
	for i in 3:
		gives.append(crop.strength())
		Crops.harvested(sim, field)
	check_eq(gives, [100, 66, 31], "each year's corn")
	check_eq(crop.soil, Crops.POOREST, "the worst it gets")
	crop.kind = Crops.Kind.BEANS
	Crops.harvested(sim, field)
	check_eq(crop.soil, Crops.POOREST + 8, "after beans")
	for day in 40:
		Crops._rest(sim, field)
	check_eq([crop.soil, crop.rested], [28, 0], "empty ground that nobody said should rest")
	Crops.plan(field, -1)
	for day in 364:
		Crops._rest(sim, field)
	check_eq([crop.soil, crop.rested], [28, 364], "a day short of a year")
	Crops._rest(sim, field)
	check(crop.soil == 70 and crop.is_undecided(), "after a year of rest")
	for i in 3:
		crop.kind = Crops.Kind.BEANS
		Crops.harvested(sim, field)
	check_eq(crop.soil, 70, "the best that beans can do")


func test_crops_window() -> void:
	var made := _with_field()
	var window := SeedWindow.new()
	root.add_child(window)
	window.open(made[0], made[1])
	check(window.visible and window.cards.size() == Crops.known(made[0]).size() + 1 and window.done.disabled, "how it opens")
	window.cards[Crops.Kind.MAIZE].pressed.emit()
	check(window.done.disabled, "corn with no seed can be planted")
	var said := []
	window.chosen.connect(func(field: Building, kind: int) -> void: said.append_array([field, kind]))
	window.cards[Crops.Kind.PEAS].pressed.emit()
	check(not window.done.disabled, "peas can't be planted")
	window.done.pressed.emit()
	check_eq(said, [made[1], Crops.Kind.PEAS], "what it says")
	window.cards[SeedWindow.RESTS].pressed.emit()
	check(not window.done.disabled, "it can't be left to rest")
	window.free()


## Nobody knows of tobacco until somebody brings it. It takes many hands, is no food, and ships buy it.
func test_crops_tobacco() -> void:
	var made := _with_field()
	var sim: Colony = made[0]
	var field: Building = made[1]
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(not Crops.known(sim).has(Crops.Kind.TOBACCO), "they know of it already")
	Cards.take(sim, Cards.Card.SEED, "")
	check_eq(sim.seeds[Crops.Kind.TOBACCO], 0, "seed of it before anyone can grow it")
	Cards.take(sim, Cards.Card.GROWER, "John Rolfe")
	check(Crops.known(sim).has(Crops.Kind.TOBACCO) and sim.seeds[Crops.Kind.TOBACCO] == 3, "and with whoever can")
	check(Crops.suggest(sim, field) != Crops.Kind.TOBACCO, "it is no food")
	check_eq(sim.apply_command({"type": "choose_crop", "id": field.id, "crop": Crops.Kind.TOBACCO}), "", "choosing it in May")
	check_eq(Choosing.most_places(field), Crops.hands(Crops.Kind.TOBACCO, field), "room for all it takes")
	var soil := field.crop.soil
	_run_until(sim, func() -> bool: return field.crop.state == Crop.State.GROWING, 25)
	var food := sim.corn_grown
	_run_until(sim, func() -> bool: return field.crop.state == Crop.State.NONE, 160)
	print("  tobacco: ", sim.leaf, " barrels, from soil of ", soil)
	check(sim.leaf >= 10, "only %d barrels" % sim.leaf)
	check(sim.corn_grown == food and field.food() == 0, "it counts as food")
	check_eq(field.crop.soil, maxi(Crops.POOREST, soil - 30), "the soil after it")
	sim.leaf = Exports.CARGO * 4 + 5
	sim.tar = Exports.CARGO
	Exports.take_aboard(sim)
	check_eq([sim.owed, sim.cargoes, sim.leaf, sim.tar], [4, 4, Exports.CARGO + 5, 0], "what one ship takes")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check(loaded.to_json() == sim.to_json(), "the same after loading")
