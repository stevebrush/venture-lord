extends RefCounted
## The trade between the settlers and the sailors of the second supply, in the autumn of 1608.
## Of "two or three hundred Axes, Chissels, Hows, and Pick-axes, scarce twentie could be found"
## six or seven weeks after she came, John Smith wrote: people gave them for the sailors' butter,
## cheese, beef and biscuit, and the sailors gave them to the neighbors for furs.
##
## While she lies there tools go, out of the stores and out of people's hands, and food comes
## for them. The governor can let it be, forbid it, which takes a watch and which people mind,
## or send her home before her time, which London minds.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tools := preload("res://scripts/sim/tools.gd")

const WANTED: Array[B.Good] = [B.Good.AXE, B.Good.HOOKS, B.Good.MUSKET]


## Whether a ship whose sailors trade lies at the landing place.
static func are_here(sim: Colony) -> bool:
	return sim.ship.at == Ship.At.HERE and sim.ship.trades


## Whether she stays longer than ships do.
static func keep_her(sim: Colony) -> bool:
	return are_here(sim) and sim.day() < sim.ship.sails_by


## Whether there is a watch with people on duty, to see a rule about it kept.
static func has_watch(sim: Colony) -> bool:
	return sim.buildings.any(func(house: Building) -> bool:
		return house.kind == Defs.WATCH_HOUSE and house.done and sim.settlers.any(func(each: Settler) -> bool: return each.site == house.id and each.sick == 0)
	)


## Whether the rule is made, and kept.
static func is_stopped(sim: Colony) -> bool:
	return sim.ship.forbids_trade and has_watch(sim)


static func new_day(sim: Colony) -> void:
	if not are_here(sim) or sim.needs_off:
		return
	var tools := 0
	for tool in WANTED:
		tools += Tools.at_hand(sim, tool)
	sim.ship.leak += tools * B.TOOLS_LEAK * (B.WATCHED_LEAK if is_stopped(sim) else 100) / 100
	while sim.ship.leak >= 1000:
		sim.ship.leak -= 1000
		sell_one(sim)
	if sim.ship.had_lately > 0 and (sim.day() - int(sim.ship.landings.back()["day"])) % B.TRADE_TOLD == 0:
		sim.tell({"kind": "sailors_had", "tools": sim.ship.had_lately, "food": sim.ship.had_lately * B.TOOL_BUYS})
		sim.ship.had_lately = 0


## Somebody rows out after dark with a tool. The neighbors have it before the week is out, and
## will give less for the next.
static func sell_one(sim: Colony) -> void:
	var counts := WANTED.map(func(tool: B.Good) -> int: return maxi(0, Tools.at_hand(sim, tool)))
	var total: int = counts.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
	if total == 0:
		return
	var roll := sim.rng.randi_range(0, total - 1)
	for i in WANTED.size():
		roll -= counts[i]
		if roll < 0:
			Tools.hand_over(sim, WANTED[i], 1)
			if WANTED[i] == B.Good.AXE:
				sim.neighbors.axes_had += 100
			break
	sim.buildings[0].add(B.Good.FOOD, B.TOOL_BUYS)
	sim.ship.tools_had += 1
	sim.ship.had_lately += 1


## Makes the rule, or lifts it.
static func forbid(sim: Colony, on: bool) -> String:
	if on and not has_watch(sim):
		return "It takes a watch house, with people in it, to see that kept."
	sim.ship.forbids_trade = on
	return ""


## Sends her home as soon as she is unloaded, whatever she came to do.
static func send_home(sim: Colony) -> String:
	if not keep_her(sim):
		return "There is no ship to send home."
	sim.ship.was_hurried = true
	sim.ship.sails_by = sim.day()
	return ""
