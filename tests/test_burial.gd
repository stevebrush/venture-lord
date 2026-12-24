extends "res://tests/test_colony.gd"
## The dead, and the graveyard. Shares the helpers of the other colony tests, but only
## runs its own.

const Burial := preload("res://scripts/sim/burial.gd")
const Health := preload("res://scripts/sim/health.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")


func _runs(method_name: String) -> bool:
	return method_name.begins_with("test_burial_")


## Someone dies at a spot near the landing place.
func _death_at(sim: Colony, cell: Vector2i) -> Settler:
	var settler: Settler = sim.settlers.back()
	settler.pos = Vector2(cell)
	Health.die(sim, settler, "sickness")
	return settler


func test_burial_the_dead_lie_where_they_fall() -> void:
	var sim := _colony()
	sim.apply_command({"type": "dev_unlock", "on": false})
	check_eq(Construction.waits_for(sim, Defs.GRAVEYARD), Defs.Unlock.DEATH, "a graveyard before anyone has died")
	var spot := sim.map.landing - Vector2i(4, 0)
	var lost := _death_at(sim, spot)
	check_eq(sim.bodies.size(), 1, "bodies")
	check(sim.bodies[0].cell == spot and sim.bodies[0].name == lost.name, "where it lies, and who it is")
	check_eq(Construction.waits_for(sim, Defs.GRAVEYARD), Defs.Unlock.NONE, "a graveyard once someone has died")
	var away: Settler = sim.settlers.back()
	away.site = -1
	Health.die(sim, away, "exploring")
	check_eq(sim.bodies.size(), 1, "a body left by someone who died out exploring")


func test_burial_the_dead_do_harm() -> void:
	var sim := _colony()
	sim.needs_off = false
	var near := sim.settlers[0]
	near.demeanor = B.Demeanor.STEADY
	near.pos = Vector2(sim.map.landing - Vector2i(6, 0))
	var store := _place(sim, sim.map.landing - Vector2i(10, 3))
	sim.apply_command({"type": "dev_finish", "id": store.id})
	store.add(B.Good.FOOD, 20)
	var rate := Food.spoil_rate(sim, store)
	check(not Morale.complaints(sim, near).has(B.Complaint.UNBURIED), "a complaint with nobody dead")
	_death_at(sim, store.rect().get_center() + Vector2i(0, 3))
	check(Morale.complaints(sim, near).has(B.Complaint.UNBURIED), "nobody minds the dead lying there")
	check_eq(Food.spoil_rate(sim, store), rate * B.BODY_SPOILS / 100, "how fast food spoils beside the dead")
	near.pos = Vector2(sim.bodies[0].cell + Vector2i(1, 0))
	near.tainted = 0
	Health.update_health(sim, near)
	check_eq(near.tainted, B.BODY_TAINT, "what being beside them does")
	near.pos = Vector2(sim.bodies[0].cell + Vector2i(int(B.BODY_SEEN) + 3, 0))
	check(not Morale.complaints(sim, near).has(B.Complaint.UNBURIED), "a complaint out of sight of them")
	# Those who bury the dead come to no harm by it.
	var yard := _place(sim, sim.map.landing - Vector2i(14, 8), Defs.GRAVEYARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	_send(sim, yard, [near.id])
	near.pos = Vector2(sim.bodies[0].cell + Vector2i(1, 0))
	near.tainted = 0
	Health.update_health(sim, near)
	check_eq(near.tainted, 0, "what being beside them does to a gravedigger")
	check(not Morale.complaints(sim, near).has(B.Complaint.UNBURIED), "a gravedigger minds the dead lying there")


func test_burial_the_graveyard_crew() -> void:
	var sim := _colony()
	var yard := _place(sim, sim.map.landing - Vector2i(8, 6), Defs.GRAVEYARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	check(sim.apply_command({"type": "dismantle", "id": yard.id}) != "", "a graveyard can be taken down")
	for i in 3:
		_death_at(sim, sim.map.landing - Vector2i(3 + i * 2, -2 + i))
	_staff(sim, yard, 2)
	var saved := ""
	for tick in 8 * B.TICKS_PER_DAY:
		sim.tick()
		if saved == "" and sim.settlers.any(func(each: Settler) -> bool: return each.carrying == B.Good.BODY):
			saved = sim.to_json()
			var loaded := Colony.new()
			loaded.from_dict(JSON.parse_string(saved))
			check(loaded.to_json() == saved, "a body being carried changes on loading")
		if sim.bodies.is_empty():
			break
	check(saved != "", "nobody carried a body")
	check_eq(sim.bodies.size(), 0, "bodies left after eight days")
	check_eq(yard.graves, 3, "graves")
	check_eq(sim.buried, 3, "buried")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.carrying != B.Good.BODY), "someone still has a body")


func test_burial_put_down_when_told_to_stop() -> void:
	var sim := _colony()
	var yard := _place(sim, sim.map.landing - Vector2i(8, 6), Defs.GRAVEYARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	_death_at(sim, sim.map.landing - Vector2i(20, 0))
	_staff(sim, yard, 1)
	var digger := sim.settler_by_id(sim.workers_at(yard.id)[0])
	for tick in 4 * B.TICKS_PER_DAY:
		sim.tick()
		if digger.carrying == B.Good.BODY:
			break
	check_eq(digger.carrying, B.Good.BODY, "they never picked it up")
	for tick in 30:
		sim.tick()
	# Given other work, they put it down there and then, and go for the axe it takes.
	var camp := _place(sim, sim.map.landing - Vector2i(16, 4), Defs.LUMBER_CAMP)
	sim.apply_command({"type": "dev_finish", "id": camp.id})
	var workers: Array[int] = [digger.id]
	_free(sim, workers)
	check_eq(sim.apply_command({"type": "send_workers", "id": camp.id, "workers": workers}), "", "sending them to fell trees")
	check_eq(digger.carrying, B.Good.NONE, "what they carry once told to fell trees")
	for tick in 3 * B.TICKS_PER_DAY:
		sim.tick()
		if digger.tool == B.Good.AXE:
			break
	check_eq(digger.tool, B.Good.AXE, "what they have within three days")
	check(digger.carrying == B.Good.NONE and sim.bodies[0].carrier == -1, "the body is still on their shoulder")
	check(WorldMap.distance(sim.bodies[0].cell, sim.map.landing - Vector2i(20, 0)) > 0.5, "it went back where it was")


func test_burial_the_neighbors_see_the_dead() -> void:
	var sim := _colony()
	sim.neighbors.is_met = true
	var regard := sim.neighbors.regard
	_death_at(sim, sim.map.landing - Vector2i(3, 0))
	sim.apply_command({"type": "dev_visit"})
	for tick in 20 * B.TICKS_PER_DAY:
		sim.tick()
		if sim.neighbors.visit == Neighbors.Visit.HERE:
			break
	check_eq(sim.neighbors.regard, regard - B.BODIES_SEEN, "what they think of the colony")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "saw_dead"), "no word of it")
