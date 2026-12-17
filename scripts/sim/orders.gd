extends RefCounted
## What the Council in London has told the governor to see to, and whether it is
## done. Nothing hangs on them until there is a ship to carry word home.

enum Order { STOREHOUSE, COUNTRY, FISHERY, HOUSES }

const Building := preload("res://scripts/sim/building.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")


static func is_met(sim: Colony, order: Order) -> bool:
	match order:
		Order.STOREHOUSE:
			return _has(sim, Defs.STOREHOUSE)
		Order.COUNTRY:
			return sim.has_been(Expedition.Goal.TOWN)
		Order.FISHERY:
			return _has(sim, Defs.FISHING_STAGE)
		Order.HOUSES:
			return not sim.settlers.is_empty() and sim.housed() >= sim.settlers.size() + sim.away_count()
	return false


static func _has(sim: Colony, kind: String) -> bool:
	return sim.buildings.any(func(each: Building) -> bool: return each.kind == kind and each.done)
