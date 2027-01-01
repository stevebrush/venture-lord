extends RefCounted
## What upgrades take, where people choose their own work: lumber for what is built, food for long work whose people have to be fed, and
## copper for what is of metal or to pay the neighbors. All of it is taken at once, and comes back if the work is given up.
## Nothing that a rank takes should ever cost copper, as somebody who gave theirs away could never get on.
## A price is a dictionary with what there is of "lumber", "food" and "copper".

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")

const KINDS: Array[String] = ["lumber", "food", "copper"]


static func in_hand(sim: Colony, kind: String) -> int:
	match kind:
		"lumber":
			return Construction.lumber_in_hand(sim)
		"food":
			return Outposts.food_in_store(sim)
	return sim.copper


## Whether there is too little of one part of it.
static func is_short(sim: Colony, price: Dictionary, kind: String) -> bool:
	return price.get(kind, 0) > 0 and in_hand(sim, kind) < price[kind]


## What there is too little of, or "".
static func problem(sim: Colony, price: Dictionary) -> String:
	for kind in KINDS:
		if is_short(sim, price, kind):
			return "It takes %d %s, and you have %d." % [price[kind], kind, in_hand(sim, kind)]
	return ""


static func take(sim: Colony, price: Dictionary) -> void:
	Construction.take_lumber(sim, price.get("lumber", 0))
	if price.get("food", 0) > 0:
		Outposts.take_food(sim, price["food"])
	sim.copper -= price.get("copper", 0)


## Back at the landing place.
static func give_back(sim: Colony, price: Dictionary) -> void:
	sim.buildings[0].add(B.Good.TIMBER, price.get("lumber", 0))
	if price.get("food", 0) > 0:
		sim.buildings[0].add(B.Good.FOOD, price["food"])
	sim.copper += price.get("copper", 0)
