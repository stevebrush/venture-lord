extends "res://tests/test_colony.gd"
## Those who offer to stay off each ship, what they bring, and how long wells last, where people choose their own work.

const Cards := preload("res://scripts/sim/cards.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Fittings := preload("res://scripts/sim/fittings.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Water := preload("res://scripts/sim/water.gd")
const ShipWindow := preload("res://scripts/view/ship_window.gd")
const CardRow := preload("res://scripts/view/card_row.gd")
const Faces := preload("res://scripts/view/card_faces.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_cards_")


func _survival(seed_value := 42) -> Colony:
	var place: Place = Place.survival(seed_value)
	place.picks_work = true
	var sim := Colony.new()
	sim.setup(seed_value, place)
	sim.needs_off = true
	return sim


func _dealt(sim: Colony) -> Array:
	return sim.hand.map(func(each: Dictionary) -> int: return each["card"])


func test_cards_what_there_is_at_the_landing() -> void:
	var sim := _survival()
	for kind: String in [Defs.LUMBER_CAMP, Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.FISHING_STAGE, Defs.WELL, Defs.FIELD, Defs.OUTPOST]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.NONE, "what a %s waits for" % kind)
	for kind: String in [Defs.HUNTING_CAMP, Defs.WORKSHOP, Defs.SAIL_CHURCH, Defs.HOUSE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.TROUBLE, "what a %s waits for" % kind)
	for kind: String in [Defs.SMOKEHOUSE, Defs.INFIRMARY, Defs.PUBLIC_HOUSE, Defs.CHAPEL, Defs.WATCH_HOUSE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.CARD, "what a %s waits for" % kind)
	for seed_value: int in [42, 3, 7]:
		var map := _survival(seed_value).map
		check(map.greens.size() >= 3 and not map.hollows.is_empty(), "map %d has %d green hollows" % [seed_value, map.greens.size()])
		check(map.hollows.keys().all(func(cell: Vector2i) -> bool: return WorldMap.distance(cell, map.landing) >= B.HOLLOWS_FAR_OUT - 5), "map %d has a hollow by the landing place" % seed_value)
	check_eq(Orders.current(sim).size(), 2, "orders to begin with")
	for card: int in Cards.Card.values():
		check(CardRow.SAYS.has(card) and (Cards.CARDS.has(card) == Faces.LOOKS.has(card)), "nothing to show for %s" % Cards.Card.find_key(card))


## The first are off the ship that brought everyone. Whoever is chosen joins, and what they know can be used at once.
func test_cards_first_hand() -> void:
	var sim := _survival()
	_run(sim, 38)
	check(sim.hand.is_empty(), "somebody offers before she sails")
	_run_until(sim, func() -> bool: return not sim.hand.is_empty(), 3)
	check_eq(sim.hand.size(), 3, "how many offer")
	check(_dealt(sim).has(Cards.Card.SMOKER) and _dealt(sim).has(Cards.Card.STOREKEEPER), "nobody has an answer to food that spoils")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")
	check(sim.apply_command({"type": "choose_card", "place": 3}) != "", "somebody was chosen who isn't there")
	var before := sim.settlers.size()
	var place := _dealt(sim).find(Cards.Card.SMOKER)
	var name: String = sim.hand[place]["name"]
	check_eq(sim.apply_command({"type": "choose_card", "place": place}), "", "choosing the smoker")
	check(sim.hand.is_empty() and sim.settlers.size() == before + 1 and sim.settlers.back().name == name, "nobody came ashore")
	check_eq(sim.settlers.back().trade, "smoker", "their trade")
	check_eq(Construction.waits_for(sim, Defs.SMOKEHOUSE), Defs.Unlock.NONE, "what a smokehouse waits for now")
	check(sim.opened.has(Defs.SMOKEHOUSE), "it isn't the newest in the Build window")


