extends "res://tests/test_case.gd"
## How the neighbors take it that the colony grows, what they ask for, and what comes of burning
## their town.

const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Patience := preload("res://scripts/sim/patience.gd")
const Peoples := preload("res://scripts/sim/peoples.gd")
const Place := preload("res://scripts/sim/place.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Town := preload("res://scripts/sim/town.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const LONGEST := 4000


## A colony at peace, at Jamestown or in Survival.
func _at_peace(place := Place.jamestown(), seed_value := 1) -> Colony:
	var sim := Colony.new()
	place.fighting = true
	sim.setup(seed_value, place)
	sim.needs_off = true
	sim.neighbors.is_met = true
	sim.neighbors.visits = 2
	sim.neighbors.ticks_left = 900 * B.TICKS_PER_DAY
	if place.temper != Place.Temper.FRIENDLY:
		sim.war.quarrel = 0
		sim.war.attacks = 1
		sim.war.is_truce = true
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_unlock", "on": true})
	sim.buildings[0].add(B.Good.TIMBER, 300)
	sim.buildings[0].add(B.Good.FOOD, 300)
	sim.buildings[0].add(B.Good.SEED, 6)
	return sim


func _survival(temper: Place.Temper) -> Place:
	var place := Place.new()
	place.temper = temper
	return place


func _days(sim: Colony, count: int) -> void:
	for i in count * B.TICKS_PER_DAY:
		sim.tick()


## As if that many trees had been cut down, and so many ships had come.
func _grow(sim: Colony, trees := 700, ships := 3) -> void:
	sim.trees_felled = trees
	for i in ships:
		sim.ship.landings.append({"day": 0, "met": 0, "missed": 0, "food": 0, "axes": 0, "hooks": 0, "muskets": 0, "copper": 0, "people": 0, "wives": 0, "bonus": 0})


## Somewhere that a kind of building can go, at least so far from the landing place.
func _spot(sim: Colony, kind: String, least: float, most := 60.0) -> Vector2i:
	var best := Colony.NOWHERE
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		var gap := WorldMap.distance(cell, sim.map.landing)
		if gap >= least and gap <= most and (best == Colony.NOWHERE or gap < WorldMap.distance(best, sim.map.landing)):
			if Construction.placement_problem(sim, kind, cell) == "":
				best = cell
	return best


func _build(sim: Colony, kind: String, least := 0.0, most := 60.0) -> String:
	var cell := _spot(sim, kind, least, most)
	check(cell != Colony.NOWHERE, "somewhere for a %s" % kind)
	return sim.apply_command({"type": "place_building", "kind": kind, "cell": cell, "workers": sim.workers_at(0).slice(0, 5 if kind == Defs.FIELD else 12), "trees": [] as Array[Vector2i]})


func test_growing_troubles_them() -> void:
	var sim := _at_peace()
	check_eq(War.anger(sim), 0, "at first")
	check(not Patience.is_uneasy(sim), "nobody complains at first")
	_grow(sim, 400, 1)
	check_eq(War.causes(sim), {War.Cause.WOODS: 6, War.Cause.NUMBERS: 3}, "what they see")
	_grow(sim, 550, 0)
	check(Patience.is_uneasy(sim), "it troubles them")
	check_eq(Patience.worst(sim), War.Cause.WOODS, "what troubles them most")
	check(War.anger(sim) < War.comes_at(sim), "not enough to come")
	_days(sim, 40)
	check(sim.war.demand.is_empty() and sim.war.next_raid < 0, "and so they don't")
	var before := War.anger(sim)
	check_eq(_build(sim, Defs.OUTPOST, 24.0), "", "an outpost")
	check(War.anger(sim) >= before + W.OUTPOST_ANGERS, "an outpost makes it worse")
	sim.neighbors.regard = 95
	check(War.anger(sim) < before, "friendship makes up for it")


func test_they_ask_first() -> void:
	var sim := _at_peace()
	_grow(sim)
	check(War.anger(sim) >= War.comes_at(sim) and War.may_raid(sim), "it is too much for them")
	for i in 60 * B.TICKS_PER_DAY:
		sim.tick()
		if not sim.war.demand.is_empty():
			break
	check(not sim.war.demand.is_empty(), "they come and say so")
	check_eq([sim.war.next_raid, sim.war.attacks], [-1, 1], "before any raid")
	check_eq(sim.war.demand["asks"], Patience.Asks.STAY, "what they ask for")
	# It is still there after loading.
	var copy := Colony.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check_eq(copy.war.demand, sim.war.demand, "after loading")
	check_eq(sim.apply_command({"type": "answer", "answer": Patience.Answer.AGREE}), "", "agreeing")
	check(sim.war.demand.is_empty() and War.anger(sim) < War.comes_at(sim), "they are content")
	copy = Colony.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check_eq(copy.war.word, sim.war.word, "a promise after loading")
	_days(sim, W.WORD_LASTS - 1)
	check(sim.war.attacks == 1 and sim.war.next_raid < 0, "nobody comes while it holds")
	check(not sim.war.word.is_empty(), "it still holds")
	var regard := sim.neighbors.regard
	_days(sim, 3)
	check(sim.war.word.is_empty() and sim.neighbors.regard >= regard + W.KEPT_PLEASES - 1, "it was kept, and they saw it")


func test_paying_and_refusing() -> void:
	var sim := _at_peace()
	_grow(sim)
	Patience.ask(sim)
	var price: int = sim.war.demand["copper"]
	sim.copper = price - 1
	check(sim.apply_command({"type": "answer", "answer": Patience.Answer.PAY}) != "", "without the copper")
	sim.copper = price + 5
	check_eq(sim.apply_command({"type": "answer", "answer": Patience.Answer.PAY}), "", "paying")
	check_eq(sim.copper, 5, "what is left")
	check(War.anger(sim) < War.comes_at(sim) and sim.war.word.is_empty(), "content, with nothing promised")
	check(not Patience.breaks_word(sim, Defs.FIELD, sim.map.landing), "fields can be dug")
	sim.war.settled_until = -1
	Patience.ask(sim)
	check(sim.war.demand["copper"] > price, "they ask for more the next time")
	check_eq(sim.apply_command({"type": "answer", "answer": Patience.Answer.REFUSE}), "", "refusing")
	check(sim.apply_command({"type": "answer", "answer": Patience.Answer.REFUSE}) != "", "twice")
	for i in W.REFUSED_LASTS * B.TICKS_PER_DAY:
		sim.tick()
		if sim.war.attacks > 1:
			break
	check(sim.war.attacks > 1, "then they come with bows")
	check_eq(sim.war.asked, 2, "and don't ask again")


## With nobody to answer them, they take it for a no.
func test_no_answer() -> void:
	var sim := _at_peace()
	_grow(sim)
	Patience.ask(sim)
	_days(sim, W.WAITS_FOR_ANSWER + 1)
	check(sim.war.demand.is_empty() and sim.war.refused_on >= 0, "it counts as refusing")


func test_a_broken_word() -> void:
	var sim := _at_peace()
	_grow(sim)
	Patience.ask(sim)
	sim.apply_command({"type": "answer", "answer": Patience.Answer.AGREE})
	check(Patience.breaks_word(sim, Defs.FIELD, sim.map.landing), "a field would break it")
	check(not Patience.breaks_word(sim, Defs.STOREHOUSE, sim.map.landing), "a storehouse in the camp wouldn't")
	check_eq(_build(sim, Defs.STOREHOUSE, 0.0, 20.0), "", "a storehouse")
	check(not sim.war.word.is_empty(), "it holds")
	var regard := sim.neighbors.regard
	check_eq(_build(sim, Defs.FIELD), "", "a field")
	check(sim.war.word.is_empty() and sim.war.broke == 1, "it is broken")
	check_eq(sim.neighbors.regard, regard - W.BROKE_COSTS, "what they think of it")
	check_eq(sim.war.notices.back()["kind"], WarState.Notice.BROKE_WORD, "the player is told")
	check(War.causes(sim).has(War.Cause.BROKE_WORD), "they hold it against the colony")


func test_giving_up_an_outpost() -> void:
	for keeps: bool in [true, false]:
		var sim := _at_peace()
		check_eq(_build(sim, Defs.OUTPOST, 24.0), "", "an outpost")
		sim.apply_command({"type": "dev_finish", "id": 0})
		var outpost: Building = sim.buildings.back()
		check_eq(outpost.kind, Defs.OUTPOST, "it stands")
		Patience.ask(sim)
		check_eq([sim.war.demand["asks"], sim.war.demand["id"]], [Patience.Asks.LEAVE, outpost.id], "they want it gone")
		sim.apply_command({"type": "answer", "answer": Patience.Answer.AGREE})
		if keeps:
			sim.buildings.erase(outpost)
			_days(sim, 2)
			check(sim.war.word.is_empty() and Patience.has_peace_of_mind(sim), "it is gone, and they are content")
		else:
			_days(sim, W.TIME_TO_LEAVE + 2)
			check(sim.war.word.is_empty() and sim.war.broke == 1, "it is still there, and they saw it")


func test_burning_a_strong_town() -> void:
	for place: Place in [Place.jamestown(), _survival(Place.Temper.AGGRESSIVE)]:
		var sim := _at_peace(place)
		check_eq(sim.war.fighters, W.FIGHTERS[place.temper], "men at first")
		sim.war.fighters = sim.war.fighters_most * W.LEAVES_BELOW / 100 + 1
		Town.burn(sim)
		check_eq(sim.war.town, Town.Town.BURNED, "burned")
		check(Exploring.offer(sim, Expedition.Goal.TOWN).is_empty(), "nobody to trade with")
		check(War.march_problem(sim, 18) != "", "and nothing to march on")
		check(not sim.map.houses.is_empty(), "it is still theirs")
		sim.neighbors.ticks_left = 5
		_days(sim, 20)
		check(not sim.neighbors.is_about(), "nobody comes")
		var copy := Colony.new()
		copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
		check_eq([copy.war.town, copy.war.burned_on, copy.war.fighters], [sim.war.town, sim.war.burned_on, sim.war.fighters], "after loading")
		_days(sim, W.REBUILDS)
		check_eq(sim.war.town, Town.Town.STANDS, "they build it again")


func test_driving_out_the_paspahegh() -> void:
	_drive_out(Place.jamestown())


func test_driving_out_others() -> void:
	_drive_out(_survival(Place.Temper.AGGRESSIVE))


func test_driving_out_friends() -> void:
	_drive_out(_survival(Place.Temper.FRIENDLY))


func _drive_out(place: Place) -> void:
	var sim := _at_peace(place)
	var middle := sim.map.town
	var was_dark := sim.map.dark.size()
	check(Construction.placement_problem(sim, Defs.FIELD, middle) != "", "their land")
	sim.apply_command({"type": "dev_fighters", "count": 5})
	check_eq(sim.apply_command({"type": "dev_burn"}), "", "burning it")
	check(Town.is_gone(sim), "they leave")
	check(sim.map.houses.is_empty() and sim.map.dark.size() > was_dark, "their clearing is nobody's")
	check_eq(Construction.placement_problem(sim, Defs.FIELD, middle), "", "corn can go there")
	check(War.causes(sim).is_empty() and not War.may_raid(sim) and not War.is_at_war(sim), "they have nothing more to say")
	check(sim.apply_command({"type": "dev_visit"}) != "", "and nobody comes to trade")
	var came := false
	for i in (W.FRIENDS_AFTER.y + 2) * B.TICKS_PER_DAY:
		sim.tick()
		if sim.war.battle != null:
			came = true
			break
	check(came and sim.war.battle.is_revenge and sim.war.battle.size == W.FRIENDS_SIZE[place.temper], "their friends come")
	check_eq(sim.war.notices.back()["kind"], WarState.Notice.FRIENDS, "and were seen first")
	for i in LONGEST:
		if sim.war.battle == null:
			break
		sim.tick()
	check(sim.war.battle == null and sim.war.notices.back()["revenge"], "it ends")
	var attacks := sim.war.attacks
	_days(sim, 120)
	check_eq(sim.war.attacks, attacks, "and they don't come again")
	var copy := Colony.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(Town.is_gone(copy) and copy.map.houses.is_empty(), "after loading")


func test_what_london_makes_of_it() -> void:
	var sim := _at_peace(_survival(Place.Temper.AGGRESSIVE))
	var matters := func() -> Array: return Standing.weigh(sim).map(func(each: Array) -> int: return each[0])
	check(not matters.call().has(Standing.Matter.BURNED), "before")
	sim.apply_command({"type": "dev_fighters", "count": 5})
	sim.apply_command({"type": "dev_burn"})
	check(matters.call().has(Standing.Matter.BURNED), "after")
	check(not matters.call().has(Standing.Matter.NEIGHBORS), "there are no neighbors to be on bad terms with")
	Standing.judge(sim)
	check(not matters.call().has(Standing.Matter.BURNED), "only once")
	for i in 3:
		sim.ship.landings.append({"day": 0, "met": 0, "missed": 0})
		check(not Orders.current(sim).has(Orders.Order.FRIENDS), "nobody to be friends with")


## Raids that are beaten leave them weaker.
func test_they_can_be_worn_down() -> void:
	var sim := _at_peace()
	var before := sim.war.fighters
	Town.lose(sim, 10, 20)
	check_eq(sim.war.fighters, before - 10, "out of a band of their own")
	Town.lose(sim, 40, 200)
	check_eq(sim.war.fighters, before - 16, "out of many peoples")
	check_eq(Town.raiders(sim, 45), sim.war.fighters, "no more can come than there are")
	_days(sim, W.FIGHTER_EVERY)
	check_eq(sim.war.fighters, before - 15, "they mend slowly")
	sim.war.fighters = W.RAID_LEAST - 1
	sim.war.blood = 90
	check(not War.may_raid(sim), "too few to come")


## The people of Survival are made up, and named after where they live.
func test_who_they_are() -> void:
	var seen := {}
	for seed_value in 40:
		var place := Place.survival(seed_value)
		check(place.neighbors not in [Peoples.PASPAHEGH, Peoples.CHICKAHOMINY], "not a real people")
		check(place.neighbors in (Peoples.BY_A_RIVER if place.has_river else Peoples.BY_THE_WOODS), "where they live")
		check(not Peoples.PEOPLES[place.neighbors].has("history"), "nothing became of them")
		seen[place.neighbors] = true
	check(seen.size() >= 4, "different ones")
	check_eq(Place.jamestown().neighbors, Peoples.PASPAHEGH, "at Jamestown")


## However big the colony is, nobody raids while a peace that was paid for lasts, and marching on them ends it.
func test_paid_peace() -> void:
	for terms: War.Terms in [War.Terms.COPPER, War.Terms.WORD]:
		var sim := _at_peace(_survival(Place.Temper.FRIENDLY))
		sim.picks_work = true
		sim.copper = 100
		sim.trees_felled = W.TREES_BEFORE + 200 * W.TREES_A_POINT
		check(not War.wants_peace(sim), "before they have ever come")
		sim.war.attacks = 3
		sim.war.last_raid = sim.day() - W.APART
		check(War.may_raid(sim) and War.wants_peace(sim), "a big colony has nobody to pay")
		var price := War.peace_price(sim, War.Terms.COPPER)
		sim.trees_felled += 50 * W.TREES_A_POINT
		check_eq(War.peace_price(sim, War.Terms.COPPER) - price, 50 / W.PEACE_GROWTH, "what a bigger colony pays more")
		var problem := sim.apply_command({"type": "send_envoys"})
		check_eq(problem, "", "sending them")
		for i in LONGEST:
			if War.talks(sim) != null:
				break
			sim.tick()
		check_eq(sim.apply_command({"type": "offer_peace", "terms": terms}), "", "what they offer")
		sim.parties.clear()
		if terms == War.Terms.WORD:
			check(not War.is_paid_off(sim), "a promise is no payment")
			continue
		var ends := sim.war.peace_until
		check_eq(ends, sim.day() + W.PEACE_LASTS, "how long it lasts")
		check(not War.may_raid(sim) and not War.wants_peace(sim), "it holds, and nobody has to pay twice")
		var again := Colony.new()
		again.from_dict(JSON.parse_string(sim.to_json()))
		check_eq(again.war.peace_until, ends, "what was saved")
		var before := sim.war.attacks
		while sim.day() <= ends - W.PEACE_AGAIN:
			sim.tick()
		check(War.wants_peace(sim), "more of it can't be bought as it runs out")
		while sim.day() <= ends:
			sim.tick()
		check_eq(sim.war.attacks, before, "raids while it lasted")
		check(not War.is_paid_off(sim) and sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "peace_over"), "nobody says that it is over")
		for i in 30 * B.TICKS_PER_DAY:
			sim.tick()
		check(sim.war.attacks > before, "they never come back")
		sim.war.peace_until = sim.day() + 50
		War.turned_back(sim)
		check(not War.is_paid_off(sim), "it holds though they were threatened")
