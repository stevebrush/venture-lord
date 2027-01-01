extends RefCounted
## What the neighbors give in return for a gift, on their next visit. Of three, the player
## takes one. Some can be eaten or planted, and some teach the colony something for good.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const BuildTree := preload("res://scripts/sim/build_tree.gd")
const Needs := preload("res://scripts/sim/needs.gd")
const Ranks := preload("res://scripts/sim/ranks.gd")
const Health := preload("res://scripts/sim/health.gd")
const Research := preload("res://scripts/sim/research.gd")

## PLACES can be given again and again, while there is anywhere the colony hasn't seen.
## The ROOT can be too, while there are sick.
enum Gift { DEER, CORN, SEED, GIRDLING, WEIRS, BEANS, GUIDE, PLACES, SMOKING, ROOT, FEAST }

const LESSONS: Array[Gift] = [Gift.GIRDLING, Gift.WEIRS, Gift.BEANS, Gift.GUIDE, Gift.SMOKING]
## Barrels of each good.
const GOODS := {
	Gift.DEER: {B.Good.CATCH: 6},
	Gift.CORN: {B.Good.CORN: 8},
	Gift.SEED: {B.Good.SEED: 2},
}
const OFFERED := 3
## Where people choose their own work, how many times as much food they give to a camp, a settlement and a town.
const TIMES: Array[int] = [1, 2, 3, 3]
## And what their lessons there are about: each is only taught once it can be built.
const ABOUT := {
	Gift.WEIRS: Defs.FISHING_STAGE, Gift.GUIDE: Defs.HUNTING_CAMP, Gift.GIRDLING: Defs.FIELD, Gift.BEANS: Defs.FIELD, Gift.SMOKING: Defs.SMOKEHOUSE,
}
const FEAST_CHEERS := 15  ## Morale for everyone, for as long as ale does.
## What is no use without a kind of building, and isn't given while that waits for a ship.
const NEEDS := {
	Gift.SEED: Defs.FIELD, Gift.GIRDLING: Defs.FIELD, Gift.BEANS: Defs.FIELD, Gift.SMOKING: Defs.SMOKEHOUSE,
	Gift.PLACES: Defs.FIELD,
}


static func knows(sim: Colony, lesson: Gift) -> bool:
	return sim.learned.has(lesson)


## Whether they have had so much copper, where people choose their own work, that they want food with it.
static func is_tired_of_copper(sim: Colony) -> bool:
	return sim.picks_work and sim.neighbors.gifts_had >= B.GIFT_TIRES


## Whether they would like food this time. After the first gift it is one or the other, until they want both.
static func wants_food(sim: Colony) -> bool:
	return is_tired_of_copper(sim) or sim.picks_work and sim.neighbors.gifts_had > 0 and hash([sim.rng.seed, "gift", sim.neighbors.visits]) % 2 == 0


## Copper for the next gift to them. Each costs more than the last.
static func price(sim: Colony) -> int:
	return B.GIFT + B.GIFT_MORE * sim.neighbors.gifts_had if not wants_food(sim) or is_tired_of_copper(sim) else 0


## The same in barrels of food.
static func food_price(sim: Colony) -> int:
	return B.GIFT_FOOD + B.GIFT_FOOD_MORE * sim.neighbors.gifts_had if wants_food(sim) else 0


## How many they have had in the last year.
static func lately(sim: Colony) -> int:
	return sim.neighbors.gift_days.filter(func(day: int) -> bool: return sim.day() - day < B.GIFT_COUNTS_FOR).size()


## How much better they would think of the colony for another.
static func pleases(sim: Colony) -> int:
	return maxi(B.REGARD_GIFT_LEAST, B.REGARD_GIFT >> mini(lately(sim), 8)) if sim.picks_work else B.REGARD_GIFT


## Barrels of a good that come with a gift of it.
static func barrels(sim: Colony, gift: Gift, good: B.Good) -> int:
	return GOODS[gift][good] * (TIMES[Ranks.rank(sim)] if sim.picks_work and gift != Gift.SEED else 1)


## They come with drums and food, and dance.
static func hold_feast(sim: Colony) -> void:
	for settler in sim.settlers:
		settler.cheer = maxi(FEAST_CHEERS, settler.cheer if Needs.is_cheered(sim, settler) else 0)
		settler.cheered_until = maxi(settler.cheered_until, sim.day() + Needs.CHEERS_FOR)


