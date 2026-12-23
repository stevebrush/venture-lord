extends "res://tests/test_colony.gd"
## The cooperage: tight casks in the stores near it, staves for London, and the cooper.

const Advice := preload("res://scripts/view/advice.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Effectiveness := preload("res://scripts/sim/effectiveness.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Widgets := preload("res://scripts/view/widgets.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_cooper_")


## A finished cooperage near the landing place, with its people.
func _coopers(sim: Colony, people := 3, away := 6) -> Building:
	sim.unlock_all = true
	sim.apply_command({"type": "dev_reveal"})
	var house := _place(sim, sim.map.landing + sim.map.inland() * away, Defs.COOPERAGE)
	sim.apply_command({"type": "dev_finish", "id": house.id})
	_staff(sim, house, people)
	return house


## As if the first ship had come, with its orders.
func _after_a_ship(sim: Colony) -> void:
	sim.ship.landings.append({"day": 0, "met": [], "missed": [], "food": 0, "axes": 0, "hooks": 0, "muskets": 0, "copper": 0, "people": 0, "wives": 0})


func test_cooper_keeps_casks_tight() -> void:
	var sim := _colony()
	var beach := sim.buildings[0]
	beach.rats = 100
	var rot := Food.spoil_rate(sim, beach)
	var eaten := Rats.weekly(sim, beach)
	var house := _coopers(sim)
	check(Coopering.stores_near(sim, house.rect()).has(beach), "the landing place is out of reach")
	check_eq(Food.spoil_rate(sim, beach), rot * B.TIGHT_SPOILS / 100, "how fast food spoils with a cooper near")
	check_eq(Rats.weekly(sim, beach), eaten * B.TIGHT_GNAWED / 100, "what the rats eat")
	for settler in sim.workers_at(house.id):
		sim.settler_by_id(settler).sick = 5
	check_eq(Food.spoil_rate(sim, beach), rot, "how fast it spoils with every cooper sick")
	for settler in sim.workers_at(house.id):
		sim.settler_by_id(settler).sick = 0
	house.cell += sim.map.inland() * int(B.COOPER_REACH + 5)
	check_eq(Food.spoil_rate(sim, beach), rot, "how fast it spoils with the cooperage far away")
	check(Effectiveness.of(sim, house)["reasons"][0]["why"] == Effectiveness.Why.NO_STORES, "it doesn't say that it is no use there")


func test_cooper_makes_what_london_asks_for() -> void:
	var sim := _colony()
	var house := _coopers(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 80})
	var lumber := sim.total_stored(B.Good.TIMBER)
	_run(sim, 4)
	check_eq([sim.staves, sim.total_stored(B.Good.TIMBER)], [0, lumber], "staves and lumber before London asks for any")
	check_eq(Widgets.doing(sim, house), "mending casks", "what they do")
	_after_a_ship(sim)
	_run(sim, 3)  # To lay in some wood.
	var before := sim.staves
	_run(sim, 7)
	var weekly := Coopering.a_week(sim, house)
	check(absi(sim.staves - before - weekly) <= weekly / 4, "%d bundles in a week, and it says %d" % [sim.staves - before, weekly])
	_run(sim, 30)
	check_eq(sim.staves, B.ORDER_STAVES, "bundles, and no more than are wanted")
	check(sim.total_stored(B.Good.TIMBER) >= lumber - B.ORDER_STAVES - B.LOAD[B.Good.TIMBER] * 3, "more lumber went than that takes")
	check(Orders.is_met(sim, Orders.Order.STAVES), "the order isn't carried out")


func test_cooper_leaves_wood_for_the_fires() -> void:
	var sim := _colony()
	var house := _coopers(sim)
	_after_a_ship(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 30})
	sim.tick_count = 200 * B.TICKS_PER_DAY  # December.
	for i in 3:
		var home := _place(sim, sim.map.landing + sim.map.inland() * 10 + sim.map.leftward() * (i * 6 - 6), Defs.BUNKHOUSE)
		sim.apply_command({"type": "dev_finish", "id": home.id})
	Housing.house_people(sim)
	check(Coopering.wood_to_spare(sim) <= 0, "there is wood to spare: %d" % Coopering.wood_to_spare(sim))
	house.stock.erase(B.Good.TIMBER)
	_run(sim, 1)
	check(sim.staves == 0 and house.amount(B.Good.TIMBER) == 0, "they took the wood for the fires")
	check(Coopering.lacks_wood(sim, house) and Coopering.is_kept(sim, house), "and they see to the casks all the same")


func test_cooper_comes_by_ship() -> void:
	var sim := _colony()
	check(not sim.settlers.any(func(each: Settler) -> bool: return each.skill == B.Skill.COOPER), "there was one at the landing")
	Newcomers.bring_settlers(sim, B.CARGO["people"][0], 1, true)
	var coopers := sim.settlers.filter(func(each: Settler) -> bool: return each.skill == B.Skill.COOPER)
	check_eq(coopers.size(), 1, "coopers on the smallest ship")
	check_eq(coopers[0].cooper_rate(), B.SKILL_RATE, "how fast he works")
	var house := _coopers(sim, 0)
	check_eq(Crews.candidates(sim, house)[0], coopers[0].id, "the first to be sent")


func test_cooper_saves() -> void:
	var sim := _hungry_colony(5)
	_coopers(sim)
	_after_a_ship(sim)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 60})
	_run(sim, 6)
	check(sim.staves > 0, "no staves to save")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	for each: Colony in [sim, loaded]:
		_run(each, 5)
	check_eq(loaded.to_json(), sim.to_json(), "the two colonies five days later")
