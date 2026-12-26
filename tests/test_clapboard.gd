extends "res://tests/test_colony.gd"
## Clapboard: splitting it, sending it home, what London makes of that, and boarded walls.

const Advice := preload("res://scripts/view/advice.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Supply := preload("res://scripts/sim/supply.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Winter := preload("res://scripts/sim/winter.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_clapboard_")


## A finished yard near the landing place, with its people and plenty of lumber.
func _yard(sim: Colony, people := 15, lumber := 80) -> Building:
	sim.apply_command({"type": "dev_reveal"})
	var yard := _place(sim, sim.map.landing + sim.map.inland() * 6, Defs.CLAPBOARD_YARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	_staff(sim, yard, people)
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": lumber})
	return yard


func _bunkhouse(sim: Colony) -> Building:
	sim.apply_command({"type": "dev_reveal"})
	var home := _place(sim, sim.map.landing + sim.map.inland() * 9, Defs.BUNKHOUSE)
	sim.apply_command({"type": "dev_finish", "id": home.id})
	return home


## Somebody says that London would be glad of clapboard.
func _bring_up(sim: Colony) -> void:
	Warnings.say(sim, Warnings.Kind.BOARDS, Defs.CLAPBOARD_YARD)


func _land(sim: Colony) -> void:
	Supply._unload(sim)


func test_clapboard_is_split_from_lumber() -> void:
	var sim := _colony()
	sim.unlock_all = false
	check_eq(Construction.waits_for(sim, Defs.CLAPBOARD_YARD), Defs.Unlock.TOLD, "what a yard waits for on the first day")
	_bring_up(sim)
	check_eq(Construction.waits_for(sim, Defs.CLAPBOARD_YARD), Defs.Unlock.NONE, "what it waits for once somebody has thought of it")
	var yard := _yard(sim)
	var before := sim.total_stored(B.Good.TIMBER)
	_run(sim, 3)
	var from := sim.clapboard
	check_eq(Widgets.doing(sim, yard), "splitting clapboard", "what they do")
	_run(sim, 7)
	var weekly := Clapboard.a_week(sim, yard)
	check(weekly > 0 and absi(sim.clapboard - from - weekly) <= maxi(2, weekly / 4), "%d loads in a week, and it says %d" % [sim.clapboard - from, weekly])
	var lying := sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER) + yard.amount(B.Good.TIMBER)
	for settler in sim.settlers:
		lying += settler.load if settler.carrying == B.Good.TIMBER else 0
	check_eq(lying + sim.clapboard, before, "loads of wood, split or not")


func test_clapboard_stops_for_want_of_lumber() -> void:
	var sim := _colony()
	var yard := _yard(sim, 15, 0)
	for building in sim.buildings:
		building.stock.erase(B.Good.TIMBER)
	_run(sim, 1)
	check(Clapboard.lacks_wood(sim, yard), "nobody says that there is no lumber")
	check_eq(Widgets.doing(sim, yard), "no lumber to split", "what they do")
	check(Widgets.is_wanting(sim, yard), "it doesn't show")
	check_eq(sim.clapboard, 0, "loads split out of nothing")


func test_clapboard_burns_what_homes_need() -> void:
	var sim := _colony()
	_bunkhouse(sim)
	_yard(sim, 15, 5)
	sim.tick_count = 157 * B.TICKS_PER_DAY
	sim.apply_command({"type": "dev_reveal"})
	for settler in sim.settlers.slice(0, 30):
		settler.home = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.BUNKHOUSE)[0].id
	check(Winter.is_short(sim), "there is wood enough")
	check(Advice.for_colony(sim).any(func(said: Array) -> bool: return said[1].contains("Every board those men split")), "nobody warns of it")


func test_clapboard_is_a_bonus_at_first() -> void:
	var sim := _colony()
	check_eq(Orders.bonus(sim), Vector2i.ZERO, "what would please them before anyone has thought of it")
	_bring_up(sim)
	check_eq(Orders.bonus(sim), Vector2i(0, B.BONUS_CLAPBOARD), "what would please them")
	check(not Orders.current(sim).has(Orders.Order.CLAPBOARD), "it is an order already")
	var without := Standing.would_be(sim)
	check(not Standing.weigh(sim).any(func(each: Array) -> bool: return each[0] == Standing.Matter.BONUS), "it counts against whoever sends none")
	sim.clapboard = B.BONUS_CLAPBOARD + 3
	check_eq(Standing.would_be(sim), without + B.FOR_BONUS, "what they would think")
	_land(sim)
	check_eq(sim.clapboard, 3, "loads left behind")
	check_eq(sim.ship.landings[0]["bonus"], B.BONUS_CLAPBOARD, "loads taken")
	check_eq(Orders.bonus(sim), Vector2i.ZERO, "a second gift")
	check(Orders.current(sim).has(Orders.Order.CLAPBOARD), "it isn't an order now")
	check_eq(Orders.progress(sim, Orders.Order.CLAPBOARD), Vector2i(3, B.ORDER_CLAPBOARD), "how much of it is done")


