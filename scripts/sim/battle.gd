extends RefCounted
## One fight, from the alarm until the last of them has gone. What happens in it is worked out
## in fighting.gd, and drawn by battle_view.gd.

## The great attack, on the stores, on the fields, a few arrows from the grass, and at their town.
enum Kind { ATTACK, STORES, FIELDS, SNIPE, TOWN }
## When they come, it is always SHUT: the gates are shut, and people keep behind them, or among the houses if no
## wall is in the way. Nobody is asked. At their town the governor says STORM or LEAVE, and it is WAITING until then.
enum Order { WAITING, SHUT, STORM, LEAVE }
enum Does { COMES, SHOOTS, LOOTS, FLEES, DOWN, GONE, CLIMBS, TORCHES }
## How they mean to get at the people behind a wall: round the end of it or in where there is none, over it, through a
## gate that they force, over it under fire, as there are so many of them, or not at all.
enum Way { ROUND, CLIMB, FORCE, RUSH, NONE }
enum Weapon { NONE, MUSKET, HALBERD }
enum Shot { ARROW, MUSKET, CANNON, BLOW }

const MOST_SHOTS := 80
const NOWHERE := Vector2i(-1, -1)


## One of theirs.
class Foe:
	var id := 0
	var pos := Vector2.ZERO
	var path: Array[Vector2i] = []
	var does := Does.COMES
	var at := -1  ## The id of whoever he is shooting at.
	var load := 0  ## Ticks until he can shoot again, or for a looter, until he has what he came for.
	var shots := 0
	var barrels := 0
	var over := NOWHERE  ## The post of a wall that he means to get over, and where to: see Approach.Lay.between().
	var onto := NOWHERE
	var is_dead := false
	var is_in := false  ## He has got over a wall, or through a gate.


## One of ours. Where they are is in their Settler.
class Man:
	var id := 0
	var path: Array[Vector2i] = []
	var weapon := Weapon.NONE
	var load := 0
	var post := Vector2i.ZERO
	var at := -1
	var is_hurt := false
	var is_out := false  ## Shut out, when the gates closed.
	var fired := -1000  ## The tick of it.
	var bulwark := NOWHERE  ## The cell of the one he keeps to.
	var hides := 0  ## The building he is hiding in, or on his way to.


var kind := Kind.ATTACK
var order := Order.WAITING
var tick := 0
var size := 0  ## How many of them came.
var place := Vector2i.ZERO  ## The middle of what they have come to.
var from := Vector2i.ZERO  ## Where they come out of the woods.
var target := 0  ## The building they mean to rob, or 0.
var shut_by := 0  ## When the gates are shut, whoever is still outside.
var gates_shut := false  ## All of those that raiders could walk up to.
var shut: Array[Vector2i] = []  ## Which gates are shut,
var broken: Array[Vector2i] = []  ## and which have been broken in.
var way := Way.ROUND
var into := NOWHERE  ## The part of a wall they go for,
var into_out := NOWHERE  ## with where they stand before it,
var into_in := NOWHERE  ## and where they come down.
var by_water := false  ## They came in canoes, as a wall kept them from coming any other way.
var is_creeping := false  ## They are still on their way to someone, and nobody has seen them. See Fighting.creep_up().
var goes_on := false  ## Everything else goes on meanwhile. See War.stops_the_clock().
var burns := 0  ## How many more buildings they mean to set alight,
var wall_burns := 0  ## and how many more bulwarks.
var bulwarks := 0  ## Those that they have burned.
var torch := 0  ## The one that some of them are making for, or 0.
var lit: Array[int] = []  ## Those that are burning.
var broke_in := 0  ## Gates they have forced.
var doors: Dictionary[int, int] = {}  ## Buildings that they are breaking into, by id, and for how many ticks so far.
var sacked := 0  ## Those that they have broken into.
var got_over := 0  ## How many times one of them has got over a wall.
var is_revenge := false  ## They are friends of neighbors who were driven out. See town.gd.
var burns_town := false  ## The party has come to burn the town, and not only for corn.
var is_over := false  ## Whether they have broken, or had enough.
var men_broke := false
var guns := 0  ## Shots from the ship.
var down := 0  ## Of theirs.
var foe_dead := 0
var dead: Array[String] = []  ## Of ours, by name.
var hurt := 0
var barrels := 0  ## That they have carried off.
var trampled := 0  ## Percent of a field.
var crops := 0  ## Fires that they have lit in the fields of farms.
var on_water := false  ## They were waiting for people carrying water. See ambush.gd.
var foes: Array[Foe] = []
var men: Array[Man] = []

## What the view has to show, and how many there have ever been. Not saved.
var shots: Array[Dictionary] = []
var shot_count := 0
var near_houses: Dictionary[Vector2i, bool] = {}  ## Cells with a wall to stand behind. Not saved.
var hides: Array[Vector2i] = []  ## Where they can get out of sight. Not saved.


func shoot(what: Shot, start: Vector2, end: Vector2, did_hit: bool) -> void:
	shots.append({"what": what, "from": start, "to": end, "hit": did_hit})
	shot_count += 1
	if shots.size() > MOST_SHOTS:
		shots.pop_front()


