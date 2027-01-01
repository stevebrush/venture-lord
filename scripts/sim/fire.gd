extends RefCounted
## The fire at Jamestown. On 7 January 1608, five days after the first supply came in, the
## newcomers "accidentally fired their quarters and so the towne, which being but thatched with
## reeds, the fire was so fierce as it burnt their Pallisado's", in that extreme frost.
##
## A home where a fire is lit catches, and it can't be saved. The wind carries it to any roof
## within 36 feet, and from that to the next. But people with buckets can keep some of them wet,
## and a fire can't get past those. Or they pull one down with hooks, as English towns did, so that
## there is nothing left to burn: that takes fewer hands, and what was in it is carried out. The
## player says which, as far as there are hands. A building burns for a day and is gone, with
## whatever is in it. The real fire left about three buildings.
##
## Where people choose their own work, what raiders burn is not lost: it is shut until carpenters have fixed it.
## Where the winter is told as a story it is the great one: the wind takes it farther, it begins at a home and the fullest storehouse
## at once, so that neither can be saved, and the palisade near it burns too. What it took stands in ruins, for the player to rebuild.
##
## Raiders set buildings alight too, one or two at a time, in the summer, when it only jumps to a
## roof right beside. See fighting.gd.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Story := preload("res://scripts/sim/story.gd")
const Winter := preload("res://scripts/sim/winter.gd")

const TOOLS: Array[B.Good] = [B.Good.AXE, B.Good.HOOKS, B.Good.MUSKET]


## Whether it would burn. What is built of brick doesn't, whatever its roof is.
static func can_burn(building: Building) -> bool:
	return building.done and building.def()["covered"] and not building.bricked


## Whether a fire could jump from one of these to the other.
static func jumps(from: Rect2i, to: Rect2i, reach := B.FIRE_JUMPS) -> bool:
	return from.grow(reach).intersects(to)


## What stands close enough to an area for a fire to jump between them.
static func near(sim: Colony, rect: Rect2i, reach := B.FIRE_JUMPS) -> Array[Building]:
	return sim.buildings.filter(func(each: Building) -> bool: return can_burn(each) and each.rect() != rect and jumps(rect, each.rect(), reach))


## What burns, as [id, how many jumps from the first], if people keep these `saved` ones wet, or pull them down.
static func spread(sim: Colony, first: Building, saved: Array) -> Array[Array]:
	var burning: Array[Array] = [[first.id, 0]]
	var reached := {first.id: true}
	for id in sim.fire.get("also", []):
		if sim.building_by_id(id) != null:
			burning.append([id, 0])
			reached[id] = true
	var i := 0
	while i < burning.size():
		var from := sim.building_by_id(burning[i][0])
		for other in near(sim, from.rect(), sim.fire["reach"]):
			if not reached.has(other.id) and not saved.has(other.id) and (not only_scorches(sim) or Repairs.wears(other)):
				reached[other.id] = true
				burning.append([other.id, int(burning[i][1]) + 1])
		i += 1
	return burning


## Whether what burns now can be fixed afterward. That is only so of what raiders burn, where there are carpenters.
static func only_scorches(sim: Colony) -> bool:
	return sim.picks_work and sim.fire.get("by_raiders", false)


## Whether this is the one that takes the town.
static func is_great(sim: Colony) -> bool:
	return sim.fire.get("great", false)


## Ticks for it to get from one roof to the next.
static func catches(sim: Colony) -> int:
	return B.GREAT_FIRE_CATCHES if is_great(sim) else B.FIRE_CATCHES


## People to keep one roof wet.
static func hands_each(sim: Colony) -> int:
	return B.GREAT_FIRE_HANDS if is_great(sim) else B.FIRE_HANDS


static func is_burning(sim: Colony) -> bool:
	return not sim.fire.is_empty()


## Whether this building is alight now, so that it can be drawn so.
static func is_alight(sim: Colony, building: Building) -> bool:
	return is_burning(sim) and sim.fire["burning"].any(func(each: Array) -> bool:
		return each[0] == building.id and _elapsed(sim) >= int(each[1]) * catches(sim)
	)


static func _elapsed(sim: Colony) -> int:
	return sim.tick_count - int(sim.fire["began"])


