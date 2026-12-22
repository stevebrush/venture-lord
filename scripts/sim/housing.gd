extends RefCounted
## Who lives in which bunkhouse. The people of an outpost sleep there.

const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Outposts := preload("res://scripts/sim/outposts.gd")
const Settler := preload("res://scripts/sim/settler.gd")


## How many people the finished bunkhouses can house.
static func homes(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		if building.done:
			total += int(building.def()["homes"])
	return total


## Fills the bunkhouses, the healthiest first, with whoever is unhappiest. People move
## in by themselves and stay, unless they can get off the marsh.
static func house_people(sim: Colony) -> void:
	var room: Dictionary[int, int] = {}
	for building in sim.buildings:
		if building.done and int(building.def()["homes"]) > 0 and building.kind != Defs.OUTPOST:
			room[building.id] = building.def()["homes"]
	var without: Array[Settler] = []
	for settler in sim.settlers:
		var post := Outposts.of(sim, settler)
		if post != null and post.done:
			if settler.home != post.id:
				_move_in(sim, settler, post.id)
		elif room.has(settler.home):
			room[settler.home] -= 1
		else:
			settler.home = 0
			without.append(settler)
	without.sort_custom(func(a: Settler, b: Settler) -> bool:
		return a.morale < b.morale or (a.morale == b.morale and a.id < b.id)
	)
	var dry := room.keys().filter(func(id: int) -> bool: return not sim.building_by_id(id).boggy)
	var boggy := room.keys().filter(func(id: int) -> bool: return sim.building_by_id(id).boggy)
	for id: int in dry + boggy:
		while room[id] > 0 and not without.is_empty():
			_move_in(sim, without.pop_front(), id)
			room[id] -= 1
	for id: int in dry:
		for settler in sim.settlers:
			if room[id] > 0 and boggy.has(settler.home):
				_move_in(sim, settler, id)
				room[id] -= 1


static func _move_in(sim: Colony, settler: Settler, id: int) -> void:
	settler.home = id
	settler.moved_in = sim.day()


## How many people have a roof over them.
static func housed(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.home != 0)
	return count
