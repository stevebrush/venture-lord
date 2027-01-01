extends RefCounted
## What opens when, where people choose their own work (`sim.picks_work`). The colony's rank opens buildings, all of them known from the
## first day, so that a player can plan for what hasn't gone wrong yet. Two come with what somebody brings off a ship: sows, and a
## set of pins. Everyone else who stays makes better what can be built already: see cards.gd. Nothing ever waits for a
## death, a theft or a raid.
##
## A scenario has a list of its own, by what happens in its story.

const Cards := preload("res://scripts/sim/cards.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Story := preload("res://scripts/sim/story.gd")

## By Ranks.Rank, in the order that the Build window has them in.
const CAMP: Array[String] = [
	Defs.LUMBER_CAMP, Defs.STOREHOUSE, Defs.BUNKHOUSE, Defs.COOK_FIRE, Defs.WELL, Defs.FISHING_STAGE, Defs.MEETING_HOUSE, Defs.SICK_TENT, Defs.GRAVEYARD,
]
const SETTLEMENT: Array[String] = [
	Defs.HUNTING_CAMP, Defs.FIELD, Defs.SMOKEHOUSE, Defs.WORKSHOP, Defs.TAR_KILN, Defs.WATCH_HOUSE, Defs.PALISADE,
]
const TOWN: Array[String] = [Defs.PUBLIC_HOUSE, Defs.HUT, Defs.HOMESTEAD, Defs.OUTPOST, Defs.WATCHTOWER]
const BY_RANK: Array = [CAMP, SETTLEMENT, TOWN]

## At Jamestown a lumber camp is there from the start (Story.EARLY), what a camp has and these once Newport has sailed, the rest of what a settlement
## has with the first ship from England, and then what a town has when it is one. There are no fish that winter, so hunting can't wait.
const AS_HE_SAILS: Array[String] = [Defs.HUNTING_CAMP, Defs.WATCH_HOUSE, Defs.PALISADE]


## All of it, in order.
static func kinds() -> Array[String]:
	var all: Array[String] = []
	for each: Array in BY_RANK:
		all.append_array(each)
	return all + [Defs.HOG_PEN, Defs.NINE_PINS] as Array[String]


## The rank that opens a kind of building, or -1 if none does.
static func rank_for(kind: String) -> int:
	return BY_RANK.find_custom(func(those: Array) -> bool: return those.has(kind))


## Whether there is such a building in this game at all.
static func is_there(sim: Colony, kind: String) -> bool:
	if kind in Defs.NOT_THERE or kind in Defs.FOR_WAR and not sim.war.is_on:
		return false
	if kind == Defs.WORKSHOP:
		return Repairs.can_break_down(sim)
	if kind in [Defs.PUBLIC_HOUSE, Defs.NINE_PINS]:
		return PublicHouse.are_there(sim)
	return rank_for(kind) >= 0 or Cards.who_brings(kind) >= 0


## What a kind of building waits for, or NONE.
static func waits_for(sim: Colony, kind: String) -> Defs.Unlock:
	if not is_there(sim, kind):
		return Defs.Unlock.LATER
	if sim.unlock_all:
		return Defs.Unlock.NONE
	var who := Cards.who_brings(kind)
	if who >= 0:
		return Defs.Unlock.NONE if Cards.has(sim, who as Cards.Card) else Defs.Unlock.CARD
	var needed := rank_for(kind)
	if Story.is_told(sim) and needed < Ranks.Rank.TOWN:
		if needed != Ranks.Rank.CAMP and kind not in AS_HE_SAILS:
			return Defs.Unlock.NONE if not sim.ship.landings.is_empty() else Defs.Unlock.SHIP
		return Defs.Unlock.SAILING if Story.is_opening(sim) and kind not in Story.EARLY else Defs.Unlock.NONE
	return Defs.Unlock.NONE if Ranks.rank(sim) >= needed else Defs.Unlock.RANK
