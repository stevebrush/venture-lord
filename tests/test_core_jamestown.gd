extends "res://tests/test_case.gd"
## Jamestown by the same rules as Survival, with its own ships, people, orders and events.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Roads := preload("res://scripts/sim/roads.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Building := preload("res://scripts/sim/building.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crime := preload("res://scripts/sim/crime.gd")
const Discipline := preload("res://scripts/sim/discipline.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Fort := preload("res://scripts/sim/fort.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Plenty := preload("res://scripts/sim/plenty.gd")
const SeaView := preload("res://scripts/view/map/sea_view.gd")
const Place := preload("res://scripts/sim/place.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Story := preload("res://scripts/sim/story.gd")
const JournalWords := preload("res://scripts/view/journal_words.gd")
const Widgets := preload("res://scripts/view/widgets.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Arrival := preload("res://scripts/sim/arrival.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")
const War := preload("res://scripts/sim/war.gd")
const Water := preload("res://scripts/sim/water.gd")
const JobRating := preload("res://scripts/sim/job_rating.gd")
const Upgrades := preload("res://scripts/sim/upgrades.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Worship := preload("res://scripts/sim/worship.gd")


func _jamestown(fighting := false) -> Colony:
	var place := Place.jamestown()
	place.picks_work = true
	place.fighting = fighting
	var sim := Colony.new()
	sim.setup(1, place)
	return sim


## Brings the next ship to the landing place.
func _land(sim: Colony) -> void:
	sim.needs_off = true
	var before := sim.ship.landings.size()
	for i in 40 * B.TICKS_PER_DAY:
		if sim.ship.landings.size() > before:
			return
		if sim.ship.at == Ship.At.SEA:
			sim.ship.due = sim.day()
		elif sim.ship.ticks_left > 10:
			sim.ship.hold = 0
			sim.ship.ticks_left = 1
		sim.hand.clear()
		sim.tick()


## What the English had seen by 28 May 1607.
func test_what_is_known_at_first() -> void:
	var map := _jamestown(true).map
	check(map.is_explored(map.town), "the town they had been to")
	check(map.find_path(map.start, map.town).all(map.is_explored), "and the way there")
	check(map.is_explored(Vector2i(map.landing.x + 40, map.landing.y + 2)), "the river")
	check(not map.is_explored(map.spring), "but not the country inland")
	check(not map.is_explored(Vector2i(130, 75)), "nor the back of the island")
	check(not map.is_explored(Vector2i(80, 155)), "and nothing of the far bank")


func test_core_start() -> void:
	var sim := _jamestown()
	check(sim.ship.is_real and not sim.ship.is_often, "the real ships")
	check_eq(sim.settlers.filter(func(each: Settler) -> bool: return each.name == "Robert Hunt" and each.skill == B.Skill.CHAPLAIN).size(), 1, "their chaplain is aboard")
	for kind: String in [Defs.CHAPEL, Defs.WELL, Defs.WORKSHOP]:
		check(Construction.waits_for(sim, kind) != Defs.Unlock.NONE, "no %s while Newport is there" % kind)
	check_eq(sim.opened, [Defs.LUMBER_CAMP] as Array[String], "only lumber camps")
	check_eq([Construction.waits_for(sim, Defs.WELL), Construction.waits_for(sim, Defs.FIELD), Construction.waits_for(sim, Defs.HUT)], [Defs.Unlock.SAILING, Defs.Unlock.SHIP, Defs.Unlock.RANK], "what the others wait for")
	check(not sim.news.any(func(each: Dictionary) -> bool: return each["kind"] == "can_build"), "it is told as news")
	check(Ranks.goals(sim).is_empty(), "and nobody asks what rank it has")
	check_eq(Orders.current(sim), [Orders.Order.LUMBER_CAMPS] as Array[Orders.Order], "what to do first, with no fort to finish")
	var other := Colony.new()
	var place := Place.survival(1)
	place.picks_work = true
	other.setup(1, place)
	check(Orders.current(other).is_empty(), "of which there are none in Survival")


func test_core_ships() -> void:
	var sim := _jamestown()
	sim.needs_off = true
	sim.ship.ticks_left = 1
	sim.tick()
	check(sim.hand.is_empty() and sim.hogs == 0, "Newport sails, and leaves no more than he did")
	check_eq(Construction.waits_for(sim, Defs.STOREHOUSE), Defs.Unlock.NONE, "after which there can be what a camp needs")
	check_eq(Construction.waits_for(sim, Defs.FIELD), Defs.Unlock.SHIP, "but no field before the first ship")
	_land(sim)
	check_eq(sim.hand.size(), Cards.OFF_A_BIG_SHIP, "five off the first supply")
	check_eq(sim.choices, Cards.STAY - 1, "of whom three may stay")
	for i in Cards.STAY:
		check_eq(sim.apply_command({"type": "choose_card", "place": 0}), "", "one is chosen")
	check(sim.hand.is_empty(), "and then the rest sail on")
	check_eq(sim.ship.landings[0]["people"], Voyages.JAMESTOWN[0]["people"], "as many people as she really brought")
	_land(sim)
	check(sim.ship.is_silent(1), "the Phoenix brings no letter")
	_land(sim)
	check_eq(sim.ship.landings[2]["wives"], 1, "Mistress Forrest came with her husband")
	check(sim.settlers.any(func(each: Settler) -> bool: return each.name == "Anne Burras" and each.is_woman), "and Anne Burras without one")
	check(not sim.ship.trades, "nobody has tools for the sailors to buy")
	check_eq(Construction.waits_for(sim, Defs.TAR_KILN), Defs.Unlock.NONE, "what a settlement has comes with the first ship")
	check_eq(Construction.waits_for(sim, Defs.HUT), Defs.Unlock.RANK, "what a town has comes with the rank")
	sim.tar = 20
	check(Orders.is_met(sim, Orders.Order.TAR), "and a cargo is enough")
	var names := sim.settlers.map(func(each: Settler) -> String: return each.name)
	for name: String in names:
		check_eq(names.count(name), 1, "nobody comes twice: %s" % name)


## Nobody opens a public house there, or misses one.
func test_core_no_public_house() -> void:
	var sim := _jamestown()
	check_eq(sim.casks, 0, "casks of ale")
	sim.needs_off = true
	for i in 3:
		_land(sim)
		sim.ranked_on = [1]
		Cards.deal(sim, true)
		for card: int in [Cards.Card.BREWER, Cards.Card.TURNER, Cards.Card.ALE]:
			check(not sim.hand.any(func(each: Dictionary) -> bool: return each["card"] == card), "%s is on offer" % Cards.Card.find_key(card))
	check(Ranks.goals(sim).size() > 1 and not Ranks.goals(sim).has(Ranks.Goal.PUBLIC_HOUSE), "a town takes a public house")
	check_eq(Construction.waits_for(sim, Defs.PUBLIC_HOUSE), Defs.Unlock.LATER, "when there can be one")


func test_core_ranks_and_term() -> void:
	var sim := _jamestown()
	sim.needs_off = true
	_land(sim)
	Ranks.promote(sim)
	Ranks.promote(sim)
	check_eq(Ranks.rank(sim), Ranks.Rank.TOWN, "it can become a town")
	check(Ranks.goals(sim).is_empty(), "but there is no charter to be had")
	Ranks.promote(sim)
	check_eq(sim.ending, Standing.Ending.PLAYING, "so it can't be won that way")
	sim.tick_count = B.TERM_DAYS * B.TICKS_PER_DAY
	Standing.new_day(sim)
	check_eq(sim.ending, Standing.Ending.PLAYING, "and the governor has no term there")
	check(sim.evaluations.is_empty() and sim.reputation == B.REPUTATION, "nor is anyone judging")


func test_core_save() -> void:
	var sim := _jamestown(true)
	var copy := Colony.new()
	copy.from_dict(JSON.parse_string(JSON.stringify(sim.to_dict())))
	check(copy.ship.brings_cards and copy.ship.is_real and copy.picks_work, "it is the same game when loaded")
	check(copy.journal.size() == sim.journal.size() and Palisade.standing(copy)[0].up.size() == Palisade.standing(sim)[0].up.size(), "with its journal, and half a wall")


# --- The opening. See story.gd and fort.gd -----------------------------------


func _pages(sim: Colony) -> Array:
	return sim.journal.map(func(each: Dictionary) -> int: return each["page"])


func test_story_begins_with_half_a_fort() -> void:
	var sim := _jamestown(true)
	check_eq(Calendar.text(sim.day()), "8 June 1607", "the day it opens")
	check_eq(Calendar.text((sim.tick_count + sim.ship.ticks_left) / B.TICKS_PER_DAY), "22 June 1607", "the day Newport sails")
	check_eq(_pages(sim), [Story.Page.LANDING, Story.Page.SAIL, Story.Page.QUARREL, Story.Page.ATTACK, Story.Page.HALF_BUILT], "what is in the journal")
	check_eq(_pages(sim).filter(func(page: int) -> bool: return page in Story.STOPS), [Story.Page.HALF_BUILT], "and what stops the game")
	var wall := Palisade.standing(sim)[0]
	check(not wall.done and absf(Palisade.progress(wall) - Fort.UP / 100.0) < 0.03, "%d%% of the wall is up" % roundi(Palisade.progress(wall) * 100))
	check_eq(wall.bulwarks, sim.map.fort, "with three corners")
	check_eq(wall.gates.size(), 3, "and a gate in each side")
	check(Palisade.lumber_free(sim) >= wall.timber_missing(), "the lumber for the rest is there")
	check(Fort.is_besieged(sim) and sim.war.next_snipe > sim.day(), "they are still in the grass")
	var ring := PackedVector2Array(sim.map.fort)
	for each in sim.buildings:
		if each.kind in [Defs.SAIL_CHURCH, Defs.GRAVEYARD]:
			check(Geometry2D.is_point_in_polygon(each.middle(), ring), "the %s is inside" % each.kind)
	check_eq(sim.buildings.filter(func(each: Building) -> bool: return each.kind in [Defs.SAIL_CHURCH, Defs.GRAVEYARD]).size(), 2, "a church, and graves")


## Nobody could get in or out if a building in a narrow corner could stop up a gate.
func test_story_town_fits_in_the_fort() -> void:
	var sim := _jamestown(true)
	var ring := PackedVector2Array(sim.map.fort)
	for kind: String in [Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.BUNKHOUSE, Defs.BUNKHOUSE, Defs.BUNKHOUSE, Defs.BUNKHOUSE, Defs.BUNKHOUSE, Defs.COOK_FIRE]:
		var is_in := false
		for i in 26 * 26 * 2:
			var cell := Vector2i(sim.map.fort[0].x + i / 2 % 26, sim.map.fort[2].y + i / 52)
			var rect := Rect2i(cell, Defs.size_of(kind, i % 2))
			if WorldMap.cells_in(rect).all(func(each: Vector2i) -> bool: return Geometry2D.is_point_in_polygon(Vector2(each), ring)) and Construction.placement_problem(sim, kind, cell, false, i % 2) == "":
				Construction.finish(sim, Construction.add_building(sim, kind, cell, i % 2))
				is_in = true
				break
		check(is_in, "there is room for a %s" % kind)
	Palisade.finish_now(sim, Palisade.standing(sim)[0])
	check(sim.map.reachable(sim.map.start, Vector2i(Fort.middle_of(sim)) + Vector2i(0, 4)), "and people can still get in")


func test_story_order() -> void:
	var sim := _jamestown(true)
	Palisade.finish_now(sim, Palisade.standing(sim)[0])
	check_eq(_pages(sim).back(), Story.Page.FORT, "it is closed")
	check(sim.guns == 0 and sim.ship.ticks_left > B.TICKS_PER_DAY, "but he waits for the lumber camps")
	sim.needs_off = true
	for i in Orders.LUMBER_CAMPS:
		var camp := Building.new()
		camp.id = 900 + i
		camp.kind = Defs.LUMBER_CAMP
		camp.cell = sim.map.landing
		camp.done = true
		sim.buildings.append(camp)
	for i in Story.SAILS_AFTER + 1:
		sim.tick()
	check(_pages(sim).has(Story.Page.SAILED), "Newport sails as soon as both are done")
	check_eq(sim.guns, Fort.CANNON, "and leaves three cannon")
	check(Orders.current(sim).has(Orders.Order.COOK_FIRE) and Construction.waits_for(sim, Defs.COOK_FIRE) == Defs.Unlock.NONE, "with something new to do at once")
	sim.tick_count = 45 * B.TICKS_PER_DAY
	Story.new_day(sim)
	check_eq(_pages(sim).back(), Story.Page.PEACE, "and there is peace")
	check(sim.war.is_truce and not War.may_raid(sim), "which holds")
	check(sim.meetings.is_empty() and sim.war.notices.is_empty(), "and nothing else stopped the game")


## Some of those near a few in the grass have matchlocks by them, so that it is a fight.
func test_story_men_shoot_back() -> void:
	var sim := _jamestown(true)
	for i in 6 * B.TICKS_PER_DAY:
		if sim.war.battle != null and not sim.war.battle.is_creeping:
			break
		if i % 80 == 0 and sim.war.battle == null:
			Fighting.begin_sniping(sim)
		sim.tick()
	var fight := sim.war.battle
	check(fight != null and fight.men.any(func(man: Battle.Man) -> bool: return man.weapon == Battle.Weapon.MUSKET), "nobody has a gun")
	var shots := 0
	for i in 600:
		if sim.war.battle != fight:
			break
		sim.tick()
		shots = maxi(shots, fight.shots.filter(func(shot: Dictionary) -> bool: return shot["what"] == Battle.Shot.MUSKET).size())
	check(shots > 0, "nobody shoots back")
	check(sim.war.battle != fight, "it never ends")


func test_objectives() -> void:
	var sim := _jamestown(true)
	check_eq(Orders.current(sim), [Orders.Order.LUMBER_CAMPS, Orders.Order.FORT] as Array[Orders.Order], "before Newport sails")
	check(not Orders.current(sim).any(func(order: Orders.Order) -> bool: return Orders.is_met(sim, order)), "none of it is done")
	check_eq(Widgets.order_text(sim, Orders.Order.FORT), "Finish the palisade by 22 June", "what the player reads")
	Palisade.finish_now(sim, Palisade.standing(sim)[0])
	check(Orders.is_met(sim, Orders.Order.FORT), "the wall is up")
	sim.needs_off = true
	sim.ship.ticks_left = 1
	sim.tick()
	check_eq(Orders.current(sim), [Orders.Order.SURVIVORS, Orders.Order.COOK_FIRE, Orders.Order.WELL, Orders.Order.STOREHOUSE, Orders.Order.HOUSES] as Array[Orders.Order], "and what comes next, whatever became of those")


## Ships are few there, so the player can do something about a thief with no ship, and isn't robbed every day.
func test_core_thieves() -> void:
	var sim := _jamestown()
	check(sim.keeps_sabbath, "the Sabbath isn't kept from the start")
	_land_nobody(sim, Crime.FROM_AT_JAMESTOWN - 1)
	var settler := sim.settlers[5]
	settler.morale = 0
	check_eq(Discipline.theft_odds(sim, settler), 0, "the odds before there is anything to be done")
	check_eq(Construction.waits_for(sim, Defs.WATCH_HOUSE), Defs.Unlock.NONE, "what a watch house waits for once Newport has gone")
	_land_nobody(sim, Crime.FROM_AT_JAMESTOWN)
	check(Discipline.theft_odds(sim, settler) > 0, "nobody ever steals")
	sim.thefts = 1
	sim.stolen_on = sim.day()
	check_eq(Discipline.theft_odds(sim, settler), 0, "the odds the same day")
	Warnings.new_day(sim)
	check(not sim.warnings.any(func(each: Dictionary) -> bool: return int(each["kind"]) == Warnings.Kind.THEFT), "somebody stops the game for it")
	_land_nobody(sim, Crime.FROM_AT_JAMESTOWN + Crime.APART)
	check(Discipline.theft_odds(sim, settler) > 0, "nobody steals again")


## On a day after Newport has sailed.
func _land_nobody(sim: Colony, day: int) -> void:
	sim.tick_count = day * B.TICKS_PER_DAY
	sim.ship.at = Ship.At.SEA


## Buildings only go along the cells, so one wall does too.
func test_fort_lies_along_the_cells() -> void:
	var sim := _jamestown(true)
	check_eq(sim.map.fort[0].y, sim.map.fort[1].y, "the river side")
	check_eq(sim.map.north(), Vector2i(-1, -1), "north")


func test_story_with_no_wall() -> void:
	var sim := _jamestown(true)
	sim.ship.at = Ship.At.SEA
	Palisade.finish_now(sim, Palisade.standing(sim)[0])
	check_eq(sim.guns, 0, "no cannon once he has sailed")
	var open := _jamestown(true)
	open.ship.at = Ship.At.SEA
	open.tick_count = 60 * B.TICKS_PER_DAY
	Story.new_day(open)
	check(not open.war.is_truce, "and no peace with no wall")
	War.raid(open)
	check_eq(open.war.battle.size, 8, "but no second great attack either")


## A camp has bunkhouses and paths. Cottages wait for a town, and roads for the first ship from England.
func test_core_what_waits() -> void:
	var sim := _jamestown()
	check(not Roads.are_known(sim), "roads in the first summer")
	sim.ship.ticks_left = 1
	sim.needs_off = true
	sim.tick()
	check_eq(Construction.waits_for(sim, Defs.HUT), Defs.Unlock.RANK, "a cottage")
	_land(sim)
	check(Roads.are_known(sim), "roads after a ship")
	sim.ranked_on = [200, 300]
	check_eq(Construction.waits_for(sim, Defs.HUT), Defs.Unlock.NONE, "a cottage in a town")


func test_story_spares_its_captains() -> void:
	var sim := _jamestown(true)
	var spared := sim.settlers.filter(func(each: Settler) -> bool: return Story.is_spared(sim, each)).map(func(each: Settler) -> String: return each.name)
	check(spared.has("John Smith") and spared.has("Robert Hunt") and spared.size() < 10, "only those whom it needs: %s" % [spared])
	sim.ship.at = Ship.At.SEA
	check(not Story.is_spared(sim, sim.settlers[0]), "and only until Newport sails")


func test_journal_says_something() -> void:
	var sim := _jamestown()
	for page: int in Story.Page.values():
		var entry := {"page": page, "day": 5, "alive": 100, "names": ["A", "B", "C"], "lumber": 51, "smith": 1, "hunt": 1, "guns": 0, "days": 20, "food": 60, "outside": 1, "walled": 0, "lost": 5, "saved": 2, "wall": 40, "left": 30, "where": "Storehouse"}
		var words := JournalWords.page(sim, entry)
		check(words["title"] != "" and (words["say"].length() > 60 or not words["speaks"].is_empty()), "a page for %s" % Story.Page.keys()[page])


func test_core_sturgeon_wait_for_the_ship() -> void:
	var run := Plenty.sturgeon(_jamestown(true), 60)
	check(run.from >= Calendar.day_of(1607, Vector2i(6, 27)), "the sturgeon come on day %d" % run.from)
	check(run.until - run.from >= Plenty.FIRST_LASTS, "and are gone at once")


func test_core_ship_keeps_to_the_water() -> void:
	var sim := _jamestown()
	var from := SeaView.berth(sim)
	var way := SeaView.course(sim)
	for i in range(1, 41):
		var at := Vector2i(from.bezier_interpolate(from.lerp(way[1], 0.667), way[0].lerp(way[1], 0.667), way[0], i / 40.0).round())
		if sim.map.in_bounds(at):
			check_eq(sim.map.terrain_at(at), WorldMap.Terrain.DEEP, "what the ship sails over at %s" % at)


func test_core_sail_comes_down() -> void:
	var sim := _jamestown()
	var sail: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.SAIL_CHURCH)[0]
	check_eq(sail.delivered, int(sail.def()["timber"]), "all of its lumber is in it")
	check_eq(sim.apply_command({"type": "dismantle", "id": sail.id}), "", "taking it down")
	for i in 5 * B.TICKS_PER_DAY:
		sim.tick()
	check(not sim.buildings.has(sail), "nobody comes to take it down")


## The old sail comes down for a meeting house, where the chaplain goes. As a settlement they can make a church of it with no
## one off a ship, as he has been there from the start, and nobody prays there meanwhile.
func test_core_a_chapel() -> void:
	var sim := _jamestown()
	sim.apply_command({"type": "dev_stock", "good": B.Good.TIMBER, "count": 100})
	var sail: Building = sim.buildings.filter(func(each: Building) -> bool: return each.kind == Defs.SAIL_CHURCH)[0]
	var priest := Worship.chaplain(sim)
	var house := Construction.add_building(sim, Defs.MEETING_HOUSE, sim.map.landing + sim.map.inland() * 12, 0)
	Construction.finish(sim, house)
	check(sail.dismantling, "the sail stays up")
	check_eq(priest.site, house.id, "where the chaplain goes")
	check(not Upgrades.may_begin(sim, house), "a camp builds a church")
	sim.ranked_on = [1]
	check(Upgrades.may_begin(sim, house), "a settlement can't")
	check_eq(sim.apply_command({"type": "upgrade", "id": house.id, "on": true}), "", "beginning it")
	check(not Worship.churches(sim).has(house), "people pray while it is built")
	check(not Weddings.has_chapel(sim), "they marry in it already")
	priest.clear_task()
	priest.site = 0
	house.making = Upgrades.work(house)
	Upgrades.build(sim, priest, house)
	check(house.kind == Defs.CHAPEL and Worship.chapels(sim) == [house], "what it is made into")
	check_eq(priest.site, house.id, "where he is then")
	check(Weddings.has_chapel(sim) and JobRating.within(house.kind) == 2 * JobRating.within(Defs.MEETING_HOUSE), "what is better about it")


func test_core_building_against_the_wall() -> void:
	var sim := _jamestown(true)
	var wall := Palisade.standing(sim)[0]
	var against := 0
	var cells := WorldMap.cells_in(Rect2i(sim.map.start, Vector2i.ONE).grow(16))
	for cell in cells:
		var rect := Rect2i(cell, Defs.size_of(Defs.STOREHOUSE, 0))
		if Construction.placement_problem(sim, Defs.STOREHOUSE, cell) != "":
			continue
		check(not Palisade.cells(wall).any(rect.has_point), "a storehouse in the wall at %s" % cell)
		check(not wall.gates.any(func(gate: Vector2i) -> bool: return Palisade.is_beside(rect, gate)), "a storehouse in a gateway at %s" % cell)
		against += int(wall.posts.any(func(post: Vector2i) -> bool: return Palisade.is_beside(rect, post)))
	check(against > 10, "only %d places right against it" % against)
	# As many as will fit, the closest to the wall first, and everyone can still get about once it is all up.
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return [_to_wall(wall, a), a] < [_to_wall(wall, b), b])
	var homes: Array[Building] = []
	for cell in cells:
		if Construction.placement_problem(sim, Defs.HUT, cell) == "":
			homes.append(Construction.add_building(sim, Defs.HUT, cell))
	check(homes.size() > 20, "room for %d huts" % homes.size())
	sim.apply_command({"type": "dev_finish", "id": wall.id})
	for home in homes:
		Construction.finish(sim, home)
	for home in homes:
		check(sim.map.cells_beside(home.rect()).any(func(cell: Vector2i) -> bool: return sim.map.reachable(Tasks.gathering_cell(sim), cell)), "nobody can get to the hut at %s" % home.cell)
	for gate in wall.gates:
		for step in WorldMap.ORTHOGONAL:
			if not Palisade.cells(wall).has(gate + step):
				check(sim.map.reachable(Tasks.gathering_cell(sim), gate + step), "a gate leads nowhere at %s" % gate)


func _to_wall(wall: Building, cell: Vector2i) -> int:
	return wall.posts.map(func(post: Vector2i) -> int: return post.distance_squared_to(cell)).min()


func test_core_one_seine_to_a_spot() -> void:
	var sim := _jamestown()
	var taken: Dictionary[Vector2i, bool] = {}
	for cell in WorldMap.cells_in(Rect2i(sim.map.landing, Vector2i.ONE).grow(30)):
		if Construction.placement_problem(sim, Defs.FISHING_STAGE, cell) == "":
			var dock := Construction.add_building(sim, Defs.FISHING_STAGE, cell)
			check(not taken.has(dock.spot), "two at %s" % dock.spot)
			taken[dock.spot] = true
	check(taken.size() >= 2, "only %d can be built" % taken.size())


## Newport takes lumber, and the gold is only told of.
func test_core_no_gold() -> void:
	var sim := _jamestown()
	_land(sim)
	check(not Orders.lists(sim).any(func(list: Array) -> bool: return list.has(Orders.Order.GOLD)), "gold is asked for")
	while sim.ship.step < Voyages.Step.GOLD:
		Arrival.go_on(sim)
	check_eq(_pages(sim).back(), Story.Page.GOLD, "it is in the journal")
	check(not Lading.takes_ore(sim) and Construction.waits_for(sim, Defs.DIGGINGS) != Defs.Unlock.NONE, "somebody can dig")


## The river gets worse as the summer goes on, and turns fresh on 11 September, which the news says once.
func test_core_jamestown_river() -> void:
	var sim := _jamestown()
	var told: Array[String] = []
	for when: Array in [[6, 20, B.Water.POOR], [7, 15, B.Water.FOUL], [8, 15, B.Water.UNBEARABLE], [9, 10, B.Water.FOUL], [9, 11, B.Water.SWEET], [10, 1, B.Water.SWEET]]:
		sim.tick_count = Calendar.days_until(0, Vector2i(when[0], when[1])) * B.TICKS_PER_DAY
		check_eq(Water.shore_water(sim), when[2], "the river on %d/%d" % [when[0], when[1]])
		sim.news.clear()
		Water.tell_season(sim)
		for each: Dictionary in sim.news:
			told.append(each["kind"])
	check_eq(told, ["river_fresh"] as Array[String], "what the news said")
