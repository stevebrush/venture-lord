extends RefCounted
## Ships coming in from England, and what they land.

const B := preload("res://scripts/sim/balance.gd")
const Boats := preload("res://scripts/sim/boats.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Cards := preload("res://scripts/sim/cards.gd")
const Clapboard := preload("res://scripts/sim/clapboard.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Crops := preload("res://scripts/sim/crops.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Exports := preload("res://scripts/sim/exports.gd")
const Households := preload("res://scripts/sim/households.gd")
const Newcomers := preload("res://scripts/sim/newcomers.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Orders := preload("res://scripts/sim/orders.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Planters := preload("res://scripts/sim/planters.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Rats := preload("res://scripts/sim/rats.gd")
const Sailors := preload("res://scripts/sim/sailors.gd")
const Standing := preload("res://scripts/sim/standing.gd")
const Story := preload("res://scripts/sim/story.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const Warnings := preload("res://scripts/sim/warnings.gd")
const Weddings := preload("res://scripts/sim/weddings.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")


## Ships come in, lie at the landing place for a while and sail for home.
static func update_ship(sim: Colony) -> void:
	if sim.ship.at == Ship.At.SEA:
		if sim.tick_count % B.TICKS_PER_DAY == 0 and Calendar.date(sim.day())["day"] == 1:
			var soon := sim.ship.expected(sim.day())
			if soon.x - sim.day() < B.SHIP_NEWS and sim.ship.due > sim.day():
				sim.tell({"kind": "ship_due", "from": soon.x, "to": soon.y})
		# With nobody left to find, it doesn't matter when.
		if sim.day() >= sim.ship.due and not sim.is_lost():
			sim.ship.at = Ship.At.SIGHTED
			sim.ship.ticks_left = B.TICKS_PER_DAY
			sim.tell({"kind": "sail"}, sim.map.landing)
		return
	sim.ship.ticks_left -= 1
	Story.see_him_off(sim)
	if sim.ship.ticks_left > 0:
		return
	match sim.ship.at:
		Ship.At.SIGHTED:
			sim.ship.at = Ship.At.HERE
			sim.ship.ticks_left = B.SHIP_STAYS * B.TICKS_PER_DAY
			_unload(sim)
		Ship.At.HERE:
			if Lading.is_loading(sim) or Lading.stays_on(sim) or Sailors.keep_her(sim):  # She waits, and they look again tomorrow.
				sim.ship.ticks_left = B.TICKS_PER_DAY
				return
			Lading.sail(sim)
			sim.ship.at = Ship.At.LEAVING
			sim.ship.ticks_left = B.TICKS_PER_DAY
			sim.tell({"kind": "ship_left"})
			if Story.is_first_year(sim):
				Story.sailed(sim)
				Construction.note_opened(sim)
			elif sim.picks_work and sim.ship.landings.is_empty():
				Cards.deal(sim, false)
			if sim.ship.is_real and sim.ship.landings.is_empty() and not sim.picks_work:
				sim.hogs += B.HOGS_LEFT
				Warnings.say(sim, Warnings.Kind.HOGS, Defs.HOG_PEN)
		Ship.At.LEAVING:
			if sim.ship.landings.is_empty():  # The one that brought them. The next is planned.
				sim.ship.at = Ship.At.SEA
			else:
				sim.ship.plan(sim.rng.seed, sim.day())


## What the next ship will bring, if this many of its orders have been carried out.
## The same where small ones come often, for whether the colony has got any further towards the next rank.
static func small_cargo(sim: Colony) -> Dictionary:
	var cargo := {}
	var size := (2 if sim.ticked_lately > 0 else 1) + Standing.cargo_change(sim)
	var scale := B.OFTEN_BIGGER if sim.ship.landings.size() >= B.OFTEN_UNTIL else 100
	for what: String in B.OFTEN_CARGO:
		cargo[what] = int(B.OFTEN_CARGO[what][clampi(size, 0, B.OFTEN_CARGO[what].size() - 1)]) * scale * Ranks.sends(sim, what) / 10000
	return cargo


static func cargo_for(met: int) -> Dictionary:
	var cargo := {}
	for what: String in B.CARGO:
		cargo[what] = B.CARGO[what][clampi(met, 0, B.CARGO[what].size() - 1)]
	return cargo


## Puts everything ashore at the landing place, and judges how things stand. Its cargo was
## decided by how the last ship found them, and what London has thought since.
static func _unload(sim: Colony) -> void:
	var met: Array[int] = []
	var missed: Array[int] = []
	var is_silent := sim.ship.is_silent(sim.ship.landings.size())
	for order in Orders.current(sim) if not is_silent else ([] as Array[Orders.Order]):
		(met if Orders.is_met(sim, order) else missed).append(order)
	var cargo: Dictionary = B.FIRST_CARGO
	var pleased := 0
	if not sim.ship.landings.is_empty():
		var last: Dictionary = sim.ship.with_letters().back()
		pleased = int(last["met"].size()) + int(int(last.get("bonus", 0)) > 0) + int(sim.ship.cedar >= B.CEDAR) + Standing.cargo_change(sim)
		cargo = cargo_for(pleased)
	if sim.ship.is_often:  # What was done lately counts at once.
		cargo = small_cargo(sim)
	var food: int = cargo["food"] * sim.ship.food_sent / 100
	var found := sim.settlers.size()  # Whom she finds alive.
	var voyage := sim.ship.voyage()
	if not voyage.is_empty():
		cargo = Voyages.cargo(voyage, Voyages.ALL_MET if sim.ship.landings.is_empty() or is_silent else pleased)
		food = cargo["food"]
	var given := 0
	if not is_silent:
		var sent := Clapboard.sent(sim)
		Standing.judge(sim)
		given = Clapboard.take_aboard(sim, met.has(Orders.Order.CLAPBOARD), sent)
	if met.has(Orders.Order.STAVES):  # They go aboard.
		sim.staves -= B.ORDER_STAVES
	sim.buildings[0].add(B.Good.FOOD, food)
	var axes: int = 0 if sim.picks_work else cargo["axes"]
	sim.buildings[0].add(B.Good.AXE, axes)
	var hooks: int = 0 if sim.picks_work else cargo["hooks"]
	var muskets: int = 0 if sim.picks_work else cargo["muskets"]
	sim.buildings[0].add(B.Good.HOOKS, hooks)
	sim.buildings[0].add(B.Good.MUSKET, muskets)
	sim.copper += int(cargo["copper"])
	sim.war.arms += W.ARMS_SENT_OFTEN if sim.ship.is_often else W.ARMS_SENT
	if sim.picks_work:
		Crops.take_in(sim, Crops.BY_SHIP)
		if Cards.has(sim, Cards.Card.GROWER):
			Crops.take_in(sim, Crops.BY_SHIP_AFTER)
		sim.casks += PublicHouse.CASKS_BY_SHIP if PublicHouse.are_there(sim) else 0
	var wives := 0
	if sim.ship.landings.size() + 1 >= B.FAMILIES_FROM:
		wives = ceili(cargo["people"] / float(B.WIVES_SENT))
	if not voyage.is_empty():
		wives = voyage["wives"] - Weddings.aboard(sim)
	var is_first := wives > 0 and not Households.have_come(sim)
	var real: Dictionary = Planters.aboard(sim.ship.landings.size()) if sim.ship.is_real else {}
	Newcomers.bring_settlers(sim, cargo["people"], wives, not sim.picks_work, Planters.without_cards(real) if sim.picks_work else real)
	var women := Weddings.aboard(sim)
	if women > 0:
		Newcomers.bring_women(sim, women)
		if sim.ship.is_real and women == 1:
			sim.settlers.back().name = Planters.FIRST_SINGLE
	if is_first:
		sim.tell({"kind": "families"})
	Boats.replace(sim)
	Rats.come_ashore(sim)
	sim.ship.landings.append({
		"day": sim.day(), "found": found, "met": met, "missed": missed, "food": food, "axes": axes,
		"hooks": hooks, "muskets": muskets,
		"copper": cargo["copper"], "people": cargo["people"], "wives": wives, "women": women, "bonus": given, "progress": sim.ticked_lately,
	})
	sim.ship.hold = voyage.get("hold", 0)
	sim.ship.sails_by = voyage.get("sails_by", 0)
	sim.ship.boards += given if sim.ship.hold > 0 else 0
	sim.ship.eaten = 0
	sim.ship.trades = voyage.get("trades", false) and not sim.picks_work  # Nobody has any tools to sell them there.
	sim.ship.forbids_trade = false
	sim.ship.tools_had = 0
	sim.ship.had_lately = 0
	sim.ship.leak = 0
	if sim.picks_work:
		Exports.take_aboard(sim)
		Cards.deal(sim, missed.is_empty() if Orders.are_given(sim) and not is_silent else sim.ticked_lately > 0)
		sim.ticked_lately = 0
	sim.revision += 1