func test_clapboard_bonus_brings_more() -> void:
	var cargo := []
	for gift: int in [0, B.BONUS_CLAPBOARD]:
		var sim := _colony()
		_bring_up(sim)
		sim.clapboard = gift
		_land(sim)
		var food := sim.ship.landings[0]["food"] as int
		_land(sim)
		cargo.append([food, sim.ship.landings[1]["food"]])
	check_eq(cargo[0][0], cargo[1][0], "what the first ship brings")
	check(cargo[1][1] > cargo[0][1], "the next ship brings no more for it: %s" % [cargo])


func test_clapboard_order_is_taken_aboard() -> void:
	var sim := _colony()
	_land(sim)
	sim.clapboard = B.ORDER_CLAPBOARD + 5
	_land(sim)
	check(sim.ship.landings[1]["met"].has(Orders.Order.CLAPBOARD), "the order isn't carried out")
	check_eq([sim.clapboard, sim.ship.landings[1]["bonus"]], [5, 0], "what is left, and no gift")
	sim.clapboard = B.ORDER_CLAPBOARD - 1
	_land(sim)
	check(sim.ship.landings[2]["missed"].has(Orders.Order.CLAPBOARD), "too little is enough")
	check_eq(sim.clapboard, B.ORDER_CLAPBOARD - 1, "loads kept for the next")


func test_clapboard_fills_the_waiting_ship() -> void:
	var sim := Colony.new()
	sim.setup(3, Place.jamestown())
	_bring_up(sim)
	sim.tick_count = 232 * B.TICKS_PER_DAY
	sim.clapboard = B.BONUS_CLAPBOARD
	sim.ship.at = Ship.At.SEA  # The one that brought them has gone home.
	_land(sim)
	sim.ship.at = Ship.At.HERE
	check_eq([Lading.aboard(sim), sim.ship.hold], [B.BONUS_CLAPBOARD, 40], "loads in her hold")
	check_eq(Clapboard.sent(sim), 0, "loads toward the new order")
	check(sim.apply_command({"type": "load_boards", "count": 5}) != "", "loaded what there isn't")
	sim.clapboard = 12
	check_eq(sim.apply_command({"type": "load_boards", "count": 5}), "", "loading some")
	check_eq([sim.clapboard, Lading.aboard(sim), Clapboard.sent(sim)], [7, 25, 5], "what is left, aboard, and toward the order")
	check_eq(Orders.progress(sim, Orders.Order.CLAPBOARD).x, 12, "what counts for the order")
	var saved := Colony.new()
	saved.from_json(sim.to_json()) if saved.has_method("from_json") else saved.from_dict(JSON.parse_string(sim.to_json()))
	check_eq([saved.clapboard, saved.ship.boards, Clapboard.sent(saved)], [7, 25, 5], "the same, saved")
	sim.clapboard = 50
	sim.apply_command({"type": "load_boards", "count": 50})
	check_eq([sim.clapboard, Lading.aboard(sim)], [35, 40], "no more than she holds")
	check(not Lading.is_loading(sim), "she still waits")
	_land(sim)  # The Phoenix, which brings no letter.
	check_eq(sim.clapboard, 35, "the Phoenix took some")
	_land(sim)
	check(sim.ship.landings[2]["met"].has(Orders.Order.CLAPBOARD), "the order isn't carried out")
	check_eq([sim.clapboard, sim.ship.boards], [15, 0], "what is left, with 20 gone already")


func test_clapboard_on_the_walls() -> void:
	var sim := _colony()
	var home := _bunkhouse(sim)
	sim.clapboard = B.WALL_BOARDS + 4
	sim.unlock_all = false
	check(not Clapboard.may_board(sim, home), "they think of it before any ship")
	_land(sim)
	sim.clapboard = B.WALL_BOARDS - 1
	check(sim.apply_command({"type": "board_walls", "id": home.id, "on": true}) != "", "too little is enough")
	sim.clapboard = B.WALL_BOARDS + 4
	var burned := Winter.burns(home, 260)
	check_eq(sim.apply_command({"type": "board_walls", "id": home.id, "on": true}), "", "beginning")
	check_eq([sim.clapboard, sim.workers_at(home.id).size()], [4, B.WALL_HANDS], "what is left, and who does it")
	_run(sim, 2)
	check(home.making > 0 and home.boarding, "nobody works at it")
	check_eq(sim.apply_command({"type": "board_walls", "id": home.id, "on": false}), "", "stopping")
	check_eq([sim.clapboard, sim.workers_at(home.id).size(), home.boarding], [B.WALL_BOARDS + 4, 0, false], "all of it back")
	sim.apply_command({"type": "board_walls", "id": home.id, "on": true})
	_run(sim, 30)
	check(home.boarded and not home.boarding, "it isn't finished in a month")
	check_eq(sim.workers_at(home.id).size(), 0, "people still there")
	check_eq(Winter.burns(home, 260), burned * B.BOARDED_BURNS / 100, "what it burns")
	check(not Clapboard.may_board(sim, home), "it can be done twice")
	var copy := Building.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(home.to_dict())))
	check(copy.boarded, "it isn't saved")


func test_clapboard_comes_back_from_a_wall_taken_down() -> void:
	var sim := _colony()
	var home := _bunkhouse(sim)
	_land(sim)
	sim.clapboard = B.WALL_BOARDS
	sim.apply_command({"type": "board_walls", "id": home.id, "on": true})
	Dismantling.start(sim, home.id)
	check_eq([sim.clapboard, home.boarding], [B.WALL_BOARDS, false], "loads back")
