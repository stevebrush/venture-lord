extends "res://tests/test_colony.gd"
## Those who offer to stay off each ship, what they bring, and how long wells last, where people choose their own work.

const Cards := preload("res://scripts/sim/cards.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Carts := preload("res://scripts/sim/carts.gd")
const Coopering := preload("res://scripts/sim/coopering.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Hogs := preload("res://scripts/sim/hogs.gd")
const Homesteads := preload("res://scripts/sim/homesteads.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Nuisance := preload("res://scripts/sim/nuisance.gd")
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


func _built_near(sim: Colony, kind: String) -> Building:
	var made := Building.new()
	made.id = 700
	made.kind = kind
	made.cell = sim.map.landing + sim.map.inland() * 6
	made.done = true
	sim.buildings.append(made)
	return made


func test_cards_what_there_is_at_the_landing() -> void:
	var sim := _survival()
	for kind: String in [Defs.LUMBER_CAMP, Defs.COOK_FIRE, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.FISHING_STAGE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.NONE, "what a %s waits for" % kind)
	check_eq(Construction.waits_for(sim, Defs.HOUSE), Defs.Unlock.LATER, "what a house waits for")
	for kind: String in [Defs.FIELD, Defs.MEETING_HOUSE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.STORE, "what a %s waits for" % kind)
	check_eq(Construction.waits_for(sim, Defs.OUTPOST), Defs.Unlock.RANK, "what an outpost waits for")
	sim.war.is_on = true
	check_eq(Construction.waits_for(sim, Defs.WATCHTOWER), Defs.Unlock.RANK, "what a watchtower waits for")
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.FIRE, "what a well waits for")
	var fire := _built_near(sim, Defs.COOK_FIRE)
	check_eq(Construction.waits_for(sim, Defs.WELL), Defs.Unlock.NONE, "what a well waits for once there is a cook fire")
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.STORE, "what a field waits for with only a cook fire")
	var store := _built_near(sim, Defs.STOREHOUSE)
	sim.tick_count = 1
	Construction.note_opened(sim)
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "can_build" and item["kinds"].has(Defs.WELL)), "nobody says that there can be a well")
	sim.buildings.erase(store)
	sim.buildings.erase(fire)
	for kind: String in [Defs.WELL, Defs.FIELD, Defs.MEETING_HOUSE]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.NONE, "what a %s waits for once there has been a storehouse and a cook fire" % kind)
	check_eq(Construction.waits_for(sim, Defs.TAR_KILN), Defs.Unlock.RANK, "what a tar kiln waits for")
	sim.ranked_on = [1]
	check_eq(Construction.waits_for(sim, Defs.TAR_KILN), Defs.Unlock.NONE, "what a tar kiln waits for in a settlement")
	sim.ranked_on = [1, 2]
	check_eq(Construction.waits_for(sim, Defs.OUTPOST), Defs.Unlock.NONE, "what an outpost waits for in a town")
	check_eq(Construction.waits_for(sim, Defs.WATCHTOWER), Defs.Unlock.NONE, "what a watchtower waits for in a town")
	sim.ranked_on.clear()
	for kind: String in [Defs.WORKSHOP, Defs.HUNTING_CAMP, Defs.SICK_TENT]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.TROUBLE, "what a %s waits for" % kind)
	var home := _built_near(sim, Defs.BUNKHOUSE)
	sim.warnings.append({"kind": Warnings.Kind.WORN, "day": 0, "building": Defs.WORKSHOP})
	check_eq(Construction.waits_for(sim, Defs.WORKSHOP), Defs.Unlock.NONE, "a workshop, once there is a bunkhouse")
	sim.buildings.erase(home)
	check_eq(Construction.waits_for(sim, Defs.WORKSHOP), Defs.Unlock.TROUBLE, "and with none")
	sim.warnings.clear()
	for kind: String in [Defs.CHAPEL, Defs.SAIL_CHURCH]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.LATER, "nobody builds a %s there" % kind)
	for kind: String in [Defs.SMOKEHOUSE, Defs.PUBLIC_HOUSE, Defs.WATCH_HOUSE, Defs.HOMESTEAD]:
		check_eq(Construction.waits_for(sim, kind), Defs.Unlock.CARD, "what a %s waits for" % kind)
	for seed_value: int in [42, 3, 7]:
		var map := _survival(seed_value).map
		check(map.greens.size() >= 3 and not map.hollows.is_empty(), "map %d has %d green hollows" % [seed_value, map.greens.size()])
		var away := map.greens.map(func(cell: Vector2i) -> float: return WorldMap.distance(cell, map.landing))
		check(away.min() >= B.FAR_HOLLOW.x and away.min() <= B.FAR_HOLLOW.y, "map %d has its first good water %.0f cells from the landing place" % [seed_value, away.min()])
		check(map.fields.all(func(cell: Vector2i) -> bool: return WorldMap.distance(cell, map.landing) >= B.FAR_DARK.x), "map %d has dark earth by the landing place" % seed_value)
	check(Orders.current(sim).is_empty(), "there are orders, and not only the next rank")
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
	Warnings.say(sim, Warnings.Kind.MANY_SICK, Defs.SICK_TENT)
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


