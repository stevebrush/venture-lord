extends RefCounted
## What the neighbors give when they think well of the colony. Of three, the player takes
## one. Some can be eaten or planted, and some teach the colony something for good.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")

enum Gift { DEER, CORN, SEED, GIRDLING, WEIRS, BEANS, GUIDE }

const LESSONS: Array[Gift] = [Gift.GIRDLING, Gift.WEIRS, Gift.BEANS, Gift.GUIDE]
## Barrels of each good.
const GOODS := {
	Gift.DEER: {B.Good.FOOD: 6},
	Gift.CORN: {B.Good.CORN: 8},
	Gift.SEED: {B.Good.SEED: 2},
}
const OFFERED := 3


static func knows(sim: Colony, lesson: Gift) -> bool:
	return sim.learned.has(lesson)


## Three to choose from. Better friends have more to teach.
static func choose_offers(sim: Colony) -> Array[int]:
	var lessons: Array[int] = []
	for lesson in LESSONS:
		if not knows(sim, lesson):
			lessons.append(lesson)
	var goods: Array[int] = []
	goods.assign(GOODS.keys())
	_shuffle(sim, lessons)
	_shuffle(sim, goods)
	var offers := lessons.slice(0, 2 if sim.neighbors.regard >= B.GOOD_FRIENDS else 1)
	offers.append_array(goods.slice(0, OFFERED - offers.size()))
	return offers


static func _shuffle(sim: Colony, list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := sim.rng.randi_range(0, i)
		var kept := list[i]
		list[i] = list[other]
		list[other] = kept