func man(id: int) -> Man:
	for each in men:
		if each.id == id:
			return each
	return null


## Whether it goes on while everything else does.
func is_small() -> bool:
	return kind == Kind.SNIPE or goes_on


## Whether every one of them presses on and shoots, as at the great attack, and not only as many
## as it takes to rob the place.
func is_all_out() -> bool:
	return kind == Kind.ATTACK


func to_dict() -> Dictionary:
	return {
		"kind": kind, "order": order, "tick": tick, "size": size, "place": [place.x, place.y], "from": [from.x, from.y],
		"target": target, "gates_shut": gates_shut, "is_over": is_over, "men_broke": men_broke, "guns": guns, "down": down,
		"foe_dead": foe_dead, "dead": dead.duplicate(), "hurt": hurt, "barrels": barrels, "trampled": trampled, "crops": crops,
		"on_water": on_water, "is_revenge": is_revenge, "burns_town": burns_town, "shut_by": shut_by, "shut": _pairs(shut), "broken": _pairs(broken), "got_over": got_over,
		"way": way, "ways": _pairs([into, into_out, into_in]), "by_water": by_water, "burns": burns, "goes_on": goes_on, "is_creeping": is_creeping, "wall_burns": wall_burns, "bulwarks": bulwarks, "broke_in": broke_in, "torch": torch, "sacked": sacked, "doors": doors.keys().map(func(id: int) -> Array: return [id, doors[id]]), "lit": lit.duplicate(),
		"foes": foes.map(func(each: Foe) -> Array: return [
			each.id, each.pos.x, each.pos.y, _pairs(each.path), each.does, each.at, each.load, each.shots, each.barrels, int(each.is_dead),
			each.over.x, each.over.y, each.onto.x, each.onto.y, int(each.is_in),
		]),
		"men": men.map(func(each: Man) -> Array: return [
			each.id, _pairs(each.path), each.weapon, each.load, each.post.x, each.post.y, each.at, int(each.is_hurt), int(each.is_out), each.fired, each.bulwark.x, each.bulwark.y, each.hides,
		]),
	}


func from_dict(data: Dictionary) -> void:
	kind = int(data["kind"]) as Kind
	order = int(data["order"]) as Order
	for key: String in ["tick", "size", "target", "guns", "down", "foe_dead", "hurt", "barrels", "trampled", "shut_by", "got_over", "way", "burns", "wall_burns", "bulwarks", "torch", "broke_in", "sacked"]:
		set(key, int(data[key]))
	for key: String in ["gates_shut", "is_over", "men_broke", "on_water", "is_revenge", "burns_town", "by_water", "goes_on", "is_creeping"]:
		set(key, data[key])
	crops = int(data.get("crops", 0))
	place = Vector2i(int(data["place"][0]), int(data["place"][1]))
	from = Vector2i(int(data["from"][0]), int(data["from"][1]))
	shut = _cells(data["shut"])
	broken = _cells(data.get("broken", []))
	var ways := _cells(data["ways"])
	into = ways[0]
	into_out = ways[1]
	into_in = ways[2]
	lit.clear()
	for id in data["lit"]:
		lit.append(int(id))
	doors.clear()
	for entry: Array in data["doors"]:
		doors[int(entry[0])] = int(entry[1])
	dead.assign(data["dead"])
	foes.clear()
	for entry: Array in data["foes"]:
		var foe := Foe.new()
		foe.id = int(entry[0])
		foe.pos = Vector2(entry[1], entry[2])
		foe.path = _cells(entry[3])
		foe.does = int(entry[4]) as Does
		foe.at = int(entry[5])
		foe.load = int(entry[6])
		foe.shots = int(entry[7])
		foe.barrels = int(entry[8])
		foe.is_dead = int(entry[9]) == 1
		foe.over = Vector2i(int(entry[10]), int(entry[11]))
		foe.onto = Vector2i(int(entry[12]), int(entry[13]))
		foe.is_in = int(entry[14]) == 1
		foes.append(foe)
	men.clear()
	for entry: Array in data["men"]:
		var each := Man.new()
		each.id = int(entry[0])
		each.path = _cells(entry[1])
		each.weapon = int(entry[2]) as Weapon
		each.load = int(entry[3])
		each.post = Vector2i(int(entry[4]), int(entry[5]))
		each.at = int(entry[6])
		each.is_hurt = int(entry[7]) == 1
		each.is_out = int(entry[8]) == 1
		each.fired = int(entry[9])
		each.bulwark = Vector2i(int(entry[10]), int(entry[11]))
		each.hides = int(entry[12]) if entry.size() > 12 else 0
		men.append(each)


static func _pairs(cells: Array[Vector2i]) -> Array:
	return cells.map(func(cell: Vector2i) -> Array: return [cell.x, cell.y])


static func _cells(list: Array) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for entry: Array in list:
		cells.append(Vector2i(int(entry[0]), int(entry[1])))
	return cells
