extends RefCounted
## A party sent out to explore: who is in it, how far it has got and what it has seen.
## What it does is in exploring.gd.

const B := preload("res://scripts/sim/balance.gd")

## Where a party can go: to the smoke, which is the neighbors' town, either way along the
## shore, as seen looking out to sea, or up the river. Outposts are for seeing the rest of
## the country. UP_RIVER is to people farther off, up the smaller river and past the edge of the map. SPRING is
## to look for clean water, wherever that is.
enum Goal { TOWN, LEFT, RIGHT, RIVER, UP_RIVER, SPRING }
## Gathering to leave, on the way out, stopping at the far end, and on the way back.
enum Phase { MUSTER, OUT, THERE, BACK }

## What those who go to a town want: to deal, to be given corn on pain of war, to take it, or to
## burn the town as well. PEACE is to ask for it, under a white flag.
enum Aim { TRADE, DEMAND, SEIZE, BURN, PEACE }

const FIRST_SITE := -10  ## Below every building's id, and Building.PLANNED.

var goal := Goal.TOWN
var stage := 0  ## How many trips that way came before. Each goes further.
var aim := Aim.TRADE
var by_boat := false  ## In the shallop, and not on foot. See boats.gd.
var phase := Phase.MUSTER
var members: Array[int] = []  ## Their ids, in the order they walk.
var trained: Array[int] = []  ## Those of them from a bulwark where men are trained.
var went := 0  ## How many, at the start.
var ticks := 0  ## Since they left.

var route: Array[Vector2i] = []  ## All the way out.
var leg: Array[Vector2i] = []  ## What is left to walk, since they last stopped together.
var gone := 0  ## How far along the route the leg began, on the way out.
var front := 0  ## The cell of the leg that whoever leads is making for.
var stop := 0  ## Ticks of standing still left, at the far end.

var days := 0  ## How long it should take them, there and back.
var risk := 0  ## Percent.
var muskets := 0

## For trading in the neighbors' town: what the town has to offer them (seed corn, then
## food), and the barrels they are carrying home.
var offered := Vector2i.ZERO
var is_first := false  ## Whether they were the first to meet the neighbors.
var is_bargaining := false  ## Whether the town is waiting to hear what they want.
var was_refused := false  ## They offered too little for peace,
var made_peace := false  ## or made it.
var seed := 0
var bought := 0
var given := 0  ## Barrels they were given on top, which the townsmen help to carry.

var lost: Array[String] = []
var fish := 0  ## Fishing spots they found.
var knew := 0  ## Cells the colony had seen before they left,
var knew_fields := 0  ## patches of good soil,
var knew_greens := 0  ## and green hollows.


## What a settler's `site` is while they are with this party.
func site() -> int:
	return site_for(goal)


static func site_for(where: Goal) -> int:
	return FIRST_SITE - where


static func is_shore(where: Goal) -> bool:
	return where in [Goal.LEFT, Goal.RIGHT]


## Whether it is to a town that they go.
static func is_town(where: Goal) -> bool:
	return where == Goal.TOWN or is_far(where)


## Whether that is past the edge of the map.
static func is_far(where: Goal) -> bool:
	return where == Goal.UP_RIVER


## Whether they have gone on past the edge of the map, where nobody can see them.
func is_beyond() -> bool:
	return phase == Phase.THERE and is_far(goal)


func is_out() -> bool:
	return phase != Phase.MUSTER


## How many cells further than usual each of them sees, between them.
func sees() -> int:
	return B.PARTY_SEES if is_out() else 0


## Barrels that so many people could carry on top of what they have.
func room(people: int) -> int:
	return people * int(B.LOAD[B.Good.FOOD]) - seed - bought


func to_dict() -> Dictionary:
	return {
		"goal": goal, "stage": stage, "by_boat": by_boat, "phase": phase, "members": members.duplicate(), "trained": trained.duplicate(), "went": went,
		"ticks": ticks, "route": _numbers(route), "leg": _numbers(leg), "gone": gone, "front": front, "stop": stop,
		"days": days, "risk": risk, "muskets": muskets, "lost": lost.duplicate(), "fish": fish,
		"knew": knew, "knew_fields": knew_fields, "knew_greens": knew_greens,
		"offered": [offered.x, offered.y], "is_bargaining": is_bargaining, "is_first": is_first,
		"seed": seed, "bought": bought, "given": given, "aim": aim, "was_refused": was_refused, "made_peace": made_peace,
	}


func from_dict(data: Dictionary) -> void:
	goal = int(data["goal"]) as Goal
	stage = int(data["stage"])
	by_boat = data["by_boat"]
	phase = int(data["phase"]) as Phase
	members.clear()
	for id: Variant in data["members"]:
		members.append(int(id))
	went = int(data["went"])
	ticks = int(data["ticks"])
	route = _cells(data["route"])
	leg = _cells(data["leg"])
	gone = int(data["gone"])
	front = int(data["front"])
	stop = int(data["stop"])
	days = int(data["days"])
	risk = int(data["risk"])
	muskets = int(data["muskets"])
	lost.assign(data["lost"])
	trained.assign(data["trained"].map(func(id: float) -> int: return int(id)))
	fish = int(data["fish"])
	knew = int(data["knew"])
	knew_fields = int(data["knew_fields"])
	knew_greens = int(data["knew_greens"])
	offered = Vector2i(int(data["offered"][0]), int(data["offered"][1]))
	is_bargaining = data["is_bargaining"]
	is_first = data["is_first"]
	seed = int(data["seed"])
	bought = int(data["bought"])
	given = int(data["given"])
	aim = int(data.get("aim", Aim.TRADE)) as Aim
	was_refused = data["was_refused"]
	made_peace = data["made_peace"]


static func _numbers(cells: Array[Vector2i]) -> Array:
	return cells.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])


static func _cells(numbers: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for entry: Array in numbers:
		cells.append(Vector2i(int(entry[0]), int(entry[1])))
	return cells
