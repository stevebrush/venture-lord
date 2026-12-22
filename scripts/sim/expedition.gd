extends RefCounted
## A party sent out to explore: who is in it, how far it has got and what it has seen.
## What it does is in exploring.gd.

const B := preload("res://scripts/sim/balance.gd")

## Where a party can go: to the smoke, which is the neighbors' town, either way along the
## shore, as seen looking out to sea, overland, to see what is there, or up the river.
enum Goal { TOWN, LEFT, RIGHT, INLAND, RIVER }
## Gathering to leave, on the way out, stopping at the far end, and on the way back.
enum Phase { MUSTER, OUT, THERE, BACK }
enum Turned { AT_THE_END, FOR_FOOD, HURT }  ## Why they came back from where they did.

## The parties there are to choose from. A big one spreads out, and so `sees` further to
## either side, in cells.
const PARTIES: Array[Dictionary] = [
	{"people": 6, "sees": 0},
	{"people": 18, "sees": 2},
	{"people": 30, "sees": 4},
]
const FIRST_SITE := -10  ## Below every building's id, and Building.PLANNED.

var goal := Goal.TOWN
var kind := 0  ## Which of PARTIES.
var by_boat := false  ## In the shallop, and not on foot. See boats.gd.
var phase := Phase.MUSTER
var members: Array[int] = []  ## Their ids, in the order they walk.
var went := 0  ## How many, at the start.
var ticks := 0  ## Since they left.

var route: Array[Vector2i] = []  ## All the way out.
var leg: Array[Vector2i] = []  ## What is left to walk, since they last stopped together.
var gone := 0  ## How far along the route the leg began, on the way out.
var front := 0  ## The cell of the leg that whoever leads is making for.
var stop := 0  ## Ticks of standing still left, once they are all there.
var is_stopped := false

## Food, in ticks of rest. See Balance.MEAL.
var packed := 0
var eaten := 0
var owed := 0  ## What they were hungry for when they left.

## For trading in the neighbors' town: what they brought, what the town has to offer them
## (seed corn, then food), and the barrels they are carrying home.
var copper := 0
var axes := 0
var offered := Vector2i.ZERO
var is_first := false  ## Whether they were the first to meet the neighbors.
var is_bargaining := false  ## Whether the town is waiting to hear what they want.
var seed := 0
var bought := 0

var turned := Turned.AT_THE_END
var lost: Array[String] = []
var fish := 0  ## Fishing spots they found.
var regard := 0  ## How they changed what the neighbors think.
var knew := 0  ## Cells the colony had seen before they left.


## What a settler's `site` is while they are with this party.
func site() -> int:
	return site_for(goal)


static func site_for(where: Goal) -> int:
	return FIRST_SITE - where


static func is_shore(where: Goal) -> bool:
	return where in [Goal.LEFT, Goal.RIGHT]


func is_out() -> bool:
	return phase != Phase.MUSTER


## How many cells further than usual each of them sees, between them.
func sees() -> int:
	return PARTIES[kind]["sees"] if is_out() else 0


## Barrels that so many people could carry on top of what they have.
func room(people: int) -> int:
	return people * int(B.LOAD[B.Good.FOOD]) - ceili(float(packed - eaten) / B.BARREL) - seed - bought


## The chance each day, out of a thousand, that someone sets upon them. `regard` is what
## the neighbors think of the colony. People in good heart look out for each other.
static func danger(where: Goal, people: int, regard: int, morale := B.USUAL_MORALE) -> int:
	var risk := maxi(0, B.SAFE_IN_TOWN - people) * B.TOWN_DANGER
	if is_shore(where) or where == Goal.RIVER:
		risk = maxi(0, B.SAFE_ON_SHORE - people) * B.SHORE_DANGER
	elif where == Goal.INLAND:
		risk = maxi(0, B.SAFE_INLAND - people) * B.INLAND_DANGER
	elif regard < B.HOSTILE_BELOW:
		risk += B.HOSTILE_DANGER
	return risk * (100 + B.USUAL_MORALE - morale) / 100


## What the neighbors make of this many strangers walking into their town.
static func regard_change(people: int) -> int:
	if people < B.RESPECTED.x:
		return 0
	if people <= B.RESPECTED.y:
		return B.REGARD_RESPECT
	return maxi(B.REGARD_CROWD, B.RESPECTED.y - people)


func to_dict() -> Dictionary:
	return {
		"goal": goal, "kind": kind, "by_boat": by_boat, "phase": phase, "members": members.duplicate(), "went": went,
		"ticks": ticks, "route": _numbers(route), "leg": _numbers(leg), "gone": gone, "front": front,
		"stop": stop, "is_stopped": is_stopped, "packed": packed, "eaten": eaten, "owed": owed,
		"turned": turned, "lost": lost.duplicate(), "fish": fish, "regard": regard, "knew": knew,
		"copper": copper, "axes": axes, "offered": [offered.x, offered.y], "is_bargaining": is_bargaining, "is_first": is_first,
		"seed": seed, "bought": bought,
	}


func from_dict(data: Dictionary) -> void:
	goal = int(data["goal"]) as Goal
	kind = int(data["kind"])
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
	is_stopped = data["is_stopped"]
	packed = int(data["packed"])
	eaten = int(data["eaten"])
	owed = int(data["owed"])
	turned = int(data["turned"]) as Turned
	lost.assign(data["lost"])
	fish = int(data["fish"])
	regard = int(data["regard"])
	knew = int(data["knew"])
	copper = int(data["copper"])
	axes = int(data["axes"])
	offered = Vector2i(int(data["offered"][0]), int(data["offered"][1]))
	is_bargaining = data["is_bargaining"]
	is_first = data["is_first"]
	seed = int(data["seed"])
	bought = int(data["bought"])


static func _numbers(cells: Array[Vector2i]) -> Array:
	return cells.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])


static func _cells(numbers: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for entry: Array in numbers:
		cells.append(Vector2i(int(entry[0]), int(entry[1])))
	return cells
