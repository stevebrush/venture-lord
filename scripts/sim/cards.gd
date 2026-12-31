extends RefCounted
## The people aboard each ship who offer to stay, where people choose their own work (`sim.picks_work`). When a ship is in,
## three of them do, and the player takes one: whoever it is joins the colony, and brings the one thing they know, which
## stays with it for good. The first three are off the ship that brought everyone, as she sails for home. There is a
## fourth to choose from when London's orders were all carried out.
##
## This is instead of the engineer. What there is from the start, and what the colony's own troubles make people think of,
## is in waits_for(). When nobody is left who knows anything new, there are goods to choose from.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Building := preload("res://scripts/sim/building.gd")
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

## "opens" is a kind of building. The rest open a button in the window of one that stands, and "makes" is what that turns it into.
const CARDS := {
	Card.SMOKER: {"for": Trouble.FOOD, "trade": "smoker", "opens": Defs.SMOKEHOUSE},
	Card.STOREKEEPER: {"for": Trouble.FOOD, "trade": "storekeeper"},
	Card.BAKER: {"for": Trouble.FOOD, "trade": "baker", "skill": B.Skill.BAKER},
	Card.MASON: {"for": Trouble.HEALTH, "trade": "mason", "skill": B.Skill.CARPENTER},
	Card.SURGEON: {"for": Trouble.HEALTH, "trade": "surgeon", "makes": Defs.SICK_HOUSE},
	Card.BREWER: {"for": Trouble.SPIRITS, "trade": "brewer", "opens": Defs.PUBLIC_HOUSE},
	Card.CHAPLAIN: {"for": Trouble.SPIRITS, "trade": "chaplain", "skill": B.Skill.CHAPLAIN, "opens": Defs.CHAPEL},
	Card.CONSTABLE: {"for": Trouble.SPIRITS, "trade": "constable", "opens": Defs.WATCH_HOUSE},
	Card.WHEELWRIGHT: {"for": Trouble.WOOD, "trade": "wheelwright", "skill": B.Skill.CARPENTER},
	Card.JOINER: {"for": Trouble.WOOD, "trade": "joiner", "skill": B.Skill.CARPENTER},
	Card.THATCHER: {"for": Trouble.WOOD, "trade": "thatcher", "skill": B.Skill.CARPENTER},
	Card.SWINEHERD: {"for": Trouble.FOOD, "trade": "swineherd", "opens": Defs.HOG_PEN},
	Card.GUNNER: {"for": Trouble.NEIGHBORS, "trade": "gunner"},
	Card.INTERPRETER: {"for": Trouble.NEIGHBORS, "trade": "interpreter"},
	Card.TURNER: {"for": Trouble.SPIRITS, "trade": "turner", "skill": B.Skill.CARPENTER, "opens": Defs.NINE_PINS},
	Card.PLANTERS: {"for": Trouble.FOOD, "trade": "planter", "opens": Defs.HOMESTEAD},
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

## What waits for the first of something else to stand, so that the first days have only a few things to build.
const AFTER := {Defs.WELL: Defs.COOK_FIRE, Defs.FIELD: Defs.STOREHOUSE}
## What people think of for themselves once it is wanted: when an adviser brings it up. See warnings.gd.
const THOUGHT_OF: Array[String] = [Defs.SAIL_CHURCH, Defs.WORKSHOP, Defs.HUNTING_CAMP, Defs.SICK_TENT]


static func has(sim: Colony, card: Card) -> bool:
	return sim.unlock_all or sim.cards.has(card)


## Whoever has to come before a kind of building can be thought of, or -1.
static func who_brings(kind: String) -> int:
	for card: Card in CARDS:
		if CARDS[card].get("opens", "") == kind:
			return card
	return -1


## Whether an adviser has brought it up.
static func _is_thought_of(sim: Colony, kind: String) -> bool:
	return sim.warnings.any(func(given: Dictionary) -> bool: return given.get("building", "") == kind)


## What has to happen before a kind of building can be started, or NONE.
static func waits_for(sim: Colony, kind: String) -> Defs.Unlock:
	if kind in Defs.NOT_THERE or kind == Defs.COOPERAGE or kind in [Defs.PUBLIC_HOUSE, Defs.NINE_PINS] and not PublicHouse.are_there(sim):
		return Defs.Unlock.LATER
	if sim.unlock_all:
		return Defs.Unlock.NONE
	if Story.is_opening(sim) and kind not in Story.EARLY:
		return Defs.Unlock.LATER
	if kind == Defs.CHAPEL and Ranks.rank(sim) < Ranks.Rank.SETTLEMENT and not Orders.current(sim).has(Orders.Order.SABBATH) and not sim.opened.has(kind):
		return Defs.Unlock.RANK  # A sail does for a camp.
	if kind == Defs.WATCH_HOUSE and sim.ship.is_real:  # Ships are so few there that nobody could do anything about a thief for months.
		return Defs.Unlock.NONE if _is_thought_of(sim, kind) or sim.opened.has(kind) or Orders.current(sim).has(Orders.Order.WATCH) else Defs.Unlock.TROUBLE
	var who := who_brings(kind)
	if who >= 0:
		return Defs.Unlock.NONE if has(sim, who as Card) else Defs.Unlock.CARD
	if kind == Defs.WORKSHOP and not sim.opened.has(kind) and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.BUNKHOUSE and each.done):
		return Defs.Unlock.TROUBLE
	if kind in THOUGHT_OF:
		return Defs.Unlock.NONE if _is_thought_of(sim, kind) else Defs.Unlock.TROUBLE
	if AFTER.has(kind) and not sim.opened.has(kind):  # Once open, they stay so.
		if not sim.buildings.any(func(each: Building) -> bool: return each.kind == AFTER[kind] and each.done):
			return Defs.Unlock.FIRE if AFTER[kind] == Defs.COOK_FIRE else Defs.Unlock.STORE
	match kind:
		Defs.HUT, Defs.OUTPOST:  # Until then a bunkhouse is the one place to sleep, and a camp has enough to do where it is.
			return Defs.Unlock.NONE if Ranks.rank(sim) >= Ranks.Rank.TOWN or sim.opened.has(kind) else Defs.Unlock.RANK
		Defs.TAR_KILN:  # A camp has enough to do to feed itself.
			return Defs.Unlock.NONE if Ranks.rank(sim) >= Ranks.Rank.SETTLEMENT or sim.opened.has(kind) else Defs.Unlock.RANK
		Defs.GRAVEYARD:
			return Defs.Unlock.DEATH if sim.dead.is_empty() else Defs.Unlock.NONE
		Defs.PALISADE:
			return Defs.Unlock.NONE if War.has_begun(sim) and not (Story.is_told(sim) and sim.war.attacks == 0) else Defs.Unlock.WAR
		Defs.WATCHTOWER:
			return Defs.Unlock.NONE if War.knows_towers(sim) else Defs.Unlock.RANK
		Defs.DIGGINGS:
			return Defs.Unlock.NONE if Lading.takes_ore(sim) else Defs.Unlock.GOLD
	return Defs.Unlock.NONE