func test_cards_deals() -> void:
	var sim := _survival()
	sim.hands = 1
	sim.tick_count = 80 * B.TICKS_PER_DAY
	Cards.deal(sim, false)
	check(_dealt(sim).has(Cards.Card.MASON) and _dealt(sim).has(Cards.Card.SURGEON), "nobody has an answer to the sickness of August")
	check(not _dealt(sim).has(Cards.Card.CONSTABLE), "a constable offers where nobody has stolen")
	check(not _dealt(sim).has(Cards.Card.WHEELWRIGHT) and not _dealt(sim).has(Cards.Card.JOINER), "someone offers who needs a workshop")
	sim.tick_count = 150 * B.TICKS_PER_DAY
	for i in 8:
		Cards.deal(sim, true)
		check_eq(sim.hand.size(), 4, "how many offer when London is pleased")
		check(sim.hand.any(func(each: Dictionary) -> bool: return Cards.CARDS.has(each["card"]) and Cards.CARDS[each["card"]]["for"] == Cards.Trouble.FOOD), "nobody has an answer to hunger in October")
		var seen := {}
		for card: int in _dealt(sim):
			seen[card] = true
		check_eq(seen.size(), 4, "different ones")
	for card: int in Cards.CARDS:
		sim.cards.append(card)
	Cards.deal(sim, true)
	check(_dealt(sim).all(func(card: int) -> bool: return Cards.GOODS.has(card)) and sim.hand.size() == 4, "what is offered when everyone has come: %s" % [_dealt(sim)])
	var had := [sim.copper, sim.casks, sim.seeds[0], sim.settlers.size()]
	for card in Cards.GOODS:
		Cards.take(sim, card, "")
	check_eq([sim.copper, sim.casks, sim.seeds[0], sim.settlers.size()], [had[0] + Cards.COPPER, had[1] + Cards.CASKS, had[2] + Cards.SEED, had[3] + Cards.HANDS], "what the goods bring")


## Small ships, about every fifty days, and one window for each.
func test_cards_ships() -> void:
	var sim := _survival()
	var days: Array[int] = []
	var window := ShipWindow.new()
	root.add_child(window)
	for i in 3:
		_run_until(sim, func() -> bool: return sim.ship.landings.size() > i, 90)
		days.append(sim.day())
		check(sim.hand.size() in [3, 4], "nobody offers to stay")
		window.open(sim, sim.ship.landings.back())
		check(window.cards.visible and window.cards.buttons.size() == sim.hand.size() and not window._done.visible, "the window has no cards")
		check(sim.ship.landings.back()["food"] < 200, "it brought as much as a great one")
		var chosen := []
		var note := func(place: int) -> void: chosen.append(place)
		window.chosen.connect(note)
		window.cards.buttons[1].pressed.emit()
		window.chosen.disconnect(note)
		check_eq(chosen, [1], "what the second button chooses")
		sim.apply_command({"type": "choose_card", "place": 1})
	window.open_farewell(sim)
	window.free()
	check(days[0] >= 76 and days[0] <= 84, "the first came on day %d" % days[0])
	check(days[1] - days[0] >= 45 and days[1] - days[0] <= 56 and days[2] - days[1] >= 45 and days[2] - days[1] <= 56, "they came on days %s" % [days])
	check(sim.reputation >= B.WARNED_BELOW, "London is angry after half a year of doing nothing: %d" % sim.reputation)


