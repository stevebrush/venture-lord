extends RefCounted
## The supply ships from England: when the next is due, where it is now, and what
## each one found and brought. Nobody in the colony knows the day. They know about
## when, and that gets closer as the time does.

const B := preload("res://scripts/sim/balance.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Voyages := preload("res://scripts/sim/voyages.gd")

## SIGHTED is the day it takes to come in, and LEAVING the day to go out of sight.
const SOONEST := 10  ## Days from one ship leaving to the next.

enum At { SEA, SIGHTED, HERE, LEAVING }

var at := At.SEA
var due := 0  ## The day it comes into sight.
var lean := 0  ## How far off the middle of what is expected that is, in hundredths.
var ticks_left := 0  ## Of coming in, lying at the landing place, or going.
var is_often := false  ## Whether small ones come every seven weeks or so, as in Survival. See cards.gd.
var brings_cards := false  ## Whether people off them bring what they know, so that no building waits for a ship by itself. See cards.gd.
var is_real := false  ## Whether the ships are those that came to Jamestown. See voyages.gd.
## For a ship that waits to be filled: how many loads she takes, and the day she goes anyway.
var hold := 0
var sails_by := 0
## Loads sent home and not judged yet, and the barrels her sailors have eaten. See lading.gd.
var ore := 0
var lumber := 0
var boards := 0  ## Of clapboard.
var eaten := 0
## For the one whose sailors trade with the settlers. See sailors.gd.
var trades := false
## How far things have got since the first supply landed, and the day they did. See arrival.gd.
var step := Voyages.Step.LANDED
var stepped := 0
var builds := ""  ## The kind of building that her sailors help with, until there is one.
var forbids_trade := false  ## Whether the governor has.
var was_hurried := false  ## Whether she was sent home early, and London hasn't judged it yet.
var tools_had := 0  ## By her sailors, and
var had_lately := 0  ## since people were last told.
var leak := 0  ## Toward the next, in thousandths.
var cedar := 0  ## Loads of it that the Phoenix has been given.
var food_sent := 100  ## Percent of the usual food that they bring here.
## What each one found and brought, the first one first: "day", "met" and "missed"
## (Orders.Order), "food", "axes", "copper" and "people". "bonus" is the clapboard it took that nobody had ordered.
var landings: Array[Dictionary] = []


## Decides when the next will come. Has its own dice, so that the rest of a game
## doesn't depend on it.
func plan(seed_value: int, today: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 71 + landings.size() * 13 + 5
	var next := voyage()
	if not next.is_empty():
		due = maxi(today + SOONEST, dice.randi_range(next["from"], next["until"]))
	else:
		var wait := B.FIRST_SHIP if landings.is_empty() else B.NEXT_SHIP
		if is_often:
			wait = B.OFTEN_FIRST if landings.is_empty() else B.OFTEN_NEXT if landings.size() < B.OFTEN_UNTIL else B.OFTEN_LATER
		due = today + dice.randi_range(wait.x, wait.y)
	lean = dice.randi_range(-70, 70)
	at = At.SEA


## The next to land, out of history, or an empty dictionary.
func voyage() -> Dictionary:
	return Voyages.after(landings.size()) if is_real else {}


## The landings that came with a letter from London, and new orders.
func with_letters() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for i in landings.size():
		if not is_silent(i):
			found.append(landings[i])
	return found


## Whether this kind of building has to wait for a ship that hasn't come yet.
func keeps_waiting(kind: String) -> bool:
	if not is_real or brings_cards:
		return false
	if landings.size() < int(Voyages.OPENS.get(kind, 0)):
		return true
	return Voyages.OPENS_AT.has(kind) and not has_reached(Voyages.OPENS_AT[kind])


## Whether things have got this far since the first supply came. By the next ship all of it has.
func has_reached(wanted: Voyages.Step) -> bool:
	return landings.size() > 1 or (landings.size() == 1 and step >= wanted)


## Whether the ship that brought the colony has gone home.
func has_sailed() -> bool:
	return at != At.HERE or not landings.is_empty()


func is_silent(number: int) -> bool:
	return is_real and Voyages.after(number).get("silent", false)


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
		"is_real": is_real, "is_often": is_often, "brings_cards": brings_cards, "hold": hold, "sails_by": sails_by, "ore": ore, "lumber": lumber, "boards": boards, "eaten": eaten, "cedar": cedar,
		"step": step, "builds": builds, "stepped": stepped, "trades": trades, "forbids_trade": forbids_trade, "was_hurried": was_hurried, "tools_had": tools_had, "had_lately": had_lately, "leak": leak,
		"landings": landings.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	at = int(data["at"]) as At
	due = int(data["due"])
	food_sent = int(data["food_sent"])
	is_real = data["is_real"]
	is_often = data["is_often"]
	brings_cards = data["brings_cards"]
	hold = int(data["hold"])
	sails_by = int(data["sails_by"])
	ore = int(data["ore"])
	lumber = int(data["lumber"])
	boards = int(data["boards"])
	eaten = int(data["eaten"])
	cedar = int(data["cedar"])
	step = int(data["step"]) as Voyages.Step
	stepped = int(data["stepped"])
	builds = data["builds"]
	trades = data["trades"]
	forbids_trade = data["forbids_trade"]
	was_hurried = data["was_hurried"]
	tools_had = int(data["tools_had"])
	had_lately = int(data["had_lately"])
	leak = int(data["leak"])
	lean = int(data["lean"])
	ticks_left = int(data["ticks_left"])
	landings.clear()
	for entry: Dictionary in data["landings"]:
		var landing := {}
		for key: String in entry:
			var value: Variant = entry[key]
			landing[key] = value.map(func(each: Variant) -> int: return int(each)) if value is Array else int(value)
		landings.append(landing)