## A meeting house is made into a church once a chaplain has stayed, whatever becomes of him.
func test_cards_church() -> void:
	var sim := _survival()
	var house := _built_near(sim, Defs.MEETING_HOUSE)
	sim.ranked_on = [1]
	check(not Upgrades.may_begin(sim, house), "a church with no chaplain")
	Cards.take(sim, Cards.Card.CHAPLAIN, "")
	check(Upgrades.may_begin(sim, house), "he can't make one")
	sim.settlers.pop_back()
	check(Upgrades.may_begin(sim, house), "it was only his to build")


## A hunter's camp takes no card: an adviser brings it up before the fish leave, or once food runs short.
func test_cards_hunters_camp() -> void:
	var sim := _survival()
	sim.needs_off = false
	check(Construction.waits_for(sim, Defs.HUNTING_CAMP) != Defs.Unlock.NONE, "it is there from the start")
	sim.buildings[0].add(B.Good.FOOD, 2000)
	check(not Warnings.is_so(sim, Warnings.Kind.HUNT), "it is brought up in May, with plenty to eat")
	sim.tick_count = 115 * B.TICKS_PER_DAY
	check(Warnings.is_so(sim, Warnings.Kind.HUNT), "nobody brings it up in September")
	Warnings.say(sim, Warnings.Kind.HUNT, Defs.HUNTING_CAMP)
	check_eq(Construction.waits_for(sim, Defs.HUNTING_CAMP), Defs.Unlock.NONE, "what it waits for after that")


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
	check(not Carts.may_build(sim, made[Defs.LUMBER_CAMP]) and not Upgrades.may_begin(sim, made[Defs.COOK_FIRE]), "it can be done before anyone has come who knows how")
	check(not Fittings.may_fit(sim, made[Defs.STOREHOUSE]) and not Fittings.may_fit(sim, made[Defs.WELL]), "it can be fitted before anyone has come who knows how")
	for card: int in [Cards.Card.WHEELWRIGHT, Cards.Card.BAKER, Cards.Card.STOREKEEPER, Cards.Card.MASON]:
		Cards.take(sim, card as Cards.Card, "Somebody New")
	check(Carts.may_build(sim, made[Defs.LUMBER_CAMP]) and Upgrades.may_begin(sim, made[Defs.COOK_FIRE]), "it still can't be done")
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
	check_eq([at.call(61), at.call(425), at.call(60 + 2 * Fittings.LINED_LASTS)], [B.Water.SWEET, B.Water.SWEET, B.Water.FOUL], "a lined one in a hollow")
	well.fitted = false
	check_eq([at.call(61), at.call(425), at.call(60 + Fittings.LINED_LASTS)], [B.Water.POOR, B.Water.POOR, B.Water.FOUL], "one in a hollow with no lining")
	sim.tick_count = 100 * B.TICKS_PER_DAY
	var before := Fittings.days_left(sim, well)
	var kinds: Array[String] = [Defs.BUNKHOUSE, Defs.COOK_FIRE, Defs.GRAVEYARD]
	for i in kinds.size():
		_put_by(sim, kinds[i], well.cell + Vector2i(3 * i - 4, 3), 910 + i)
	check_eq(Fittings.days_left(sim, well), before, "how long it lasts with a town round it")
	check_eq(Nuisance.in_well(sim, well), Nuisance.Kind.NONE, "what they do to its water")
	_put_by(sim, Defs.HOG_PEN, well.cell + Vector2i(2, -3), 920)
	check_eq(Nuisance.in_well(sim, well), Nuisance.Kind.HOGS, "what a hog pen does")
	check_eq(Water.well_water(sim, well), B.Water.FOUL, "how good it is then")
	sim.buildings.erase(sim.building_by_id(920))
	_put_by(sim, Defs.SICK_TENT, well.cell + Vector2i(2, -3), 921)
	check_eq(Nuisance.in_well(sim, well), Nuisance.Kind.SICK, "what a sick tent does")


func _put_by(sim: Colony, kind: String, cell: Vector2i, id: int) -> void:
	var made := Building.new()
	made.id = id
	made.kind = kind
	made.cell = cell
	made.done = true
	sim.buildings.append(made)