## Everything that would burn if nobody did anything, but for the buildings it began in.
static func at_risk(sim: Colony) -> Array[Building]:
	var found: Array[Building] = []
	for each in spread(sim, sim.building_by_id(sim.fire["first"]), []).slice(1 + sim.fire["also"].size()):
		found.append(sim.building_by_id(each[0]))
	return found


## How many buildings there are people enough to keep wet, if none is pulled down.
static func can_save(sim: Colony) -> int:
	return hands(sim) / hands_each(sim)


## How many people it takes to keep so many wet, and pull so many down.
static func hands_for(sim: Colony, saved: int, pulled: int) -> int:
	return saved * hands_each(sim) + pulled * B.FIRE_HOOKS


static func hands(sim: Colony) -> int:
	return sim.settlers.filter(func(each: Settler) -> bool: return each.site >= 0 and each.sick == 0).size()


## Whether there is still time to choose.
static func can_choose(sim: Colony) -> bool:
	return is_burning(sim) and _elapsed(sim) < B.FIRE_CATCHES


## The player says which to save, and which to pull down.
static func fight(sim: Colony, saved: Array, pulled: Array = []) -> String:
	if not can_choose(sim):
		return "It is too late for that."
	if is_great(sim) and not pulled.is_empty():
		return "It moves too fast for that."
	if hands_for(sim, saved.size(), pulled.size()) > hands(sim):
		return "There aren't people enough to save so many."
	if pulled.any(saved.has):
		return "It can't be saved and pulled down."
	var there := at_risk(sim).map(func(each: Building) -> int: return each.id)
	if not (saved + pulled).all(func(id: int) -> bool: return there.has(id)):
		return "The fire isn't near that."
	sim.fire["saved"] = saved.duplicate()
	sim.fire["pulled"] = pulled.duplicate()
	sim.fire["burning"] = spread(sim, sim.building_by_id(sim.fire["first"]), saved + pulled)
	return ""


## Sets a building alight. Until the player says otherwise, people save what they would think
## of first: the food, and then the roofs over most heads.
static func start(sim: Colony, first: Building) -> void:
	sim.fires += 1
	if not Story.is_told(sim):
		_light(sim, first, [], false, B.FIRE_BLOWN)
		return
	var store := _fullest(sim)
	_light(sim, first, [store.id] if store != null and store != first else [], false, B.GREAT_FIRE_BLOWN)
	Story.sound_alarm(sim, first.title())


static func _fullest(sim: Colony) -> Building:
	var best: Building = null
	for each in sim.buildings:
		if each.kind == Defs.STOREHOUSE and can_burn(each) and (best == null or each.food() > best.food()):
			best = each
	return best


## Raiders have set these alight. It doesn't count as the fire of the first winter.
static func start_raid(sim: Colony, ids: Array) -> void:
	_light(sim, sim.building_by_id(ids[0]), ids.slice(1), true, B.FIRE_JUMPS)


static func _light(sim: Colony, first: Building, also: Array, by_raiders: bool, reach: int) -> void:
	sim.fire = {
		"began": sim.tick_count, "first": first.id, "also": also, "by_raiders": by_raiders, "reach": reach,
		"saved": [], "pulled": [], "burning": [], "food": 0, "tools": 0, "lost": 0, "homeless": 0, "great": Story.is_told(sim) and not by_raiders, "wall": 0,
	}
	var saved: Array[int] = []
	for i in can_save(sim):
		var left := spread(sim, first, saved).slice(1 + also.size())
		if left.is_empty():
			break
		left.sort_custom(func(a: Array, b: Array) -> bool: return _worth(sim, a[0]) > _worth(sim, b[0]))
		saved.append(left[0][0])
	fight(sim, saved)
	sim.revision += 1


static func _worth(sim: Colony, id: int) -> int:
	var building := sim.building_by_id(id)
	return building.food() * 1000 + int(building.def()["homes"]) * 10 + int(building.def()["timber"])


