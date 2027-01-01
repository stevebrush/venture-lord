extends RefCounted
## What London thinks of the governor. Each ship brings a judgment of how things have gone
## since the last, and so does the end of the governor's three years. If they think too
## little of the governor, they send for someone else.

const B := preload("res://scripts/sim/balance.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Food := preload("res://scripts/sim/food.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Town := preload("res://scripts/sim/town.gd")
const PrivateStore := preload("res://scripts/sim/private_store.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Story := preload("res://scripts/sim/story.gd")

## What is weighed. Each goes with a number, for the letter to quote.
## MEMORY is that what was praised last time is expected this time, and old faults fade.
enum Matter { MEMORY, ORDERS_DONE, ORDERS_MISSED, DEATHS, STORES, NEIGHBORS, SPIRITS, CORN, DESERTED, DIRT, LUMBER, BONUS, BURNED, CEDAR, HURRIED, SEARCHED, PROGRESS, NO_PROGRESS }
## How the governor stands with them.
enum Standing { RECALLED, WARNED, DOUBTED, TRUSTED, FAVORED }
## How a game can end. PLAYING until it has. The last two are for a chapter: see chapter.gd.
enum Ending { PLAYING, RECALLED, SERVED, PRAISED, CHARTERED, WON, LOST }


## Whether London judges the governor at all. Where the story is told in chapters, each has a goal instead.
static func is_judged(sim: Colony) -> bool:
	return not Story.is_told(sim)


static func standing_at(reputation: int) -> Standing:
	if reputation < B.RECALLED_BELOW:
		return Standing.RECALLED
	if reputation < B.WARNED_BELOW:
		return Standing.WARNED
	if reputation < B.TRUSTED_FROM:
		return Standing.DOUBTED
	return Standing.TRUSTED if reputation < B.FAVORED_FROM else Standing.FAVORED


## Everything that would be weighed if they looked now, as [Matter, change, number], leaving
## out whatever would make no difference. Only with `news_from_home` does it say what London
## made of what was sent there, as nobody here can know that.
static func weigh(sim: Colony, news_from_home := false) -> Array[Array]:
	var matters: Array[Array] = []
	var weighs := B.OFTEN_WEIGHS if sim.ship.is_often else 100
	var add := func(matter: Matter, change: int, number: int) -> void:
		var counts := change if matter == Matter.MEMORY else change * weighs / 100
		if counts != 0:
			matters.append([matter, counts, number])
	add.call(Matter.MEMORY, (B.REPUTATION - sim.reputation) * (B.OFTEN_FADES if sim.ship.is_often else B.FADES) / 100, sim.reputation)
	var orders := Orders.current(sim)
	var done := orders.filter(func(order: Orders.Order) -> bool: return Orders.is_met(sim, order)).size()
	add.call(Matter.ORDERS_DONE, done * B.FOR_AN_ORDER, done)
	add.call(Matter.ORDERS_MISSED, (orders.size() - done) * B.AGAINST_AN_ORDER, orders.size() - done)
	if not Orders.are_given(sim) and not Ranks.goals(sim).is_empty():
		add.call(Matter.PROGRESS, B.FOR_PROGRESS if sim.ticked_lately > 0 else 0, sim.ticked_lately)
		add.call(Matter.NO_PROGRESS, B.AGAINST_NO_PROGRESS if sim.ticked_lately == 0 else 0, 0)
	var bonus := Orders.bonus(sim)
	add.call(Matter.BONUS, B.FOR_BONUS if bonus.y > 0 and bonus.x >= bonus.y else 0, bonus.y)
	add.call(Matter.DEATHS, _for_deaths(sim), deaths_since(sim))
	var days := int(Food.days_of_food(sim))
	add.call(Matter.STORES, B.FOR_STORES if days >= B.WELL_STORED else (B.AGAINST_STORES if days < B.POORLY_STORED else 0), days)
	add.call(Matter.NEIGHBORS, _for_neighbors(sim), sim.neighbors.regard)
	var burned := sim.war.burnings - int(sim.last_look.get("burnings", 0))
	add.call(Matter.BURNED, B.AGAINST_BURNING if burned > 0 and sim.day() < B.LONDON_HARDENS else (B.AGAINST_BURNING_LATER if burned > 0 else 0), burned)
	var spirits := Morale.average_morale(sim)
	add.call(Matter.SPIRITS, B.FOR_SPIRITS if spirits >= B.GOOD_SPIRITS else (B.AGAINST_SPIRITS if spirits < B.LOW_SPIRITS else 0), spirits)
	var ran := sim.deserted.size() - int(sim.last_look.get("deserted", 0))
	add.call(Matter.DESERTED, maxi(B.MOST_AGAINST_DESERTERS, ran * B.AGAINST_A_DESERTER), ran)
	var corn := sim.corn_grown - int(sim.last_look["corn"])
	add.call(Matter.CORN, mini(B.MOST_FOR_CORN, corn / B.CORN_FOR_ONE), corn)
	if news_from_home and has_news(sim):
		add.call(Matter.DIRT, B.AGAINST_DIRT if sim.ship.ore > 0 else 0, sim.ship.ore)
		add.call(Matter.LUMBER, mini(B.FOR_LUMBER, (sim.ship.lumber + Clapboard.sent(sim) * B.BOARDS_ARE_WORTH) / B.LUMBER_FOR_ONE), sim.ship.lumber + Clapboard.sent(sim))
	add.call(Matter.SEARCHED, B.AGAINST_SEARCH if PrivateStore.is_written_of(sim) else 0, 0)
	add.call(Matter.HURRIED, B.AGAINST_HURRY if sim.ship.was_hurried else 0, 0)
	if news_from_home:
		add.call(Matter.CEDAR, sim.ship.cedar * B.FOR_CEDAR / B.CEDAR, sim.ship.cedar)
	return matters


## Whether word is back of what the first supply ship took home. The Phoenix had left
## England long before, so it comes with the ship after that.
static func has_news(sim: Colony) -> bool:
	return sim.ship.landings.size() >= 2 and sim.ship.ore + sim.ship.lumber + sim.ship.boards > 0


static func deaths_since(sim: Colony) -> int:
	return sim.dead.size() - int(sim.last_look["dead"])


## They expect a new colony to lose a few, and only past that do they mind.
static func _for_deaths(sim: Colony) -> int:
	var dead := deaths_since(sim)
	if dead == 0:
		return B.FOR_NO_DEATHS
	var percent := dead * 100 / maxi(1, sim.settlers.size() + dead)
	var expected := B.DEATHS_EXPECTED_AT_FIRST if sim.ship.is_real and sim.evaluations.is_empty() else B.DEATHS_EXPECTED
	return -clampi((percent - expected) / B.DEATHS_FOR_ONE, 0, B.MOST_AGAINST_DEATHS)


static func _for_neighbors(sim: Colony) -> int:
	if not sim.neighbors.is_met or Town.is_gone(sim):
		return 0
	if sim.neighbors.regard >= B.GOOD_FRIENDS:
		return B.FOR_NEIGHBORS
	if sim.neighbors.regard < B.REGARD_REFUSES:
		return B.AGAINST_NEIGHBORS * 2
	return B.AGAINST_NEIGHBORS if sim.neighbors.regard < B.HOSTILE_BELOW else 0


## What the reputation would come to if they looked now. Nobody is recalled without having
## been warned the time before.
static func would_be(sim: Colony, news_from_home := false) -> int:
	if not is_judged(sim):
		return sim.reputation
	var total := sim.reputation
	for matter in weigh(sim, news_from_home):
		total += int(matter[1])
	return clampi(total, 0 if sim.reputation < B.WARNED_BELOW else B.RECALLED_BELOW, 100)


## They look, and make up their minds. `is_last` is at the end of the governor's term.
static func judge(sim: Colony, is_last := false) -> void:
	if sim.ending == Ending.RECALLED or sim.is_lost() or not is_judged(sim):
		return
	var before := sim.reputation
	var matters := weigh(sim, not is_last)
	sim.reputation = would_be(sim, not is_last)
	if has_news(sim) and not is_last:
		sim.ship.ore = 0
		sim.ship.lumber = 0
		sim.ship.boards = 0
	sim.ship.was_hurried = false
	if not is_last:
		sim.ship.cedar = 0
	sim.evaluations.append({
		"day": sim.day(), "before": before, "after": sim.reputation, "matters": matters, "last": is_last,
	})
	sim.last_look = {"dead": sim.dead.size(), "corn": sim.corn_grown, "deserted": sim.deserted.size(), "burnings": sim.war.burnings}
	if sim.ending != Ending.PLAYING:  # The term is over, and they only play on.
		return
	if standing_at(sim.reputation) == Standing.RECALLED:
		sim.ending = Ending.RECALLED
	elif is_last:
		sim.ending = Ending.PRAISED if sim.reputation >= B.FAVORED_FROM else Ending.SERVED


## The end of the three years. There is no term where the colony works its way up instead: see ranks.gd.
static func new_day(sim: Colony) -> void:
	if sim.day() == B.TERM_DAYS and Orders.are_given(sim):
		judge(sim, true)


## How many of the four sizes of cargo up or down the next ship's is, for what they think.
static func cargo_change(sim: Colony) -> int:
	match standing_at(sim.reputation):
		Standing.FAVORED:
			return 1
		Standing.WARNED, Standing.RECALLED:
			return -1
	return 0
