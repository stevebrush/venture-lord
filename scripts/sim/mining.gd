extends RefCounted
## Digging for gold, as London orders of the first supply ship. What people dig is loaded on
## her as they dig it. It is only "guilded durt", as Smith called it, and London finds that out
## when it is too late. There is nothing to dig for once she is full, or has gone.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Building := preload("res://scripts/sim/building.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Dismantling := preload("res://scripts/sim/dismantling.gd")
const Lading := preload("res://scripts/sim/lading.gd")
const Morale := preload("res://scripts/sim/morale.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")


static func find_work(sim: Colony, settler: Settler, pit: Building) -> bool:
	return Lading.is_loading(sim) and Tasks.start_at(sim, settler, Settler.Task.DIG, pit.id)


## A tick with a spade.
static func dig(sim: Colony, settler: Settler) -> void:
	var pit := sim.building_by_id(settler.to_id)
	if pit == null or not Lading.is_loading(sim):
		settler.clear_task()
		return
	pit.making += 1
	Tasks.end_stint(settler, B.DIG_STINT)
	if pit.making >= B.ORE_TICKS:
		pit.making -= B.ORE_TICKS
		Lading.load_ore(sim)


## About how many loads they dig here in a week.
static func a_week(sim: Colony, pit: Building) -> int:
	var made := 0.0
	for settler in sim.settlers:
		if settler.site == pit.id and not settler.refuses:
			made += Morale.pace(sim, settler) / 100.0
	return roundi(made * 7 * B.TICKS_PER_DAY / B.ORE_TICKS)


## Everyone goes home, and the pits are left to the grass.
static func close(sim: Colony) -> void:
	for pit: Building in sim.buildings.duplicate():
		if pit.kind == Defs.DIGGINGS:
			pit.work = 0
			pit.stock.clear()
			Dismantling.remove_if_clear(sim, pit)