## Three to choose from, or two if there is no use for more. Better friends have more to teach.
static func choose_offers(sim: Colony) -> Array[int]:
	var lessons: Array[int] = []
	for lesson in LESSONS:
		if not knows(sim, lesson) and _is_of_use(sim, lesson):
			lessons.append(lesson)
	var has_places := _is_of_use(sim, Gift.PLACES) and not (unseen(sim, sim.map.fields) + unseen(sim, sim.map.greens)).is_empty()
	if has_places:
		lessons.append(Gift.PLACES)
	var goods: Array[int] = []
	goods.assign(GOODS.keys().filter(func(gift: Gift) -> bool: return _is_of_use(sim, gift)))
	if sim.picks_work and Ranks.rank(sim) >= Ranks.Rank.TOWN:
		goods.append(Gift.FEAST)
	_shuffle(sim, lessons)
	_shuffle(sim, goods)
	if has_places and sim.neighbors.gifts_had <= 1:  # What anyone would ask first.
		lessons.erase(Gift.PLACES)
		lessons.push_front(Gift.PLACES)
	elif sim.picks_work and lessons.has(Gift.WEIRS):  # They have watched the colony haul its nets, and laughed.
		lessons.erase(Gift.WEIRS)
		lessons.push_front(Gift.WEIRS)
	if sim.picks_work and Ranks.rank(sim) > Ranks.Rank.CAMP:  # What has just become of use comes first.
		var newest := lessons.filter(func(gift: int) -> bool: return BuildTree.rank_for(ABOUT.get(gift, "")) == Ranks.Rank.SETTLEMENT)
		lessons.assign(newest + lessons.filter(func(gift: int) -> bool: return not newest.has(gift)))
	var offers := lessons.slice(0, 2 if sim.neighbors.regard >= B.GOOD_FRIENDS else 1)
	if Health.count_sick(sim) >= B.ROOT_FOR and sim.day() >= sim.root_until:  # They see how it is.
		offers.push_front(Gift.ROOT)
		offers = offers.slice(0, 2)
	offers.append_array(goods.slice(0, OFFERED - offers.size()))
	return offers


static func _is_of_use(sim: Colony, gift: Gift) -> bool:
	if gift == Gift.WEIRS and sim.picks_work and not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.FISHING_STAGE and each.done):
		return false
	if gift == Gift.SMOKING and sim.ship.is_real and not Research.is_heard_of(sim, Defs.SMOKEHOUSE):
		return sim.unlock_all
	if sim.picks_work and ABOUT.has(gift):
		return BuildTree.waits_for(sim, ABOUT[gift]) == Defs.Unlock.NONE
	if sim.picks_work and gift == Gift.SEED:  # A camp can lay it by. A town has its own.
		return Ranks.rank(sim) < Ranks.Rank.TOWN and not sim.ship.keeps_waiting(Defs.FIELD)
	return sim.unlock_all or not NEEDS.has(gift) or not sim.ship.keeps_waiting(NEEDS[gift])


## The middles of patches, out of these, that nobody has seen, the closest first.
static func unseen(sim: Colony, middles: Array[Vector2i]) -> Array[Vector2i]:
	var left := middles.filter(func(cell: Vector2i) -> bool: return not sim.map.is_explored(cell))
	left.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - sim.map.landing).length_squared() < (b - sim.map.landing).length_squared()
	)
	return left


## They say where the closest good land for corn and the closest green hollows are.
static func tell_of_places(sim: Colony) -> void:
	var earth := unseen(sim, sim.map.fields).slice(0, B.TOLD_OF)
	var greens := unseen(sim, sim.map.greens).slice(0, B.TOLD_OF)
	for spot in earth:
		sim.map.explore(spot, ceili(B.DARK_SIZE) + 1)
	for spot in greens:
		sim.map.explore(spot, ceili(B.HOLLOW_SIZE) + 2)
	for spot: Vector2i in earth + greens:
		sim.map.told[spot] = true
	sim.tell({"kind": "told", "fields": earth.size(), "greens": greens.size()}, (earth + greens)[0] if not (earth + greens).is_empty() else Colony.NOWHERE)


static func _shuffle(sim: Colony, list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var other := sim.rng.randi_range(0, i)
		var kept := list[i]
		list[i] = list[other]
		list[other] = kept