## The second set comes only to a settlement, and only where they would be of use.
func test_cards_second_set() -> void:
	var sim := _survival()
	sim.hands = 2
	sim.neighbors.is_met = true
	check(not Cards._is_of_use(sim, Cards.Card.SWINEHERD) and not Cards._is_of_use(sim, Cards.Card.INTERPRETER), "they offer too soon")
	sim.apply_command({"type": "dev_rank"})
	check(Cards._is_of_use(sim, Cards.Card.SWINEHERD), "the swineherd never offers")
	check(not Cards._is_of_use(sim, Cards.Card.GUNNER), "a gunner offers where there is no bulwark")
	check_eq(Cards._is_of_use(sim, Cards.Card.INTERPRETER), sim.war.is_on, "whether the interpreter offers")


func test_cards_swineherd() -> void:
	var sim := _survival()
	check_eq(Construction.waits_for(sim, Defs.HOG_PEN), Defs.Unlock.CARD, "what a hog pen waits for")
	Cards.take(sim, Cards.Card.SWINEHERD, "Tom")
	check_eq(sim.hogs, Cards.SOWS, "the sows")
	check_eq(Construction.waits_for(sim, Defs.HOG_PEN), Defs.Unlock.NONE, "what a hog pen waits for now")
	var pen := Building.new()
	pen.id = 9001
	pen.kind = Defs.HOG_PEN
	pen.cell = sim.map.landing
	sim.buildings.append(pen)
	Construction.finish(sim, pen)
	check(pen.job() == Defs.Job.HERD and pen.workers_full() == 1, "nobody can work there")
	check(Hogs.are_left_alone(sim) and not Hogs.are_breeding(sim), "they breed with nobody to mind them")
	sim.settlers[0].site = pen.id
	check_eq(Crews.work_under_way(sim, pen).get("minding the hogs"), 1, "what they are doing")
	check(not Hogs.are_left_alone(sim) and Hogs.are_breeding(sim), "they don't breed")
	for i in 90:
		sim.tick_count += B.TICKS_PER_DAY
		Hogs.new_day(sim)
	check_eq(sim.hogs, B.HOGS_IN_ONE_PEN, "hogs after three months")
	check(sim.apply_command({"type": "slaughter", "count": 1}) != "", "they can be eaten")
	Hogs.raid(sim)
	check(sim.hogs < B.HOGS_IN_ONE_PEN and sim.hogs >= B.HOGS_FEWEST, "%d after a raid" % sim.hogs)
	sim.hogs = B.HOGS_FEWEST
	Hogs.raid(sim)
	check_eq(sim.hogs, B.HOGS_FEWEST, "the last are taken")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.to_json(), sim.to_json(), "the same after loading")


## A patch of ground good for hogs, near a place and with nothing on it.
func _patch_near(sim: Colony, pen: Building) -> Rect2i:
	for cell in WorldMap.cells_in(pen.rect().grow(18)):
		var patch := Hogs.patch_round(sim, cell)
		if WorldMap.distance(cell, pen.cell) > 6 and Hogs.patch_problem(sim, pen, patch) == "" and Construction.placement_problem(sim, Defs.FIELD, patch.position) == "":
			return patch
	return Rect2i()


## Played day by day: a pen is paid for and built, somebody comes to mind it, and the hogs clear a patch and come home.
## Then a field there does better, corn wears it out, and they mend it.
## Somewhere for a bunkhouse near a pen, but not too close.
func _bed_place(sim: Colony, pen: Building) -> Vector2i:
	for cell in WorldMap.cells_in(pen.rect().grow(9)):
		var rect := Rect2i(cell, Defs.DEFS[Defs.BUNKHOUSE]["size"])
		if not rect.intersects(pen.rect().grow(5)) and Construction.placement_problem(sim, Defs.BUNKHOUSE, cell) == "":
			return cell
	return Colony.NOWHERE


