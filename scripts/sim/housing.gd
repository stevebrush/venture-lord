extends RefCounted
## Who lives in which bunkhouse or house.

const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Settler := preload("res://scripts/sim/settler.gd")


## How many people the finished bunkhouses and houses have beds for.
static func homes(sim: Colony) -> int:
	var total := 0
	for building in sim.buildings:
		if building.done:
			total += int(building.def()["homes"])
	return total


## Fills the houses and bunkhouses, families first, then whoever is unhappiest. People move
## in by themselves and stay, unless they can get off the marsh, or out of a bunkhouse into
## a house. A lodger makes way for a family.
static func house_people(sim: Colony) -> void:
	var room: Dictionary[int, int] = {}
	for building in sim.buildings:
		if building.done and int(building.def()["homes"]) > 0:
			room[building.id] = building.def()["homes"]
	for settler in sim.settlers:
		if room.has(settler.home):
			room[settler.home] -= 1
		else:
			settler.home = 0
	var dry := room.keys().filter(func(id: int) -> bool: return not sim.building_by_id(id).boggy)
	var boggy := room.keys().filter(func(id: int) -> bool: return sim.building_by_id(id).boggy)
	var is_house := func(id: int) -> bool: return sim.building_by_id(id).kind == Defs.HOUSE
	var houses := (dry + boggy).filter(is_house)
	_house_families(sim, houses, room)
	var without := _unhappiest(sim, func(each: Settler) -> bool: return each.home == 0)
	var bunkhouses := (dry + boggy).filter(func(id: int) -> bool: return not is_house.call(id))
	for id: int in houses + bunkhouses:
		while room[id] > 0 and not without.is_empty():
			_move_in(sim, without.pop_front(), id)
			room[id] -= 1
	var in_bunks := _unhappiest(sim, func(each: Settler) -> bool: return bunkhouses.has(each.home))
	for id: int in dry.filter(is_house):
		while room[id] > 0 and not in_bunks.is_empty():
			var settler: Settler = in_bunks.pop_front()
			room[settler.home] += 1
			_move_in(sim, settler, id)
			room[id] -= 1
	for id: int in dry:
		for settler in sim.settlers:
			if room[id] > 0 and boggy.has(settler.home) and not houses.has(settler.home):
				room[settler.home] += 1
				_move_in(sim, settler, id)
				room[id] -= 1


## Gives each couple room in a house, the one with the fewest of them first.
static func _house_families(sim: Colony, houses: Array, room: Dictionary[int, int]) -> void:
	if houses.is_empty():
		return
	var couples: Dictionary[int, int] = {}
	for id: int in houses:
		couples[id] = 0
	var waiting: Array[Settler] = []
	for wife in sim.settlers:
		if not wife.is_woman or sim.settler_by_id(wife.spouse) == null:
			continue
		if couples.has(wife.home) and sim.settler_by_id(wife.spouse).home == wife.home:
			couples[wife.home] += 1
		else:
			waiting.append(wife)
	for wife in waiting:
		var best: int = houses[0]
		for id: int in houses:
			if couples[id] < couples[best]:
				best = id
		if (couples[best] + 1) * 2 > int(Defs.DEFS[Defs.HOUSE]["homes"]):
			return
		for each: Settler in [wife, sim.settler_by_id(wife.spouse)]:
			if each.home == best:
				continue
			if room[best] == 0:
				if not _turn_out_lodger(sim, best):
					break
				room[best] += 1
			if room.has(each.home):
				room[each.home] += 1
			_move_in(sim, each, best)
			room[best] -= 1
		couples[best] += 1


## The last to have come of those who live there without a family.
static func _turn_out_lodger(sim: Colony, id: int) -> bool:
	for i in range(sim.settlers.size() - 1, -1, -1):
		var settler := sim.settlers[i]
		if settler.home == id and sim.settler_by_id(settler.spouse) == null:
			settler.home = 0
			return true
	return false


static func _unhappiest(sim: Colony, wanted: Callable) -> Array[Settler]:
	var found: Array[Settler] = []
	found.assign(sim.settlers.filter(wanted))
	found.sort_custom(func(a: Settler, b: Settler) -> bool:
		return a.morale < b.morale or (a.morale == b.morale and a.id < b.id)
	)
	return found


static func _move_in(sim: Colony, settler: Settler, id: int) -> void:
	settler.home = id
	settler.moved_in = sim.day()


## How many people have a roof over them.
static func housed(sim: Colony) -> int:
	var count := 0
	for settler in sim.settlers:
		count += int(settler.home != 0)
	return count