## What takes somebody, and what else it takes.
func test_cards_buttons() -> void:
	var sim := _survival()
	sim.unlock_all = true
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 400})
	var made: Dictionary[String, Building] = {}
	for kind: String in [Defs.WORKSHOP, Defs.STOREHOUSE, Defs.LUMBER_CAMP, Defs.WELL, Defs.COOK_FIRE]:
		made[kind] = _place(sim, sim.map.landing + sim.map.inland() * (5 + made.size() * 5), kind)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.unlock_all = false
	check(not Carts.may_build(sim, made[Defs.LUMBER_CAMP]) and not Kitchens.may_upgrade(sim, made[Defs.COOK_FIRE]), "it can be done before anyone has come who knows how")
	check(not Fittings.may_fit(sim, made[Defs.STOREHOUSE]) and not Fittings.may_fit(sim, made[Defs.WELL]), "it can be fitted before anyone has come who knows how")
	for card: int in [Cards.Card.WHEELWRIGHT, Cards.Card.BAKER, Cards.Card.STOREKEEPER, Cards.Card.MASON]:
		Cards.take(sim, card as Cards.Card, "Somebody New")
	check(Carts.may_build(sim, made[Defs.LUMBER_CAMP]) and Kitchens.may_upgrade(sim, made[Defs.COOK_FIRE]), "it still can't be done")
	var store := made[Defs.STOREHOUSE]
	var rate := Food.spoil_rate(sim, store)
	var lumber := Construction.lumber_in_hand(sim)
	for kind: String in [Defs.STOREHOUSE, Defs.WELL]:
		check_eq(sim.apply_command({"type": "fit", "id": made[kind].id, "on": true}), "", "starting on the %s" % kind)
	check(store.is_food_store() and Water.wells(sim).has(made[Defs.WELL]), "they can't be used meanwhile")
	check_eq(Construction.lumber_in_hand(sim), lumber - Fittings.COST[Defs.STOREHOUSE] - Fittings.COST[Defs.WELL], "lumber left")
	sim.apply_command({"type": "fit", "id": made[Defs.WELL].id, "on": false})
	check_eq(Construction.lumber_in_hand(sim), lumber - Fittings.COST[Defs.STOREHOUSE], "lumber left once one is given up")
	sim.apply_command({"type": "fit", "id": made[Defs.WELL].id, "on": true})
	_run_until(sim, func() -> bool: return store.fitted and made[Defs.WELL].fitted, 40)
	check(store.fitted and made[Defs.WELL].fitted, "nobody did it")
	check(Coopering.keeps_tight(sim, store) and Food.spoil_rate(sim, store) <= rate / 2 + 1, "as much spoils as before")


## Sweet when dug, foul each summer and then for good, unless it is lined, and that doesn't last for ever either.
func test_cards_wells() -> void:
	var sim := _survival()
	var well := Building.new()
	well.id = 900
	well.kind = Defs.WELL
	well.cell = sim.map.landing + sim.map.inland() * 6
	well.done = true
	well.dug = 10
	sim.buildings.append(well)
	var at := func(day: int) -> int:
		sim.tick_count = day * B.TICKS_PER_DAY
		return Water.well_water(sim, well)
	check_eq([at.call(12), at.call(60), at.call(150), at.call(10 + Fittings.LASTS)], [B.Water.SWEET, B.Water.FOUL, B.Water.SWEET, B.Water.FOUL], "in May, July, October and a year on")
	at.call(10 + Fittings.LASTS - 1)
	sim.tick_count -= 1
	sim.news.clear()
	_run(sim, 1)
	sim.cards.append(Cards.Card.MASON)
	_run(sim, 1)
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "well_bad" and item["is_bad"]), "nobody says that it has gone bad")
	check(not Fittings.may_fit(sim, well), "one that has gone bad can be lined")
	well.fitted = true
	well.dug = 60
	check_eq([at.call(61), at.call(150), at.call(425), at.call(500), at.call(60 + Fittings.LINED_LASTS)], [B.Water.POOR, B.Water.SWEET, B.Water.POOR, B.Water.SWEET, B.Water.FOUL], "a lined one, in July, October, the next July, October and two years on")
	well.sweet = true
	check_eq([at.call(61), at.call(425), at.call(60 + 3 * Fittings.LINED_LASTS)], [B.Water.SWEET, B.Water.SWEET, B.Water.SWEET], "a lined one in a hollow")
	well.fitted = false
	check_eq([at.call(61), at.call(425), at.call(60 + Fittings.LINED_LASTS)], [B.Water.SWEET, B.Water.SWEET, B.Water.FOUL], "one in a hollow with no lining")
