extends RefCounted
## What each kind of building is and costs.

const B := preload("res://scripts/sim/balance.gd")

const LANDING := "landing"
const LUMBER_CAMP := "lumber_camp"
const STOREHOUSE := "storehouse"
const COTTAGE := "cottage"

## What the player can build, in the order it is offered.
const CAN_BUILD: Array[String] = [LUMBER_CAMP, STOREHOUSE, COTTAGE]

## timber: loads needed. work: person-ticks to build. workers_min, workers_max:
## how many people can be sent to it. With fewer, building stops.
## keeps: goods stored here. food_capacity: barrels under cover, or -1 for no
## limit. homes: people it houses.
const DEFS := {
	LANDING: {
		"name": "Landing place",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": 0,
		"workers_min": 0,
		"workers_max": 0,
		"keeps": [B.Good.FOOD],
		"food_capacity": -1,
		"homes": 0,
	},
	LUMBER_CAMP: {
		"name": "Lumber camp",
		"size": Vector2i(2, 2),
		"timber": 0,
		"work": B.TICKS_PER_DAY / 4,
		"workers_min": 1,
		"workers_max": 5,
		"keeps": [B.Good.TIMBER],
		"food_capacity": 0,
		"homes": 0,
	},
	STOREHOUSE: {
		"name": "Storehouse",
		"size": Vector2i(3, 2),
		"timber": 30,
		"work": 250 * B.TICKS_PER_DAY,
		"workers_min": 10,
		"workers_max": 15,
		"keeps": [B.Good.FOOD],
		"food_capacity": 200,
		"homes": 0,
	},
	COTTAGE: {
		"name": "Cottage",
		"size": Vector2i(2, 2),
		"timber": 12,
		"work": 60 * B.TICKS_PER_DAY,
		"workers_min": 3,
		"workers_max": 5,
		"keeps": [],
		"food_capacity": 0,
		"homes": 5,
	},
}
