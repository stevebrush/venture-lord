extends RefCounted
## The supply ships from England: when the next is due, where it is now, and what
## each one found and brought. Nobody in the colony knows the day. They know about
## when, and that gets closer as the time does.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")

## SIGHTED is the day it takes to come in, and LEAVING the day to go out of sight.
enum At { SEA, SIGHTED, HERE, LEAVING }

var at := At.SEA
var due := 0  ## The day it comes into sight.
var lean := 0  ## How far off the middle of what is expected that is, in hundredths.
var ticks_left := 0  ## Of coming in, lying at the landing place, or going.
var food_sent := 100  ## Percent of the usual food that they bring here.
## What each one found and brought, the first one first: "day", "met" and "missed"
## (Orders.Order), "food", "axes", "copper" and "people".
var landings: Array[Dictionary] = []


## Decides when the next will come. Has its own dice, so that the rest of a game
## doesn't depend on it.
func plan(seed_value: int, today: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 71 + landings.size() * 13 + 5
	var wait := B.FIRST_SHIP if landings.is_empty() else B.NEXT_SHIP
	due = today + dice.randi_range(wait.x, wait.y)
	lean = dice.randi_range(-70, 70)
	at = At.SEA


func is_about() -> bool:
	return at != At.SEA


## The first and last day it is expected, as things look on the first of this month.
func expected(today: int) -> Vector2i:
	var month_began := today - int(Calendar.date(today)["day"]) + 1
	var either_way := clampi((due - month_began) / B.SHIP_UNSURE, 4, 40)
	return Vector2i(
		maxi(today, due - either_way * (100 + lean) / 100),
		due + either_way * (100 - lean) / 100 + 1
	)


## How far in it is, from 0 out at sea to 1 at the landing place.
func how_near() -> float:
	match at:
		At.SIGHTED:
			return 1.0 - float(ticks_left) / B.TICKS_PER_DAY
		At.HERE:
			return 1.0
		At.LEAVING:
			return float(ticks_left) / B.TICKS_PER_DAY
	return 0.0


func to_dict() -> Dictionary:
	return {
		"at": at, "due": due, "lean": lean, "ticks_left": ticks_left, "food_sent": food_sent,
		"landings": landings.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	at = int(data["at"]) as At
	due = int(data["due"])
	food_sent = int(data["food_sent"])
	lean = int(data["lean"])
	ticks_left = int(data["ticks_left"])
	landings.clear()
	for entry: Dictionary in data["landings"]:
		var landing := {}
		for key: String in entry:
			var value: Variant = entry[key]
			landing[key] = value.map(func(each: Variant) -> int: return int(each)) if value is Array else int(value)
		landings.append(landing)
