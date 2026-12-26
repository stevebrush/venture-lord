extends "res://tests/test_colony.gd"
## Rats, which live on what is stored, and the drought at Jamestown.

const Advice := preload("res://scripts/view/advice.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const RatsView := preload("res://scripts/view/map/rats_view.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_rats_") or method_name.begins_with("test_drought_")


## A finished storehouse with this much food, `along` the shore from the middle.
func _store(sim: Colony, along: int, barrels: int) -> Building:
	var store := _finished_storehouse(sim, sim.map.landing + sim.map.inland() * 14 + sim.map.leftward() * along)
	store.add(B.Good.FOOD, barrels)
	return store


func _days(sim: Colony, count: int) -> void:
	sim.needs_off = false
	for i in count:
		Rats.new_day(sim)


func test_rats_come_with_the_first_ship() -> void:
	var sim := _hungry_colony()
	_run(sim, 5)
	check(not Rats.are_ashore(sim) and sim.buildings[0].rats == 0, "there are rats before any ship")
	sim.apply_command({"type": "dev_ship"})
	_run_until(sim, func() -> bool: return not sim.ship.landings.is_empty(), 3)
	check_eq(sim.rats_from, sim.day(), "the day they came ashore")
	_run(sim, 4)
	check(sim.buildings[0].rats > 0, "none are at the landing place")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq([loaded.rats_from, loaded.buildings[0].rats, loaded.buildings[0].gnawed], [sim.rats_from, sim.buildings[0].rats, sim.buildings[0].gnawed], "rats in a saved game")


## One full store loses far more than the same food in two.
func test_rats_like_a_full_store() -> void:
	var lost := {}
	for stores: int in [1, 2]:
		var sim := _colony()
		sim.buildings[0].stock.clear()
		for i in stores:
			_store(sim, i * 8 - 4, 200 / stores)
		Rats.come_ashore(sim)
		_days(sim, 120)
		lost[stores] = sim.barrels_gnawed
		check_eq(sim.total_food() + sim.barrels_gnawed, 200, "barrels, with those that were eaten")
	check(lost[1] >= 40 and lost[1] <= 110, "one store lost %d" % lost[1])
	check(lost[2] * 4 / 3 < lost[1], "two lost %d, and one %d" % [lost[2], lost[1]])


func test_rats_leave_when_the_food_is_gone() -> void:
	var sim := _colony()
	var store := _store(sim, 0, 150)
	sim.apply_command({"type": "dev_rats", "count": 100})
	check_eq(store.rats, 100, "rats let loose")
	store.stock.clear()
	store.add(B.Good.SEED, 5)
	_days(sim, 40)
	check_eq([store.rats, store.amount(B.Good.SEED)], [0, 5], "rats and seed corn in a store with no food")


## Barrels that someone is walking to fetch are still there when they arrive.
func test_rats_leave_what_is_claimed() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	beach.stock.clear()
	beach.add(B.Good.FOOD, 1)
	var settler := sim.settlers[0]
	settler.task = Settler.Task.HAUL
	settler.good = B.Good.FOOD
	settler.load = 1
	settler.from_id = beach.id
	Rats._eat_one(sim, beach)
	check_eq(beach.amount(B.Good.FOOD), 1, "barrels, with someone on the way")
	settler.clear_task()
	Rats._eat_one(sim, beach)
	check_eq(beach.amount(B.Good.FOOD), 0, "barrels, with nobody on the way")


## With rats about, food goes to the emptier of two stores that are near each other.
func test_rats_make_people_share_food_out() -> void:
	var sim := _colony()
	var near := _store(sim, 0, 150)
	var other := _store(sim, 8, 0)
	Hauling.take_in(sim, B.Good.CORN, 5, near.cell)
	check_eq(near.amount(B.Good.CORN), 5, "corn in the nearer one, with no rats")
	Rats.come_ashore(sim)
	Hauling.take_in(sim, B.Good.CORN, 5, near.cell)
	check_eq(other.amount(B.Good.CORN), 5, "corn in the emptier one, with rats")


func test_rats_are_told_of_and_seen() -> void:
	var sim := _colony()
	sim.barrels_gnawed = B.WARN_RATS
	check(Warnings.is_so(sim, Warnings.Kind.RATS), "nobody speaks of them")
	check_eq([RatsView.showing(0), RatsView.showing(RatsView.FEW), RatsView.showing(5000)], [0, 1, RatsView.MOST], "how many show")
	check_eq([Widgets.weekly(4), Widgets.weekly(10), Widgets.weekly(84)], ["less than a barrel a week", "about 1 barrel a week", "about 8 barrels a week"], "words")


## Jamestown gets well under the usual rain, but some, and nowhere else is so dry.
func test_drought_at_jamestown() -> void:
	var wet := {}
	for place: Place in [Place.new(), Place.jamestown()]:
		var days := 0
		for seed_value in 12:
			var weather := Weather.new()
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			weather.rainfall = place.rainfall
			weather.setup(rng)
			for i in 200 * B.TICKS_PER_DAY:
				weather.tick(rng)
				days += int(weather.raining)
		wet[place.rainfall] = days / float(12 * 200 * B.TICKS_PER_DAY)
	check(wet[60] > 0.07 and wet[60] < 0.125, "it rains %.3f of the time at Jamestown" % wet[60])
	check(wet[100] > 0.13, "it rains %.3f of the time elsewhere" % wet[100])
	var sim := Colony.new()
	sim.setup(1, Place.jamestown())
	check_eq(sim.weather.rainfall, 60, "rainfall in the scenario")
	sim.tick_count = 47 * B.TICKS_PER_DAY
	sim.weather.from_dict(JSON.parse_string(JSON.stringify(sim.weather.to_dict())))
	check_eq(sim.weather.rainfall, 60, "rainfall in a saved game")
	check(Advice._is_drought(sim), "nobody speaks of the drought in July")
	check(not Advice._is_drought(_colony()), "they speak of one in May, where there is none")
