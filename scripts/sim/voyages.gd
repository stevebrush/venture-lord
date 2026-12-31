extends RefCounted
## The ships that really came to Jamestown: when, and with what. Survival has ships about
## every four months instead, with cargoes from Balance.CARGO.
##
## The first supply was two ships with about 120 people. How they were split isn't known. Newport
## got in on 2 January 1608, and the Phoenix, driven off to the West Indies, on 20 April. The
## second supply came that autumn with about seventy more, "without victualls". The third came
## in August 1609, scattered by a hurricane, with hundreds of people and little for them to eat.
## Gates reached them from Bermuda on 23 May 1610.

const B := preload("res://scripts/sim/balance.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")

## The first and last day each can come into sight. What it brings, if the last orders were all
## carried out, and the people, who come whatever was done. "hold": loads that it waits for
## before it sails home, and "sails_by": the day it goes without them, or goes at all if "trades", when its sailors
## deal with the settlers. "silent": it brings
## no letter and no orders.
const JAMESTOWN: Array[Dictionary] = [
	{  # Newport, from 20 December 1607 to 31 January. He sailed on 10 April.
		"from": 220, "until": 262, "hold": 40, "sails_by": 332,
		"food": 300, "axes": 10, "hooks": 6, "muskets": 6, "copper": 40, "people": 70, "wives": 0,
	},
	{  # The Phoenix, from 15 April 1608 to 10 May. She left England beside Newport, laden as he was,
		# and knows no more than he did. She lay there until 2 June, and took home cedar.
		"from": 337, "until": 362, "silent": true, "hold": B.CEDAR, "sails_by": 385,
		"food": 200, "axes": 10, "hooks": 12, "muskets": 4, "copper": 40, "people": 50, "wives": 0,
	},
	{  # Newport again, from 15 September 1608 to 15 October. He lay there about two months, while his
		# sailors traded. "single": how many of the women have no husband, where people choose their own work. Of the
		# first two, Anne Burras had none, and was married that winter.
		"from": 490, "until": 520, "trades": true, "sails_by": 567,
		"food": 120, "axes": 10, "hooks": 6, "muskets": 8, "copper": 60, "people": 70, "wives": 2, "single": 1,
	},
	{  # What the hurricane left of nine ships, in August 1609.
		"from": 810, "until": 840,
		"food": 200, "axes": 20, "hooks": 12, "muskets": 20, "copper": 40, "people": 200, "wives": 30, "single": 20,
	},
	{  # Gates, from 15 May 1610 to 5 June. After the governor's term.
		"from": 1097, "until": 1118,
		"food": 300, "axes": 20, "hooks": 12, "muskets": 12, "copper": 60, "people": 120, "wives": 20, "single": 12,
	},
]
## What the first supply brings doesn't all come on the day she lands, but one thing after
## another, so that each can be dealt with before the next. See arrival.gd.
##   LANDED    the people, their food and a letter
##   REBUILD   the fire is out, and the engineer looks for something better to build
##   GOLD      her refiners think that they have found some, and "no talke, no hope, no worke" but that
##   SMOKE     someone sees the smoke of the Chickahominy, while copper still buys something
##   PLANTING  the ground can be cleared for corn, and the fish are back
enum Step { LANDED, REBUILD, GOLD, SMOKE, PLANTING }
## How many of these ships have to come before each of these buildings can be thought of. Before the
## first, people had a storehouse, rough lodgings, and what they caught. The fort's first well
## was dug early in 1609, so it is early here, or a second summer would be as deadly.
const OPENS := {
	Defs.WELL: 1, Defs.CHAPEL: 1, Defs.KITCHEN: 1, Defs.FIELD: 1,
	Defs.OUTPOST: 2,
	Defs.HOUSE: 3,  # The first wives come with the second supply, after the Phoenix.
	Defs.COOPERAGE: 3,  # With the order for staves.
}
## And for those that come with the first, how far things have to have got since.
const OPENS_AT := {
	Defs.WELL: Step.REBUILD, Defs.CHAPEL: Step.REBUILD, Defs.KITCHEN: Step.REBUILD,
	Defs.FIELD: Step.PLANTING,
}
const ALL_MET := 10  ## Orders, or more. The first voyage was fitted out before anyone could judge.
const GOODS: Array[String] = ["food", "axes", "hooks", "muskets", "copper"]


## The voyage after this many have come, or an empty dictionary once history has no more.
static func after(landed: int) -> Dictionary:
	return JAMESTOWN[landed] if landed < JAMESTOWN.size() else {}


## What one lands, if this many of the last orders were carried out. Nobody in London held
## back people, only goods.
static func cargo(voyage: Dictionary, met: int) -> Dictionary:
	var landed := {"people": voyage["people"]}
	var share := clampi(B.VOYAGE_LEAST + met * B.VOYAGE_FOR_AN_ORDER, B.VOYAGE_LEAST, 100)
	for what in GOODS:
		landed[what] = int(voyage[what]) * share / 100
	return landed