# --- Dealing ---------------------------------------------------------------------


## Whether someone could be of use here now, and isn't here yet.
static func _is_of_use(sim: Colony, card: Card) -> bool:
	if sim.cards.has(card) or card in SECOND and Ranks.rank(sim) < Ranks.Rank.SETTLEMENT:
		return false
	match card:
		Card.BREWER, Card.TURNER, Card.ALE:
			return PublicHouse.are_there(sim)
		Card.BAKER:
			return not Water.wells(sim).is_empty()
		Card.CONSTABLE:
			return sim.thefts > 0 and not sim.ship.is_real
		Card.SURGEON:  # Mount Malady wasn't built at Jamestown until about 1611, so only the tent is known there.
			return not sim.ship.is_real and waits_for(sim, Defs.SICK_TENT) == Defs.Unlock.NONE
		Card.WHEELWRIGHT, Card.JOINER:
			return waits_for(sim, Defs.WORKSHOP) == Defs.Unlock.NONE
		Card.THATCHER:
			return sim.buildings.any(func(each: Building) -> bool: return Defs.CABINS.has(each.kind) and each.done)
		Card.GUNNER:
			return not Militia.on_walls(sim).is_empty()
		Card.INTERPRETER:
			return sim.war.is_on and sim.neighbors.is_met and Town.stands(sim) and not War.is_at_war(sim)
	return true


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


## Those who are always there, until the player takes them, so that nobody waits for them in vain. The constable is once
## anything has been stolen, and whoever grows tobacco once there is a town, with more people than work.
## A surgeon is while many are sick, so that a colony that turned one down can have another.
static func _must_offer(sim: Colony) -> Array[Card]:
	var those: Array[Card] = []
	if _is_of_use(sim, Card.CONSTABLE) and sim.hands > 0:
		those.append(Card.CONSTABLE)
	if _is_of_use(sim, Card.GROWER) and Ranks.rank(sim) >= Ranks.Rank.TOWN:
		those.append(Card.GROWER)
	if _is_of_use(sim, Card.SURGEON) and sim.hands > 0 and those.size() < 2 and Health.count_ill(sim) * 100 >= STRICKEN * sim.settlers.size():
		those.append(Card.SURGEON)
	return those


## Two who answer the worst trouble in different ways, someone who answers another, and one more if London is pleased.
## Has its own dice, so that the rest of a game doesn't depend on it.
static func deal(sim: Colony, are_pleased: bool) -> void:
	sim.hand.clear()
	sim.choices = 0
	if sim.settlers.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = sim.rng.seed * 137 + sim.hands * 29 + 3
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
	var is_big := sim.ship.is_real
	var wanted := OFF_A_BIG_SHIP if is_big else DEALT + (FOR_ORDERS if are_pleased else 0)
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
	if Ranks.goals(sim).has(Ranks.Goal.PUBLIC_HOUSE) and left[Trouble.SPIRITS].has(Card.BREWER):
		needed.append(Card.BREWER)
	if sim.hands > 0 and left[Trouble.SPIRITS].has(Card.CHAPLAIN):
		needed.append(Card.CHAPLAIN)
	if not needed.is_empty() and not picked.has(Card.BREWER) and not picked.has(Card.CHAPLAIN):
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