static func update(sim: Colony) -> void:
	if not is_burning(sim):
		return
	if _elapsed(sim) == B.FIRE_CATCHES:  # In time, before it is there.
		for id: int in sim.fire["pulled"]:
			_pull_down(sim, sim.building_by_id(id))
	var is_over := true
	for each: Array in sim.fire["burning"]:
		var burned := _elapsed(sim) - int(each[1]) * catches(sim)
		if burned == B.FIRE_LASTS:
			_fall(sim, sim.building_by_id(each[0]))
		is_over = is_over and burned >= B.FIRE_LASTS
	if is_over and is_great(sim):
		Story.tell_of_fire(sim, {"lost": sim.fire["lost"], "food": sim.fire["food"], "saved": sim.fire["saved"].size(), "wall": sim.fire["wall"], "left": sim.total_food()})
		sim.fire = {}
	elif is_over:
		sim.tell({
			"kind": "burned", "lost": sim.fire["lost"], "saved": sim.fire["saved"].size(), "pulled": sim.fire["pulled"].size(), "tools": sim.fire["tools"],
			"can_be_fixed": only_scorches(sim), "food": sim.fire["food"], "homeless": sim.fire["homeless"],
		})
		sim.fire = {}


static func _fall(sim: Colony, building: Building) -> void:
	if building == null:  # Taken down since.
		return
	sim.fire["lost"] += 1
	if only_scorches(sim):
		Repairs.burn(sim, building)
		return
	sim.fire["food"] += building.food()
	for tool: B.Good in TOOLS:
		sim.fire["tools"] += building.amount(tool)
	_turn_out(sim, building)
	var rect := building.rect()
	sim.ashes.append([rect.position.x, rect.position.y, rect.size.x, rect.size.y, sim.day() + B.ASHES_LIE])
	if is_great(sim):
		Repairs.to_ruin(sim, building)
		building.stock.clear()
		building.by_fire = true
		sim.fire["wall"] += Palisade.burn(sim, rect)
		return
	building.stock.clear()
	building.work = 0
	Dismantling.remove_if_clear(sim, building)


## Its people carry out what is in it, and half its lumber, to the landing place.
static func _pull_down(sim: Colony, building: Building) -> void:
	if building == null:
		return
	_turn_out(sim, building)
	for good: int in building.stock:
		if good not in [B.Good.WATER, B.Good.TIMBER]:
			sim.buildings[0].add(good, building.amount(good))
	sim.buildings[0].add(B.Good.TIMBER, building.amount(B.Good.TIMBER) + Dismantling.lumber_back(building))
	building.stock.clear()
	building.work = 0
	Dismantling.remove_if_clear(sim, building)


static func _turn_out(sim: Colony, building: Building) -> void:
	for settler in sim.settlers:
		if settler.home == building.id:
			settler.home = 0
			sim.fire["homeless"] += 1


## Once a day: ashes wash away, and in the days after the first supply comes in, the fire.
static func new_day(sim: Colony) -> void:
	if not sim.ashes.is_empty():
		var before := sim.ashes.size()
		sim.ashes.assign(sim.ashes.filter(func(each: Array) -> bool: return each[4] > sim.day()))
		sim.revision += int(sim.ashes.size() != before)
	if not sim.ship.is_real or sim.fires > 0 or sim.needs_off or sim.ship.landings.size() != 1:
		return
	var since := sim.day() - int(sim.ship.landings[0]["day"])
	if since < B.GREAT_FIRE_AFTER if Story.is_told(sim) else since < B.FIRE_AFTER.x or (since < B.FIRE_AFTER.y and not Winter.is_frost(sim)):
		return
	var lit := sim.buildings.filter(func(each: Building) -> bool:
		return can_burn(each) and not each.is_cold and Winter.burns(each, sim.day()) > 0 and Winter.is_lived_in(sim, each)
	)
	if Story.is_told(sim):
		_begin_the_great(sim, lit)
	elif not lit.is_empty():
		start(sim, lit[sim.rng.randi_range(0, lit.size() - 1)])


## At the home closest to the fullest storehouse, or at whatever has a roof if nobody has one with a fire in it.
static func _begin_the_great(sim: Colony, homes: Array[Building]) -> void:
	var from: Array[Building] = homes if not homes.is_empty() else sim.buildings.filter(can_burn)
	if from.is_empty():
		return
	var store := _fullest(sim)
	var best := from[0]
	for each in from:
		if store != null and each != store and each.cell.distance_squared_to(store.cell) < best.cell.distance_squared_to(store.cell):
			best = each
	start(sim, best)
