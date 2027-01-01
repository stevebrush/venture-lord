extends RefCounted
## The neighbors' visits to the colony, and the bargains struck there or, by a party that
## has gone to trade, in their own town. What is bought in the town, the party carries home.
## Either way it is paid for out of what the colony has.
##
## Wherever a function takes a `party`, it is the one that has gone to them, or null for
## when they have come to the colony.

const Burial := preload("res://scripts/sim/burial.gd")
const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Food := preload("res://scripts/sim/food.gd")
const Gifts := preload("res://scripts/sim/gifts.gd")
const Hauling := preload("res://scripts/sim/hauling.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Town := preload("res://scripts/sim/town.gd")
const Tools := preload("res://scripts/sim/tools.gd")
const Woodcutting := preload("res://scripts/sim/woodcutting.gd")
const War := preload("res://scripts/sim/war.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")


# --- Bargains ----------------------------------------------------------------


## The party that is waiting to trade in the neighbors' town, or null.
static func party_in_town(sim: Colony) -> Expedition:
	for party in sim.parties:
		if party.is_bargaining and party.aim == Expedition.Aim.TRADE:
			return party
	return null


## Whose town a party has gone to. For null, it is those who come to the colony.
static func whose_town(sim: Colony, party: Expedition) -> Neighbors:
	return sim.others[party.goal] if party != null and Expedition.is_far(party.goal) else sim.neighbors


## Whether there is any use for seed corn yet. If not, nobody offers it.
static func sells_seed(sim: Colony) -> bool:
	return sim.unlock_all or not sim.ship.keeps_waiting(Defs.FIELD)


## The barrels of seed corn (x) and food (y) the neighbors have to trade.
static func on_offer(sim: Colony, party: Expedition) -> Vector2i:
	var there := Vector2i(sim.neighbors.seed, sim.neighbors.food) if party == null else party.offered
	return there if sells_seed(sim) else Vector2i(0, there.y)


## See Neighbors.quote().
static func quote(sim: Colony, party: Expedition, seeds: int, barrels: int, axes: int) -> Dictionary:
	var asks := B.TOWN_ASKS_BY_BOAT if party != null and party.by_boat else 100
	return whose_town(sim, party).quote(sim.day(), seeds, barrels, axes, on_offer(sim, party).y, asks)


## Why a bargain can't be struck, or "" if it can: copper for so many barrels of
## seed corn and of food, so many axes for more food, and perhaps a gift of copper.
static func trade_problem(sim: Colony, party: Expedition, seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	if party == null and sim.neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	if party == null and sim.neighbors.only_looks():
		return "They haven't come to trade."
	if gift and party != null:
		return "Give them gifts when they come to you."
	if seeds == 0 and barrels == 0 and for_axes == 0 and not gift:
		return "Choose something to trade."
	if whose_town(sim, party).regard < B.REGARD_REFUSES and seeds + barrels + for_axes > 0:
		return "They won't trade with you. They might take a gift."
	var bargain := quote(sim, party, seeds, barrels, for_axes)
	if sim.copper < bargain["copper"] + (Gifts.price(sim) if gift else 0):
		return "You don't have enough copper."
	if gift and Outposts.food_in_store(sim) < Gifts.food_price(sim):
		return "You don't have enough food in store."
	if for_axes > Tools.at_hand(sim, B.Good.AXE):
		return "You have no more axes."
	var there := on_offer(sim, party)
	if seeds > there.x:
		return "They don't have that much seed corn."
	# The last axe may buy less than it is worth, but it has to buy something.
	var without_last: int = quote(sim, party, 0, barrels, maxi(0, for_axes - 1))["food"]
	if barrels > there.y or (for_axes > 0 and barrels + without_last >= there.y):
		return "They don't have that much corn."
	var buying: int = seeds + barrels + bargain["food"]
	if party != null and buying > 0 and buying > party.room(sim.workers_at(party.site()).size()):
		return "They can't carry any more."
	return ""


## Strikes a bargain. Visitors then set off home, and so does a party.
static func trade(sim: Colony, seeds: int, barrels: int, for_axes: int, gift: bool) -> String:
	var party := _whose_turn(sim)
	var problem := trade_problem(sim, party, seeds, barrels, for_axes, gift)
	if problem != "":
		return problem
	var bargain := quote(sim, party, seeds, barrels, for_axes)
	var paid: int = bargain["copper"] + (Gifts.price(sim) if gift else 0)
	var bought: int = barrels + bargain["food"]
	var near := whose_town(sim, party)
	near.copper_had += paid * 100
	near.axes_had += for_axes * 100
	near.food_gone += bought * 100
	sim.copper -= paid
	Tools.hand_over(sim, B.Good.AXE, for_axes)
	if gift:
		Outposts.take_food(sim, Gifts.food_price(sim))
		near.regard = mini(100, near.regard + Gifts.pleases(sim) * (2 if near == sim.neighbors and sim.interpreter != "" else 1))
		near.gifts_had += 1
		near.gift_days = near.gift_days.filter(func(day: int) -> bool: return sim.day() - day < B.GIFT_COUNTS_FOR)
		near.gift_days.append(sim.day())
		near.owes_gift = true
	sim.seed_bought += seeds
	sim.food_bought += bought
	if party != null:
		party.seed += seeds
		party.bought += bought
		var last := near.last_deal
		if seeds + barrels + for_axes > 0 and (last < 0 or sim.day() - last >= B.DEAL_PLEASES_AFTER):
			near.regard = mini(100, near.regard + B.REGARD_TRADED)
			near.last_deal = sim.day()
		return end_visit(sim)
	near.pleased = true
	bring_in(sim, B.Good.SEED, seeds)
	bring_in(sim, B.Good.CORN, bought)
	if seeds + bought > 0:
		sim.tell({"kind": "traded", "food": bought, "seed": seeds})
	return end_visit(sim)


## The party in the town comes first, as the game waits for the player at each.
static func _whose_turn(sim: Colony) -> Expedition:
	return party_in_town(sim)


## Puts something that was bought or given where the neighbors come, if it has room.
static func bring_in(sim: Colony, good: B.Good, count: int) -> void:
	if count <= 0:
		return
	if good == B.Good.SEED and sim.picks_work:
		Crops.from_neighbors(sim, count)
		return
	Hauling.take_in(sim, good, count, meeting_place(sim).cell)
	if good == B.Good.SEED and not sim.has_had_seed:
		sim.has_had_seed = true
		if not sim.unlock_all:
			sim.tell({"kind": "unlocked", "by": Defs.Unlock.SEED})


static func end_visit(sim: Colony) -> String:
	var party := _whose_turn(sim)
	if party != null:
		party.is_bargaining = false
		if not party.is_beyond():  # They still have to come back to where they can be seen.
			party.stop = 0
		return ""
	if sim.neighbors.visit != Neighbors.Visit.HERE:
		return "Nobody is here to trade."
	sim.neighbors.leave()
	send_party(sim, sim.neighbors.home)
	return ""


## Takes one of the gifts the visitors have brought.
static func choose_gift(sim: Colony, gift: int) -> String:
	if not sim.neighbors.gifts.has(gift):
		return "They haven't offered that."
	sim.neighbors.gifts.clear()
	if Gifts.GOODS.has(gift):
		for good: B.Good in Gifts.GOODS[gift]:
			bring_in(sim, good, Gifts.barrels(sim, gift, good))
	elif gift == Gifts.Gift.ROOT:
		sim.root_until = sim.day() + B.ROOT_LASTS
	elif gift == Gifts.Gift.FEAST:
		Gifts.hold_feast(sim)
	elif gift == Gifts.Gift.PLACES:
		Gifts.tell_of_places(sim)
	else:
		sim.learned.append(gift)
	sim.revision += 1
	return ""


# --- Visits ------------------------------------------------------------------


## Explorers have reached their town, so now they know where to find the colony.
static func meet(sim: Colony) -> void:
	if not sim.neighbors.is_met:
		sim.neighbors.is_met = true
		sim.neighbors.plan_visit(B.FIRST_VISIT, sim.rng)


## Whether they will come to see who has landed, and haven't yet, so that nobody need look
## for them.
static func comes_first(sim: Colony) -> bool:
	return sim.neighbors.bargains_hard and not sim.neighbors.is_met


## Where they bargain hard: they come first, and copper is worth less for each day that sailors have to trade it in.
static func new_day(sim: Colony) -> void:
	var near := sim.neighbors
	if not near.bargains_hard:
		return
	if comes_first(sim) and near.visit == Neighbors.Visit.AWAY and sim.day() >= B.FIRST_COMES:
		invite(sim)
		# They saw the ships come up the river, and were on their way before anyone landed.
		var gone := near.path.size() * B.FIRST_COMES_FROM / 100
		if gone > 0:
			near.pos = Vector2(near.path[gone - 1])
			near.path = near.path.slice(gone)
	if would_relieve(sim):
		var corn := _relief(sim)
		invite(sim)
		if near.visit == Neighbors.Visit.COMING:
			near.given = corn
			near.relief_from = -1
	if would_help(sim):
		invite(sim)
		if near.visit == Neighbors.Visit.COMING:
			near.helped += 1
			near.helped_on = sim.day()
			near.given = B.HELP
	if sim.ship.at == Ship.At.HERE and _sailors_spend(sim) and near.copper_worth > B.COPPER_LEFT:
		if near.copper_worth == 100 and near.is_met:
			sim.tell({"kind": "copper_falls"})
		near.copper_worth = maxi(B.COPPER_LEFT, near.copper_worth - B.COPPER_FALLS)
		for goal in sim.others:  # Word of it goes round, and so does the copper.
			sim.others[goal].copper_worth = near.copper_worth


## Whether the sailors of a ship from England are trading copper away. Those of the first take
## some weeks to find their way to the town.
static func _sailors_spend(sim: Colony) -> bool:
	return sim.ship.landings.size() > 1 or (sim.ship.has_reached(Voyages.Step.SMOKE) and sim.day() - sim.ship.stepped >= B.COPPER_HOLDS)


## The same corn and bread, to a party that comes to their town before they have brought it.
static func give_relief(sim: Colony, party: Expedition) -> void:
	var near := sim.neighbors
	if not has_relief(sim):
		return
	party.given = _relief(sim)
	if party.given > 0:
		near.relief_from = -1


## How many barrels that is. They can see how people are fed: all of it goes to those with nothing
## in store, less to those with more, and none to a colony that is well provided for.
static func _relief(sim: Colony) -> int:
	var need := clampi(roundi((B.RELIEF_NEEDED.y - Food.days_of_food(sim)) * 100.0 / (B.RELIEF_NEEDED.y - B.RELIEF_NEEDED.x)), 0, 100)
	var barrels := B.RELIEF * (60 + sim.neighbors.regard * 4 / 5) / 100 * need / 100
	return barrels if barrels >= B.RELIEF_LEAST else 0


## Whether they would bring corn and bread to the colony in its first autumn, unasked and once,
## though it is their harvest. "It pleased God, after a while, to send those people to relieve us
## with victuals," wrote George Percy of September 1607.
static func would_relieve(sim: Colony) -> bool:
	return has_relief(sim) and sim.neighbors.is_met and sim.neighbors.visit == Neighbors.Visit.AWAY and _relief(sim) > 0 and _is_free_to_come(sim)


static func has_relief(sim: Colony) -> bool:
	var near := sim.neighbors
	return near.relief_from >= 0 and sim.day() >= near.relief_from and sim.day() <= B.RELIEF_UNTIL and near.regard >= B.REGARD_REFUSES


## Whether they would bring food to a colony that is starving in its first winter.
static func would_help(sim: Colony) -> bool:
	var near := sim.neighbors
	if not near.bargains_hard or not near.is_met or near.visit != Neighbors.Visit.AWAY or not sim.ship.landings.is_empty():
		return false
	if sim.day() < B.HELP_FROM or near.regard < B.HELP_REGARD or near.helped >= B.HELPS or sim.settlers.is_empty():
		return false
	if near.helped_on >= 0 and sim.day() - near.helped_on < B.HELP_AGAIN:
		return false
	var is_starving := Food.count_hungry(sim) * 100 >= sim.settlers.size() * B.HELP_HUNGRY
	return (is_starving or Food.days_of_food(sim) < B.HELP_AT) and _would_come(sim)


## They see how much food there is, and ask what the hungry will pay. Not on the day they
## give some away. Those far off can only see how the party looks, which is as hungry.
static func size_up(sim: Colony, near: Neighbors) -> void:
	near.presses = 100
	if not near.bargains_hard or not near.people().get("sizes_up", true):
		return
	if near == sim.neighbors and (has_relief(sim) or near.given > 0):
		return
	var left := Food.days_of_food(sim)
	if left < B.OUT_AT or Food.count_hungry(sim) * 100 >= sim.settlers.size() * B.OUT_HUNGRY:
		near.presses = B.PRESSES_OUT
	elif left < B.LOW_AT:
		near.presses = B.PRESSES_LOW


static func update_neighbors(sim: Colony) -> void:
	if Town.is_gone(sim):
		return
	if not sim.neighbors.is_met and sim.neighbors.visit == Neighbors.Visit.AWAY and sim.war.attacks == 0:
		if sim.picks_work and sim.day() >= B.COMES_LOOKING and sim.tick_count % B.TICKS_PER_DAY == 0 and _would_come(sim):
			invite(sim)  # They have seen the colony's smoke too.
		return
	if not sim.neighbors.path.is_empty():
		var far := sim.neighbors.path.size()
		sim.neighbors.pos = sim.map.walk(sim.neighbors.pos, sim.neighbors.path)
		if comes_first(sim) and far >= B.FIRST_SEEN_FROM and sim.neighbors.path.size() < B.FIRST_SEEN_FROM:
			sim.tell({"kind": "armed_men"})
		return
	match sim.neighbors.visit:
		Neighbors.Visit.AWAY:
			sim.neighbors.ticks_left -= 1
			if sim.neighbors.ticks_left <= 0 and _would_come(sim):
				invite(sim)
		Neighbors.Visit.COMING:
			if not sim.neighbors.is_met:
				sim.neighbors.is_met = true
				sim.meetings.append({"who": sim.neighbors.who, "went": 0, "day": sim.day()})
			size_up(sim, sim.neighbors)
			sim.neighbors.arrive(sim.day())
			bring_in(sim, B.Good.CORN, sim.neighbors.given)
			# They see how many have died, and that the colony is weak.
			if Burial.lying_near(sim, meeting_place(sim).rect().get_center(), B.BODY_SEEN) > 0:
				sim.neighbors.regard = maxi(0, sim.neighbors.regard - B.BODIES_SEEN)
				sim.tell({"kind": "saw_dead", "name": sim.neighbors.people()["name"]})
			if sim.neighbors.owes_gift:  # One for the one they were given.
				sim.neighbors.owes_gift = false
				sim.neighbors.gifts = Gifts.choose_offers(sim)
		Neighbors.Visit.HERE:
			sim.neighbors.ticks_left -= 1
			if sim.neighbors.ticks_left <= 0:
				end_visit(sim)
		Neighbors.Visit.GOING:
			if not sim.neighbors.go_home(sim.rng):
				sim.tell({"kind": "trader_away", "name": sim.neighbors.people()["speaker"]})


## Not while they are needed at home, or a party is on its way to trade with them there.
static func _would_come(sim: Colony) -> bool:
	return not sim.neighbors.stays_home(sim.day()) and _is_free_to_come(sim)


static func _is_free_to_come(sim: Colony) -> bool:
	return not War.keeps_away(sim) and not sim.parties.any(func(each: Expedition) -> bool:
		return each.goal == Expedition.Goal.TOWN
	)


## They set out from their town.
static func invite(sim: Colony) -> void:
	var to := _where_to_stand(sim, meeting_place(sim))
	if sim.map.reachable(sim.map.town, to):
		sim.neighbors.set_out(sim.day(), sim.map.town, sim.rng)
		send_party(sim, to)


## Where the neighbors come to: the storehouse closest to their town, or the landing place
## until there is one.
static func meeting_place(sim: Colony) -> Building:
	var best := sim.buildings[0]
	for store in sim.buildings:
		if store.kind != Defs.STOREHOUSE or not store.done or store.emptying:
			continue
		var is_closer := WorldMap.distance(store.cell, sim.map.town) < WorldMap.distance(best.cell, sim.map.town)
		if best.kind == Defs.LANDING or is_closer:
			best = store
	return best


## In front of a building if they can, and clear of trees.
static func _where_to_stand(sim: Colony, place: Building) -> Vector2i:
	var best := Colony.NOWHERE
	var best_score := -100
	for cell in sim.map.cells_beside(place.rect()):
		var score := 3 if place.is_beyond(cell, Vector2(0, 1)) else (1 if place.is_beyond(cell, Vector2(1, 0)) else 0)
		score -= Woodcutting.trees_for(sim, null, Rect2i(cell, Vector2i(2, 2))).size()
		if score > best_score:
			best = cell
			best_score = score
	return best


static func send_party(sim: Colony, to: Vector2i) -> void:
	sim.neighbors.path = sim.map.find_path(Vector2i(sim.neighbors.pos.round()), to)
