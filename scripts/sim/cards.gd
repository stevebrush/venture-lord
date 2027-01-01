extends RefCounted
## The people aboard each ship who offer to stay, where people choose their own work (`sim.picks_work`). When a ship is in,
## three of them do, and the player takes one: whoever it is joins the colony, and brings the one thing they know, which
## stays with it for good. The first three are off the ship that brought everyone, as she sails for home. There is a
## fourth to choose from when London's orders were all carried out. In Survival they are drawn at random from everyone who could be of
## use with what can be built by now, and goods are as likely as people, so that no two games open alike. At Jamestown they answer the
## colony's troubles.
##
## This is instead of the engineer. What there is from the start, and what the colony's own troubles make people think of,
## is in waits_for(). When nobody is left who knows anything new, there are goods to choose from.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Building := preload("res://scripts/sim/building.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Food := preload("res://scripts/sim/food.gd")
const Health := preload("res://scripts/sim/health.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Names := preload("res://scripts/sim/names.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Shifts := preload("res://scripts/sim/shifts.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Story := preload("res://scripts/sim/story.gd")
const Town := preload("res://scripts/sim/town.gd")
const War := preload("res://scripts/sim/war.gd")
const Water := preload("res://scripts/sim/water.gd")

## Whoever knows something, and then what there is instead.
enum Card { SMOKER, STOREKEEPER, BAKER, MASON, BREWER, CHAPLAIN, CONSTABLE, WHEELWRIGHT, JOINER, SEED, COPPER, ALE, HANDS, SWINEHERD, GUNNER, INTERPRETER, PLANTERS, THATCHER, TURNER, GROWER, SURGEON }
## What each is an answer to.
enum Trouble { FOOD, HEALTH, SPIRITS, WOOD, NEIGHBORS, WORK }

## "opens" is a kind of building that there can't be without them. Everything else opens with the colony's rank: see build_tree.gd. The rest
## make better what stands, by themselves or with a button in its window, and "makes" is what that turns it into.
const CARDS := {
	Card.SMOKER: {"for": Trouble.FOOD, "trade": "smoker"},
	Card.STOREKEEPER: {"for": Trouble.FOOD, "trade": "storekeeper"},
	Card.BAKER: {"for": Trouble.FOOD, "trade": "baker", "skill": B.Skill.BAKER},
	Card.MASON: {"for": Trouble.HEALTH, "trade": "mason", "skill": B.Skill.CARPENTER},
	Card.SURGEON: {"for": Trouble.HEALTH, "trade": "surgeon", "makes": Defs.SICK_HOUSE},
	Card.BREWER: {"for": Trouble.SPIRITS, "trade": "brewer"},
	Card.CHAPLAIN: {"for": Trouble.SPIRITS, "trade": "chaplain", "skill": B.Skill.CHAPLAIN, "makes": Defs.CHAPEL},
	Card.CONSTABLE: {"for": Trouble.SPIRITS, "trade": "constable"},
	Card.WHEELWRIGHT: {"for": Trouble.WOOD, "trade": "wheelwright", "skill": B.Skill.CARPENTER},
	Card.JOINER: {"for": Trouble.WOOD, "trade": "joiner", "skill": B.Skill.CARPENTER},
	Card.THATCHER: {"for": Trouble.WOOD, "trade": "thatcher", "skill": B.Skill.CARPENTER},
	Card.SWINEHERD: {"for": Trouble.FOOD, "trade": "swineherd", "opens": Defs.HOG_PEN},
	Card.GUNNER: {"for": Trouble.NEIGHBORS, "trade": "gunner"},
	Card.INTERPRETER: {"for": Trouble.NEIGHBORS, "trade": "interpreter"},
	Card.TURNER: {"for": Trouble.SPIRITS, "trade": "turner", "skill": B.Skill.CARPENTER, "opens": Defs.NINE_PINS},
	Card.PLANTERS: {"for": Trouble.FOOD, "trade": "planter"},
	Card.GROWER: {"for": Trouble.WORK, "trade": "tobacco grower"},
}
## Those who only offer to a settlement (see ranks.gd), so that what keeps people alive comes first.
const SECOND: Array[Card] = [Card.CHAPLAIN, Card.SWINEHERD, Card.GUNNER, Card.INTERPRETER, Card.PLANTERS, Card.TURNER, Card.GROWER]
const SOWS := 3  ## That the swineherd brings.
const GOODS: Array[Card] = [Card.SEED, Card.COPPER, Card.ALE, Card.HANDS]
const SEED := 2  ## Fields of each crop.
const COPPER := 25
const CASKS := 6
const HANDS := 6

const DEALT := 3
const OFF_A_BIG_SHIP := 5  ## Who offer, off one of the few real ships that came to Jamestown,
const STAY := 3  ## and who may stay.
const STRICKEN := 10  ## Percent of everyone who is sick, with which a surgeon is.
const FOR_ORDERS := 1  ## More who offer, when all of them were carried out, but not off a big ship.
const HOT := Vector2i(6, 1)  ## The months when water sickens people, with time to do something about it,
const COOL := Vector2i(9, 1)
const LAY_IN_FROM := Vector2i(10, 1)  ## and when there should be something to do about food for the winter.
const LAY_IN_BY := Vector2i(12, 1)


static func has(sim: Colony, card: Card) -> bool:
	return sim.unlock_all or sim.cards.has(card)


## Whoever has to come before a kind of building can be thought of, or -1.
static func who_brings(kind: String) -> int:
	for card: Card in CARDS:
		if CARDS[card].get("opens", "") == kind:
			return card
	return -1


# --- Dealing ---------------------------------------------------------------------


## Whether someone could be of use here now, and isn't here yet.
static func _is_of_use(sim: Colony, card: Card) -> bool:
	if sim.cards.has(card) or card in SECOND and Ranks.rank(sim) < Ranks.Rank.SETTLEMENT:
		return false
	match card:
		Card.BREWER, Card.ALE:
			return _can_build(sim, Defs.PUBLIC_HOUSE)
		Card.TURNER:  # Like a public house, for when there is time to play.
			return PublicHouse.are_there(sim) and Ranks.rank(sim) >= Ranks.Rank.TOWN
		Card.SMOKER:
			return _can_build(sim, Defs.SMOKEHOUSE)
		Card.PLANTERS:
			return _can_build(sim, Defs.HOMESTEAD)
		Card.SEED:  # A camp can lay it by, as it keeps.
			return not sim.ship.is_real or _can_build(sim, Defs.FIELD)
		Card.BAKER:
			return not sim.ship.is_real or not Water.wells(sim).is_empty()
		Card.CONSTABLE:
			return sim.thefts > 0 and not sim.ship.is_real and _can_build(sim, Defs.WATCH_HOUSE)
		Card.SURGEON:  # Mount Malady wasn't built at Jamestown until about 1611, so only the tent is known there.
			return not sim.ship.is_real and sim.hands > 0 and _can_build(sim, Defs.SICK_TENT)
		Card.WHEELWRIGHT, Card.JOINER:
			return not Repairs.can_break_down(sim) or _can_build(sim, Defs.WORKSHOP)
		Card.THATCHER:
			return not sim.ship.is_real or sim.buildings.any(func(each: Building) -> bool: return Defs.CABINS.has(each.kind) and each.done)
		Card.GUNNER:
			return sim.war.is_on and _can_build(sim, Defs.PALISADE) if not sim.ship.is_real else not Militia.on_walls(sim).is_empty()
		Card.INTERPRETER:
			return sim.war.is_on and sim.neighbors.is_met and Town.stands(sim) and not War.is_at_war(sim)
	return true


static func _can_build(sim: Colony, kind: String) -> bool:
	return BuildTree.waits_for(sim, kind) == Defs.Unlock.NONE


## How badly each trouble weighs on the colony, or soon will.
static func troubles(sim: Colony) -> Dictionary[Trouble, int]:
	var people := maxi(1, sim.settlers.size())
	var month := int(Calendar.date(sim.day())["month"])
	return {
		Trouble.FOOD: clampi(60 - int(Food.days_of_food(sim)), 0, 60) + (20 if month >= 9 else 0),
		Trouble.HEALTH: mini(60, Health.count_ill(sim) * 200 / people) + (30 if month >= 5 and month <= 8 else 0),
		Trouble.SPIRITS: 100 - Morale.average_morale(sim) + (15 if sim.thefts > sim.thieves_caught else 0),
		Trouble.NEIGHBORS: mini(70, War.anger(sim) * 2) + (15 if sim.war.attacks > 0 else 0) if sim.war.is_on else 0,
		Trouble.WORK: Shifts.idle_and_off(sim).x * 100 / people if sim.picks_work else 0,
		Trouble.WOOD: 40 if month >= 8 and month <= 11 else 20,
	}


## At Jamestown, those who are always there until the player takes them, so that nobody waits for them in vain. Whoever grows tobacco is
## once there is a town, with more people than work.
static func _must_offer(sim: Colony) -> Array[Card]:
	var those: Array[Card] = []
	if _is_of_use(sim, Card.GROWER) and Ranks.rank(sim) >= Ranks.Rank.TOWN:
		those.append(Card.GROWER)
	return those


## Anyone at all who could be of use, all as likely. Only a chaplain is always among those who offer to a settlement until there is one,
## as it can't become a town without a chapel.
static func _draw(sim: Colony, dice: RandomNumberGenerator, wanted: int) -> Array[int]:
	var all: Array[int] = []
	for card: Card in CARDS.keys() + GOODS:
		if _is_of_use(sim, card):
			all.append(card)
	var picked: Array[int] = []
	if all.has(Card.CHAPLAIN):
		all.erase(Card.CHAPLAIN)
		picked.append(Card.CHAPLAIN)
	while picked.size() < wanted and not all.is_empty():
		picked.insert(dice.randi_range(0, picked.size()), all.pop_at(dice.randi_range(0, all.size() - 1)))
	return picked


## Who offers to stay off this ship, and one more if London is pleased.
## Has its own dice, so that the rest of a game doesn't depend on it.
static func deal(sim: Colony, are_pleased: bool) -> void:
	sim.hand.clear()
	sim.choices = 0
	if sim.settlers.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = sim.rng.seed * 137 + sim.hands * 29 + 3
	var is_big := sim.ship.is_real
	var wanted := OFF_A_BIG_SHIP if is_big else DEALT + (FOR_ORDERS if are_pleased else 0)
	var picked := _answer_troubles(sim, dice, wanted) if is_big else _draw(sim, dice, wanted)
	var taken: Array[String] = []
	for settler in sim.settlers:
		taken.append(settler.name)
	for who in sim.dead:
		taken.append(who["name"])
	var names := Names.pick(dice, picked.size(), taken)
	for i in picked.size():
		var known := Planters.who_is(sim, CARDS[picked[i]]["trade"]) if CARDS.has(picked[i]) else ""
		sim.hand.append({"card": picked[i], "name": known if known != "" else names[i] if CARDS.has(picked[i]) else ""})
	if is_big:
		sim.choices = mini(STAY - 1, sim.hand.size() - 1)
	sim.hands += 1
	sim.revision += 1


## Two who answer the worst trouble in different ways, and then those who answer others.
static func _answer_troubles(sim: Colony, dice: RandomNumberGenerator, wanted: int) -> Array[int]:
	var weights := troubles(sim)
	if sim.hands == 0:  # By then everyone has seen food spoil.
		weights[Trouble.FOOD] = 1000
	elif Calendar.is_in_season(sim.day(), HOT, COOL):
		weights[Trouble.HEALTH] = 1000
	var order: Array[Trouble] = []
	order.assign(weights.keys())
	order.sort_custom(func(a: Trouble, b: Trouble) -> bool: return weights[a] > weights[b] or (weights[a] == weights[b] and a < b))
	var left: Dictionary[Trouble, Array] = {}
	for trouble in order:
		var those: Array[int] = []
		for card: Card in CARDS:
			if CARDS[card]["for"] == trouble and _is_of_use(sim, card):
				those.insert(dice.randi_range(0, those.size()), card)
		left[trouble] = those
	var picked: Array[int] = []
	var from_the_worst := 2
	for card in _must_offer(sim):
		left[CARDS[card]["for"]].erase(card)
		picked.append(card)
		if sim.hands > 0:  # The first three are all about food.
			from_the_worst -= 1
	for trouble in order:  # The worst that anyone can do something about.
		if not left[trouble].is_empty():
			for i in mini(from_the_worst, left[trouble].size()):
				picked.append(left[trouble].pop_front())
			break
	var needed: Array[Card] = []  # So that nobody waits for years for what would mend it.
	if sim.hands > 0 and left[Trouble.SPIRITS].has(Card.CHAPLAIN):
		needed.append(Card.CHAPLAIN)
	if not needed.is_empty() and not picked.has(Card.CHAPLAIN):
		var one := needed[sim.hands % needed.size()]
		left[Trouble.SPIRITS].erase(one)
		picked.append(one)
	if Calendar.is_in_season(sim.day(), LAY_IN_FROM, LAY_IN_BY) and not left[Trouble.FOOD].is_empty() and not picked.any(func(card: int) -> bool: return CARDS[card]["for"] == Trouble.FOOD):
		picked.append(left[Trouble.FOOD].pop_front())
	while picked.size() < wanted and left.values().any(func(those: Array) -> bool: return not those.is_empty()):
		for trouble: Trouble in _by_turns(order, sim.hands):
			var is_there := picked.any(func(card: int) -> bool: return CARDS[card]["for"] == trouble)
			var are_others := order.any(func(each: Trouble) -> bool: return not left[each].is_empty() and not picked.any(func(card: int) -> bool: return CARDS[card]["for"] == each))
			if picked.size() < wanted and not left[trouble].is_empty() and not (is_there and are_others):
				picked.append(left[trouble].pop_front())
	var goods := GOODS.filter(func(card: Card) -> bool: return _is_of_use(sim, card))
	while picked.size() < wanted and not goods.is_empty():
		picked.append(goods.pop_at(dice.randi_range(0, goods.size() - 1)))
	return picked


## So that the odd one out isn't always about the same thing: the order, begun from another place each time.
static func _by_turns(order: Array[Trouble], turn: int) -> Array[Trouble]:
	var from := turn % order.size()
	return order.slice(from) + order.slice(0, from)


## The player takes one of those on offer, by its place in `sim.hand`, and the rest sail on.
static func choose(sim: Colony, place: int) -> String:
	if place < 0 or place >= sim.hand.size():
		return "Nobody like that offers to stay."
	var given := sim.hand[place]
	if sim.choices > 0:  # A cargo of tar paid for another.
		sim.choices -= 1
		sim.hand.remove_at(place)
	else:
		sim.hand.clear()
	take(sim, int(given["card"]) as Card, given["name"])
	Construction.note_opened(sim)
	return ""


static func take(sim: Colony, card: Card, name: String) -> void:
	match card:
		Card.SEED:
			for crop: int in sim.seeds.size():
				if Crops.is_food(crop) or has(sim, Card.GROWER):
					Crops.take_in(sim, {crop: SEED})
		Card.COPPER:
			sim.copper += COPPER
		Card.ALE:
			sim.casks += CASKS
		Card.HANDS:
			Newcomers.bring_settlers(sim, HANDS)
		Card.INTERPRETER:  # Who lives with the neighbors, and isn't one of the settlers.
			sim.cards.append(card)
			sim.interpreter = name
			sim.tell({"kind": "stayed", "name": name, "card": card})
		_:
			sim.cards.append(card)
			sim.hogs += SOWS if card == Card.SWINEHERD else 0
			if card == Card.GROWER:
				Crops.take_in(sim, Crops.WITH_GROWER)
			var who := Newcomers.bring_one(sim, name) if card != Card.PLANTERS else Newcomers.bring_couple(sim, name)
			who.trade = CARDS[card]["trade"]
			who.skill = CARDS[card].get("skill", B.Skill.NONE)
			who.hates = Defs.Work.NONE
			if card == Card.CHAPLAIN:
				who.demeanor = B.Demeanor.STEADY
			sim.tell({"kind": "stayed", "name": name, "card": card}, who)
	sim.revision += 1
