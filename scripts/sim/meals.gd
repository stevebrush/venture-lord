extends RefCounted
## How good the meals are, where people choose their own work (`sim.picks_work`): plain, good or hearty. It goes by
## how many kinds of food are cooked, the water, whether there are ovens, and a baker. Better meals mend morale
## faster and keep sickness off. How much a barrel makes is the same everywhere.

const B := preload("res://scripts/sim/balance.gd")
const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Kitchens := preload("res://scripts/sim/kitchens.gd")
const PublicHouse := preload("res://scripts/sim/public_house.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Water := preload("res://scripts/sim/water.gd")

enum Grade { PLAIN, GOOD, HEARTY }
enum Part { VARIETY, WATER, OVENS, BAKER }

const GOOD_FROM := 2  ## Points.
const HEARTY_FROM := 4
const POT := 4  ## The last barrels cooked, which are what the variety goes by.
const MEALS := 8  ## From a barrel, wherever it is cooked.
const SERVED: Array[Settler.Meal] = [Settler.Meal.HOT, Settler.Meal.GOOD, Settler.Meal.HEARTY]  ## By Grade.
## What each grade adds to how fast morale mends in a day, on top of any hot meal, and the percentage left of what
## bad water does.
const CHEERS: Array[int] = [0, 1, 2]
const HARMS: Array[int] = [100, 75, 50]
const WORTH_WALKING := 4.0  ## Cells farther that people go for each grade better.


## What makes the meals good here, or bad, in points.
static func parts(sim: Colony, kitchen: Building) -> Dictionary[Part, int]:
	var found: Dictionary[Part, int] = {
		Part.VARIETY: clampi(kinds(kitchen).size() - 1, 0, 2),
		Part.WATER: [1, 0, -1, -1][water(sim, kitchen)],
	}
	found[Part.OVENS] = int(kitchen.kind == Defs.KITCHEN)
	found[Part.BAKER] = int(Kitchens.has_baker(sim, kitchen))
	return found


static func grade_now(sim: Colony, kitchen: Building) -> Grade:
	var points := 0
	for each: int in parts(sim, kitchen).values():
		points += each
	return Grade.HEARTY if points >= HEARTY_FROM else Grade.GOOD if points >= GOOD_FROM else Grade.PLAIN


## The different foods that have gone into the meals lately.
static func kinds(kitchen: Building) -> Array[int]:
	var found: Array[int] = []
	for food in kitchen.pot:
		if not found.has(food):
			found.append(food)
	return found


## How bad the water there is, as a Balance.Water, or what they would fetch if there is none.
static func water(sim: Colony, kitchen: Building) -> B.Water:
	var there := kitchen.amount(B.Good.WATER)
	if there > 0:
		return clampi(roundi(float(kitchen.foul) / there), 0, B.Water.UNBEARABLE) as B.Water
	return Water.water_for(sim, kitchen).get("water", B.Water.POOR)


## The food to put in the pot next, or to fetch: whatever has been in it least, and then what goes bad soonest.
static func in_turn(sim: Colony, kitchen: Building) -> Array[B.Good]:
	var foods := B.FOODS.duplicate()
	var order := []
	var for_ale := PublicHouse.wants_wheat(sim)
	for i in foods.size():
		order.append([kitchen.pot.count(foods[i]) if foods[i] in B.FRESH and not (for_ale and foods[i] == B.Good.WHEAT) else POT + 1, i])
	order.sort()
	var found: Array[B.Good] = []
	for each: Array in order:
		found.append(foods[each[1]])
	return found


## Once a barrel has been cooked.
static func cooked(sim: Colony, kitchen: Building, food: B.Good) -> void:
	kitchen.pot.append(food)
	kitchen.pot = kitchen.pot.slice(-POT)
	kitchen.grade = grade_now(sim, kitchen)