func test_cards_hogs_at_work() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	Cards.take(sim, Cards.Card.SWINEHERD, "Tom")
	sim.buildings[0].add(B.Good.TIMBER, 200)
	var food := sim.total_food()
	var pen: Building = null
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing + sim.map.inland() * 7, Vector2i.ONE).grow(6)):
		if sim.apply_command({"type": "place_building", "kind": Defs.HOG_PEN, "cell": cell, "workers": [] as Array[int], "trees": [] as Array[Vector2i]}) == "":
			pen = sim.buildings.back()
			break
	check(pen != null, "there is no room for a pen")
	check_eq(food - sim.total_food(), B.HOG_PEN_FOOD, "food it took")
	sim.apply_command({"type": "dev_finish", "id": pen.id})
	var bunks := Construction.add_building(sim, Defs.BUNKHOUSE, _bed_place(sim, pen), 0)  # Or nobody would work there.
	bunks.delivered = int(bunks.def()["timber"])
	Construction.finish(sim, bunks)
	_run_until(sim, func() -> bool: return Hogs.is_kept(sim, pen), 10)
	check(not sim.workers_at(pen.id).is_empty(), "nobody comes to mind them")
	var patch := _patch_near(sim, pen)
	check(patch.size != Vector2i.ZERO, "nowhere to send them")
	var stump := patch.position
	sim.map.stumps[stump] = true
	check(sim.apply_command({"type": "send_hogs", "id": pen.id, "cell": pen.cell}) != "", "they can be sent into their own pen")
	check_eq(sim.apply_command({"type": "send_hogs", "id": pen.id, "cell": patch.position}), "", "sending them")
	check(Construction.placement_problem(sim, Defs.BUNKHOUSE, patch.position).contains("hogs"), "a bunkhouse can go where they are at work")
	_run(sim, 12)
	var some := WorldMap.cells_in(patch).filter(func(cell: Vector2i) -> bool: return sim.map.dark.has(cell)).size()
	check(some > 0 and some < 16, "%d cells after twelve days" % some)
	var began := sim.day()
	_run_until(sim, func() -> bool: return not Hogs.is_out(pen), 120)
	check(not Hogs.is_out(pen), "they never come home")
	check(sim.day() - began < 90, "it took %d days more" % (sim.day() - began))
	check(sim.map.dark.has(stump) and not sim.map.stumps.has(stump), "the ground is no better")
	check(Hogs.patch_problem(sim, pen, patch) != "", "they can do it twice")
	check(not Construction.placement_problem(sim, Defs.HOMESTEAD, patch.position).contains("hogs"), "nothing can go there once they are done")
	var home := Construction.plan_building(sim, Defs.HOMESTEAD, patch.position)
	check(not Homesteads.is_good_place(sim, home), "it is good for a homestead with no church")
	var chapel := Construction.add_building(sim, Defs.CHAPEL, patch.position + Vector2i(0, 6), 0)
	check(Homesteads.is_good_place(sim, home), "it is no good for a homestead with a church by it")
	sim.buildings.erase(chapel)
	var field := Construction.plan_building(sim, Defs.FIELD, patch.position, 0)
	check(field.crop.soil >= B.GOOD_SOIL, "soil of %d there" % field.crop.soil)
	field.id = 9002
	field.done = true
	Crops.lay_out(sim, field)
	sim.buildings.append(field)
	field.crop.soil = 60
	field.crop.state = 2
	check(Hogs.patch_problem(sim, pen, patch) != "", "they can be sent into a crop")
	field.crop.state = 0
	check_eq(sim.apply_command({"type": "send_hogs", "id": pen.id, "cell": patch.position}), "", "sending them to a worn field")
	check(not Crops.has_choice(sim, field) and not Crops.undecided(sim).has(field), "it can be sown with hogs in it")
	for i in 100:
		if Hogs.is_out(pen):
			sim.settlers[0].site = pen.id
			sim.settlers[0].sick = 0
			Hogs._send_to_work(sim)
	check_eq([field.crop.soil, field.crop.natural, Hogs.is_out(pen)], [B.SOIL_DARK, B.SOIL_DARK, false], "the field after")


## A public house takes food to open with, and isn't begun without it.
func test_cards_food_to_build() -> void:
	var sim := _survival()
	sim.apply_command({"type": "dev_reveal"})
	Cards.take(sim, Cards.Card.BREWER, "Tom")
	sim.buildings[0].add(B.Good.TIMBER, 200)
	var order := {"type": "place_building", "kind": Defs.PUBLIC_HOUSE, "workers": [] as Array[int], "trees": [] as Array[Vector2i]}
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing + sim.map.inland() * 8, Vector2i.ONE).grow(12)):
		if Construction.placement_problem(sim, Defs.PUBLIC_HOUSE, cell) == "":
			order["cell"] = cell
			break
	var landing := sim.buildings[0]
	var had := {}
	for good: int in B.FRESH:
		had[good] = landing.amount(good)
		landing.add(good, -had[good])
	check(sim.apply_command(order).contains("food"), "it can be begun with no food")
	for good: int in had:
		landing.add(good, had[good])
	var food := sim.total_food()
	check_eq(sim.apply_command(order), "", "beginning it")
	check_eq(food - sim.total_food(), B.PUBLIC_HOUSE_FOOD, "food it took")


## They live with the neighbors, and aren't one of the settlers.
func test_cards_interpreter() -> void:
	var sim := _survival()
	var before := sim.settlers.size()
	Cards.take(sim, Cards.Card.INTERPRETER, "Ann")
	check(sim.settlers.size() == before and sim.interpreter == "Ann", "they came ashore")
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.interpreter, "Ann", "who it is after loading")
