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


## People go round it, and the crew go in and out by the gate.
func test_burial_the_graveyard_is_walled() -> void:
	var sim := _colony()
	var yard := _place(sim, sim.map.landing - Vector2i(8, 6), Defs.GRAVEYARD)
	var rect := yard.rect()
	var middle := yard.middle()
	var from := Vector2i(rect.position.x - 2, int(middle.y))
	var to := Vector2i(rect.end.x + 1, int(middle.y))
	check(not Construction.placement_problem(sim, Defs.STOREHOUSE, from).is_empty() or sim.map.is_walkable(from), "nowhere to start from")
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	var inside := func(cell: Vector2i) -> bool: return rect.has_point(cell)
	if sim.map.reachable(from, to):
		check(not sim.map.find_path(from, to).any(inside), "people walk through it")
	for graves in 9:
		yard.graves = graves
		var way := Burial._way_in(sim, from, yard)
		check_eq(way.back(), Burial._grave_for(yard), "where the way in ends")
		var first := way.find_custom(inside)
		check(first > 0 and way[first - 1] == Burial._gate_of(yard) and way.slice(first).all(inside), "grave %d is not got to by the gate: %s" % [graves, way])
		check_eq(Burial._way_out(sim, way.back(), yard).back(), Burial._gate_of(yard), "where the way out ends")
	yard.graves = 0
	var loaded := Colony.new()
	loaded.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(loaded.map.walled, sim.map.walled, "the walls once loaded")


func test_burial_a_full_graveyard() -> void:
	var sim := _colony()
	var yard := _place(sim, sim.map.landing - Vector2i(8, 6), Defs.GRAVEYARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	yard.graves = B.GRAVES_IN_YARD - 1
	_staff(sim, yard, 2)
	check(not Burial.needs_another(sim), "another is wanted while there is room")
	for i in 2:
		_death_at(sim, sim.map.landing - Vector2i(3 + i * 2, -2 + i))
	_run_until(sim, func() -> bool: return Burial.is_full(yard), 6)
	check_eq([Burial.room(yard), sim.bodies.size(), sim.workers_at(yard.id).size()], [0, 1, 0], "room left, bodies left and people still there")
	check(Burial.needs_another(sim), "nothing says that another is wanted")
	check(_staff(sim, yard, 1).contains("no room"), "people can be sent to it")
	_place(sim, sim.map.landing - Vector2i(14, 8), Defs.GRAVEYARD)
	check(not Burial.needs_another(sim), "another is still wanted with one being built")


## A graveyard that has lost its crew asks for people while there is someone to bury, and the idle go to it.
func test_burial_the_crew_is_replaced() -> void:
	var sim := _colony()
	var yard := _place(sim, sim.map.landing + sim.map.inland() * 14, Defs.GRAVEYARD)
	sim.apply_command({"type": "dev_finish", "id": yard.id})
	_staff(sim, yard, 4)
	var crew := sim.workers_at(yard.id).size()
	check(crew > 0 and not Crews.needs_people(sim, yard), "it asks for people with nobody to bury")
	for settler in sim.settlers:
		settler.morale = 10  # Nobody would go.
	var before := sim.news_count
	for id in sim.workers_at(yard.id):
		Health.die(sim, sim.settler_by_id(id), "sickness")
	check(Crews.needs_people(sim, yard), "it doesn't ask for anyone")
	check(sim.news.any(func(item: Dictionary) -> bool: return item["kind"] == "short_handed" and item["left"] == 0) and sim.news_count > before, "nobody says that they are gone")
	for settler in sim.settlers:
		settler.morale = 80
	Crews.fill_places(sim)
	check_eq(sim.workers_at(yard.id).size(), crew, "people there once the idle are willing")
