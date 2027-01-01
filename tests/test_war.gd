extends "res://tests/test_case.gd"
## Fighting: the switch for it, the first attack as it was in 1607, the palisade and the guard,
## and marching on the neighbors' town.

const Outposts := preload("res://scripts/sim/outposts.gd")
const Repairs := preload("res://scripts/sim/repairs.gd")
const Training := preload("res://scripts/sim/training.gd")
const Approach := preload("res://scripts/sim/approach.gd")
const B := preload("res://scripts/sim/balance.gd")
const Battle := preload("res://scripts/sim/battle.gd")
const Building := preload("res://scripts/sim/building.gd")
const Calendar := preload("res://scripts/sim/calendar.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Construction := preload("res://scripts/sim/construction.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Expedition := preload("res://scripts/sim/expedition.gd")
const Exploring := preload("res://scripts/sim/exploring.gd")
const Fighting := preload("res://scripts/sim/fighting.gd")
const Health := preload("res://scripts/sim/health.gd")
const Housing := preload("res://scripts/sim/housing.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const WarWords := preload("res://scripts/view/war_words.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const PalisadeView := preload("res://scripts/view/map/palisade_view.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rings := preload("res://tools/rings.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Ship := preload("res://scripts/sim/ship.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
const WallTool := preload("res://scripts/view/wall_tool.gd")
const War := preload("res://scripts/sim/war.gd")
const WarState := preload("res://scripts/sim/war_state.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const LONGEST := 4000  ## Ticks, for any fight.


func _jamestown(seed_value := 1, fighting := true) -> Colony:
	var sim := Colony.new()
	var place := Place.jamestown()
	place.fighting = fighting
	sim.setup(seed_value, place)
	return sim


## A quiet colony, after the first war is over.
func _at_peace(seed_value := 1) -> Colony:
	var sim := _jamestown(seed_value)
	sim.needs_off = true
	sim.neighbors.is_met = true
	sim.neighbors.visits = 2
	sim.neighbors.ticks_left = 90 * B.TICKS_PER_DAY
	sim.war.quarrel = 0
	sim.war.attacks = 1
	sim.war.is_truce = true
	sim.apply_command({"type": "dev_reveal"})
	sim.apply_command({"type": "dev_boat"})
	sim.buildings[0].add(B.Good.TIMBER, 300)
	return sim


func _some(sim: Colony, count: int) -> Array[int]:
	return sim.workers_at(0).slice(0, count)


## Men at every bulwark, so many at each, there already.
func _man(sim: Colony, each := 2) -> void:
	for bulwark in Militia.bulwarks(sim):
		var ids: Array[int] = []
		for settler in Militia.fighters(sim):
			if settler.site == 0 and ids.size() < each:
				ids.append(settler.id)
		check_eq(sim.apply_command({"type": "send_workers", "id": bulwark.id, "workers": ids}), "", "sending men to a bulwark")
		for id in ids:
			sim.settler_by_id(id).pos = Vector2(Militia.place_at(sim, bulwark.cell))


func _wall(sim: Colony) -> Building:
	var made := Rings.round_the_camp(sim)
	check(made != null, "somewhere for a palisade")
	check_eq(_raise(sim, made), "", "starting it")
	return Palisade.standing(sim)[0]


func _raise(sim: Colony, made: Building, count := 20) -> String:
	return sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": _some(sim, count)})


## A wall round the camp, up at once, with so many men at each bulwark.
func _fort(sim: Colony, men := 2, size := 20) -> Building:
	var made := _put_up(sim, Rings.round_the_camp(sim, size))
	if men > 0:
		_man(sim, men)
	return made


## A wall like this, up at once.
func _put_up(sim: Colony, made: Building) -> Building:
	Rings.clear(sim, made)
	check_eq(Palisade.problem(sim, made), "", "a wall can go there")
	check_eq(_raise(sim, made), "", "and is begun")
	sim.apply_command({"type": "dev_finish", "id": 0})
	return Palisade.standing(sim)[-1]


func _fight_out(sim: Colony) -> void:
	for i in LONGEST:
		if sim.war.battle == null:
			return
		sim.tick()
	check(false, "the fight never ended")


func _last(sim: Colony) -> Dictionary:
	var said := sim.war.notices.filter(func(given: Dictionary) -> bool: return given["kind"] != WarState.Notice.TOWER)
	return said.back()


func test_there_is_none_unless_it_is_turned_on() -> void:
	var sim := _jamestown(1, false)
	sim.unlock_all = true
	for kind in Defs.FOR_WAR:
		check(Construction.waits_for(sim, kind) != Defs.Unlock.NONE, "%s can be built" % kind)
	for i in 40 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.war.notices.is_empty() and sim.war.attacks == 0 and sim.war.battle == null, "nothing happens")
	check_eq(sim.apply_command({"type": "alarm", "on": true}), "Unknown command.", "orders to do with it")
	var data: Dictionary = JSON.parse_string(sim.to_json())
	data.erase("war")
	var old := Colony.new()
	old.from_dict(data)
	check(not old.war.is_on, "a game saved before there was any")


## As in 1607: a visit that ends badly in the middle of May, two hundred men about the 26th, some
## arrows after that. It goes on until somebody is sent to ask for peace.
func test_the_first_war() -> void:
	var sim := _jamestown()
	var days := {}
	for i in 70 * B.TICKS_PER_DAY:
		var before := sim.war.notices.size()
		sim.tick()
		if sim.war.battle != null and sim.war.battle.kind == Battle.Kind.ATTACK and not days.has("attack"):
			days["attack"] = sim.day()
			check_eq(sim.war.battle.size, W.FIRST_SIZE, "how many came")
			check(sim.ship.at != 0, "the ship is still there")
		if sim.war.notices.size() > before:
			days[_last(sim)["kind"]] = sim.day()
	check(days.get(WarState.Notice.QUARREL, 0) in range(4, 10), "when it begins: %s" % days)
	check(days.get("attack", 0) in range(12, 20), "when they attack: %s" % days)
	check(days.get(WarState.Notice.TALKS, 0) >= days.get("attack", 0), "when somebody thinks of peace: %s" % days)
	check(War.is_at_war(sim) and not sim.war.is_truce, "it is over by itself")
	check(sim.war.snipes == 0, "they stop shooting")


func test_everything_waits_for_a_fight() -> void:
	var sim := _at_peace()
	check_eq(sim.apply_command({"type": "dev_raid", "size": 30}), "", "a raid")
	var now := sim.tick_count
	check(Fighting.choices(sim).is_empty() and sim.war.battle.order == Battle.Order.SHUT, "somebody is asked what to do")
	check(sim.apply_command({"type": "alarm", "order": Battle.Order.STORM}) != "", "there is something to choose")
	_fight_out(sim)
	check_eq(sim.tick_count, now, "the time")
	check_eq(_last(sim)["kind"], WarState.Notice.RESULT, "the player is told")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.task not in [Settler.Task.FIGHT, Settler.Task.SHELTER]), "they go back to work")
	sim.tick()
	check_eq(sim.tick_count, now + 1, "time goes on")


func test_a_fight_can_be_saved() -> void:
	var sim := _at_peace(3)
	_fort(sim)
	sim.apply_command({"type": "dev_raid", "size": 200})
	for i in 250:
		sim.tick()
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(again.to_json(), sim.to_json(), "what was saved")
	for i in 120:
		sim.tick()
		again.tick()
	check_eq(again.war.battle.down, sim.war.battle.down, "how it goes on")
	check_eq(again.to_json(), sim.to_json(), "all of it")


## All two hundred press on and shoot, from every side that has no water in the way, until the
## ship's guns break them. Then they scatter.
func test_the_great_attack() -> void:
	var sim := _jamestown()
	sim.apply_command({"type": "dev_raid", "size": 200})
	var fight := sim.war.battle
	var most := 0
	var crowd := 0
	while not fight.is_over and sim.war.battle != null:
		sim.tick()
		if fight.tick % 60 == 0:
			most = maxi(most, fight.foes.filter(func(foe: Battle.Foe) -> bool: return foe.does == Battle.Does.SHOOTS).size())
	check(most >= 100, "%d of them shoot at once" % most)
	check(fight.guns > 0 and fight.hurt >= 4, "only the ship's guns end it: %d shots, %d hurt" % [fight.guns, fight.hurt])
	var ends: Dictionary[Vector2i, int] = {}
	for foe in fight.foes:
		if foe.does == Battle.Does.FLEES and not foe.path.is_empty():
			ends[foe.path[-1]] = ends.get(foe.path[-1], 0) + 1
			crowd = maxi(crowd, ends[foe.path[-1]])
	check(ends.size() >= 30 and crowd <= 20, "they run to %d places, %d at most to one" % [ends.size(), crowd])
	_fight_out(sim)


## A wall round the camp that stops the way over the neck too, so that they can walk to nothing on the island.
func test_what_a_wall_is_in_the_way_of() -> void:
	var sim := _at_peace()
	for line: Array in [[Vector2i(62, 109), Vector2i(71, 93), Vector2i(88, 109)], [Vector2i(64, 109), Vector2i(71, 93), Vector2i(84, 94), Vector2i(84, 109)]]:
		var corners: Array[Vector2i] = []
		corners.assign(line)
		var made := Palisade.plan(sim, corners, [] as Array[Vector2i], corners)
		var land := Approach.lay_with(sim, made)
		var far := Vector2i(98, 104)
		check(land.is_behind(sim.map.start) and land.is_behind(far) and land.part_at(far) != land.part_at(sim.map.start), "it stands before the camp and the rest of the island")
		check(not land.between(land.beyond, land.part_at(sim.map.start)).is_empty(), "they would come up against it")
		check(Approach.with_wall(sim, made)["walk"].is_empty(), "there is nothing left that they can walk to")


func test_a_palisade() -> void:
	var sim := _at_peace()
	check(Palisade.problem(sim, Palisade.plan(sim, [sim.map.start] as Array[Vector2i])) != "", "a single corner")
	var made := _wall(sim)
	check_eq(int(made.def()["timber"]), ceili((made.posts.size() + made.gates.size() * 4 + made.bulwarks.size() * 12) / 2.0), "what it costs")
	check(made.gates.size() > 0 and made.bulwarks.size() >= 3, "its gates and bulwarks")
	var middle := Fighting.middle(sim)
	check(not Approach.is_walled(sim), "it is no use until it is up")
	check(sim.map.is_walkable(made.posts[0]), "nobody is in the way until it is up")
	var half := false
	for i in 30 * B.TICKS_PER_DAY:
		sim.tick()
		if not half and made.up.size() > 20:
			half = true
			var kept := Colony.new()
			kept.from_dict(JSON.parse_string(sim.to_json()))
			check_eq(kept.to_json(), sim.to_json(), "it is saved half built")
			check(not sim.map.is_walkable(made.up.keys()[0]), "what is up stands in the way at once")
		if made.done:
			break
	check(half and made.done, "they build it: %d of %d" % [made.up.size(), Palisade.cells(made).size()])
	check_eq(Militia.bulwarks(sim).size(), made.bulwarks.size(), "with its bulwarks")
	check(sim.workers_at(made.id).is_empty() and made.delivered == 0, "the builders are free, with nothing left over")
	check(made.posts.all(func(cell: Vector2i) -> bool: return not sim.map.is_walkable(cell)), "it stands in the way")
	check(Approach.is_walled(sim), "raiders can't walk in")
	var beside: Array = Approach.lay(sim).beside[made.gates[0]].values()
	check(sim.map.reachable(beside[0], beside[1]), "the gates stand open")
	Palisade.shut(sim, made.gates, true)
	check(not sim.map.is_walkable(made.gates[0]), "until they are shut")
	check(not sim.map.reachable(beside[0], beside[1]), "and then nobody gets in")
	Palisade.shut(sim, made.gates, false)
	check(Construction.placement_problem(sim, Defs.WELL, made.posts[1]) != "", "building on the wall")
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(Palisade.standing(again)[0].up, made.up, "it is saved")
	check_eq(Approach.lay(again).parts, Approach.lay(sim).parts, "and what it is in the way of")
	check(sim.apply_command({"type": "dismantle", "id": Militia.bulwarks(sim)[0].id}) != "", "a bulwark can't be taken down by itself")
	var lumber := Construction.lumber_to_spare(sim)
	var back := Palisade.lumber_back(made)
	var posts := made.posts.duplicate()
	check_eq(sim.apply_command({"type": "dismantle", "id": made.id}), "", "taking it down")
	sim.apply_command({"type": "send_workers", "id": made.id, "workers": _some(sim, 20)})
	for i in 20 * B.TICKS_PER_DAY:
		if Palisade.standing(sim).is_empty():
			break
		sim.tick()
	check(Palisade.standing(sim).is_empty() and Militia.bulwarks(sim).is_empty(), "it is gone, bulwarks and all")
	check(posts.all(func(cell: Vector2i) -> bool: return sim.map.is_walkable(cell)), "and out of the way")
	check(absi(Construction.lumber_to_spare(sim) - lumber - back) <= 1, "with half its lumber: %d and %d make %d" % [lumber, back, Construction.lumber_to_spare(sim)])
	check(sim.map.is_walkable(middle) and not Approach.is_walled(sim), "and the camp is as it was")


## It can be begun with nothing, and goes up as lumber comes in, but never takes what is set
## aside for something else.
func test_paying_as_they_go() -> void:
	var sim := _at_peace()
	sim.buildings[0].add(B.Good.TIMBER, -sim.buildings[0].amount(B.Good.TIMBER))
	var made := _wall(sim)
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	check(made.up.is_empty() and Palisade.lacks_lumber(sim, made), "they wait for lumber")
	sim.buildings[0].add(B.Good.TIMBER, 10)
	for i in 8 * B.TICKS_PER_DAY:
		sim.tick()
	var used := 0  # A bulwark takes more than a stretch of wall.
	for cell in made.up:
		used += W.HALF_LOADS[Palisade.part_at(made, cell)]
	check(used > 20 - W.HALF_LOADS[Palisade.Part.BULWARK] and used <= 20 and not made.done, "they put up what 10 lumber makes: %d half loads, in %d places" % [used, made.up.size()])
	var before := made.up.size()
	sim.buildings[0].add(B.Good.TIMBER, 60)
	for i in 6 * B.TICKS_PER_DAY:
		sim.tick()
	check(made.up.size() > before, "and it goes on")


func test_where_it_can_go() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var line: Array[Vector2i] = [at + Vector2i(-8, 0), at + Vector2i(8, 0)]
	Rings.clear(sim, Palisade.plan(sim, line))
	check_eq(Palisade.problem(sim, Palisade.plan(sim, line)), "", "a wall across open ground, with two ends")
	var tree: Vector2i = sim.map.trees.keys()[0]
	sim.map.trees[at] = sim.map.trees[tree]
	var made := Palisade.plan(sim, line)
	check(Palisade.problem(sim, made) == "" and Palisade.in_trees(sim, made) == [at], "a tree in the way stops nobody planning it")
	sim.map.fell_tree(at)
	check(Palisade.problem(sim, Palisade.plan(sim, [at, at + Vector2i(8, 0), at + Vector2i(4, 5), at + Vector2i(4, -5)] as Array[Vector2i])) != "", "through itself")
	var ring := Rings.corners(Rect2i(at - Vector2i(6, 6), Vector2i(13, 13)))
	Rings.clear(sim, Palisade.plan(sim, ring))
	check_eq(Palisade.problem(sim, Palisade.plan(sim, ring)), Palisade.NEEDS_GATE, "right round, with no gate")
	check_eq(Palisade.problem(sim, Rings.with_gates(sim, ring)), "", "and with one")


## Trees in the way are cut down as soon as it is begun, and give no lumber.
func test_through_trees() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var line: Array[Vector2i] = [at + Vector2i(-8, 0), at + Vector2i(8, 0)]
	Rings.clear(sim, Palisade.plan(sim, line))
	var kind: int = sim.map.trees.values()[0]
	for cell: Vector2i in [at, at + Vector2i(1, 0), at + Vector2i(0, 1)]:
		sim.map.trees[cell] = kind
	var made := Palisade.plan(sim, line)
	check_eq(Palisade.in_trees(sim, made).size(), 2, "trees in the way")
	check(sim.map.trees.has(at), "planning it cuts nothing down")
	var lumber: int = sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER)
	check_eq(sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "bulwarks": made.bulwarks, "workers": _some(sim, 10)}), "", "it is begun")
	check(not sim.map.trees.has(at) and sim.map.trees.has(at + Vector2i(0, 1)), "only those in the way are gone")
	check_eq(sim.total_stored(B.Good.TIMBER) + sim.total_on_ground(B.Good.TIMBER), lumber, "lumber, as theirs is lost")


## Where a wall runs along the water nobody has anywhere to climb from.
func test_nobody_climbs_out_of_the_water() -> void:
	var sim := _jamestown()
	sim.apply_command({"type": "dev_reveal"})
	var at := _open_ground(sim, 11)
	var line: Array[Vector2i] = [at + Vector2i(-6, 0), at + Vector2i(6, 0)]
	var made := Palisade.plan(sim, line)
	check(Palisade.beyond_reach(sim, made, Approach.lay_with(sim, made)).is_empty(), "with ground on both sides it can be climbed anywhere")
	for cell in WorldMap.cells_in(Rect2i(at + Vector2i(-9, 1), Vector2i(19, 3))):
		sim.map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.DEEP
	var safe := Palisade.beyond_reach(sim, made, Approach.lay_with(sim, made))
	check(Palisade.pieces(line).all(func(piece: Palisade.Piece) -> bool: return safe.has(piece.cell)), "and with water on one, nowhere: %d" % safe.size())


## Gates keep clear of the corners, where bulwarks go, and one that leads nowhere isn't enough. Along the
## creek at Jamestown, half of the wall has only a strip of bank before it.
func test_where_gates_go() -> void:
	var sim := _jamestown()
	sim.apply_command({"type": "dev_reveal"})
	var line: Array[Vector2i] = [Vector2i(60, 108), Vector2i(74, 92)]
	var made := Palisade.plan(sim, line)
	Rings.clear(sim, made)
	check_eq(Palisade.problem(sim, made), Palisade.NEEDS_GATE, "it shuts off the only way to the mainland")
	var none: Array[Vector2i] = []
	var pieces := Palisade.pieces(line)
	for i in pieces.size():
		if mini(i, pieces.size() - 1 - i) < W.GATE_CLEAR:
			check(not Palisade.takes_gate(sim, made, pieces[i].cell), "no gate %d cells from the end" % mini(i, pieces.size() - 1 - i))
	var useless := none.duplicate()
	for piece in pieces:
		if Palisade.takes_gate(sim, made, piece.cell) and Palisade.problem(sim, Palisade.plan(sim, line, [piece.cell] as Array[Vector2i])) != "":
			useless.append(piece.cell)
	check(not useless.is_empty(), "some places lead only to the bank")
	var tool := WallTool.new()
	tool.corners = line
	tool.work_out(sim)
	check(tool.turn_gate(sim, useless[-1]) != "", "it says why the gate isn't where they clicked")
	check(tool.gates.size() == 1 and tool.problem == "", "it is where people can get through: %s %s" % [tool.gates, tool.problem])


## The ledge and the men on it are on one side all along, whatever bends the wall has.
func test_one_side_is_out() -> void:
	var sim := _jamestown()
	sim.apply_command({"type": "dev_reveal"})
	for line: Array in [[Vector2i(64, 109), Vector2i(68, 102), Vector2i(72, 92)], [Vector2i(72, 92), Vector2i(68, 102), Vector2i(64, 109)], [Vector2i(62, 109), Vector2i(67, 100), Vector2i(72, 93)]]:
		var corners: Array[Vector2i] = []
		corners.assign(line)
		var made := Palisade.plan(sim, corners)
		var outs := PalisadeView.ways_out(sim, made, Approach.lay_with(sim, made))
		check(Palisade.pieces(corners).all(func(piece: Palisade.Piece) -> bool: return outs[piece.cell].x < 0.0), "out is toward the creek: %s" % [line])


## Whoever had set out for somewhere inside when the gate shut stops at it.
func test_nobody_walks_through_a_gate() -> void:
	for seed_value in [1, 2, 3]:
		var sim := _jamestown(seed_value)
		sim.apply_command({"type": "dev_reveal"})
		sim.needs_off = true
		sim.war.quarrel = 0
		var line: Array[Vector2i] = [Vector2i(64, 109), Vector2i(68, 102), Vector2i(72, 92)]
		var made := Palisade.plan(sim, line, [Palisade.gate_near(sim, Palisade.plan(sim, line), Vector2i(66, 105), 6.0)] as Array[Vector2i], [line[0], line[2]] as Array[Vector2i])
		_put_up(sim, made)
		var wall := Palisade.standing(sim)[0]
		sim.apply_command({"type": "send_workers", "id": Militia.bulwarks(sim)[0].id, "workers": _some(sim, 6)})
		for i in 200:
			sim.tick()
		sim.apply_command({"type": "dev_raid", "size": 30})
		var fight := sim.war.battle
		var through := 0
		while sim.war.battle != null:
			sim.tick()
			for foe in fight.foes:
				if Palisade.is_up(wall, Vector2i(foe.pos.round()), Palisade.Part.GATE) and not foe.is_in and fight.broke_in == 0 and foe.does not in [Battle.Does.FLEES, Battle.Does.GONE, Battle.Does.DOWN]:
					through += 1
		check_eq(through, 0, "game %d: nobody is in the gateway" % seed_value)


## Two men keep people off the wall for so far each way, and one for half of that.
func test_what_a_bulwark_covers() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var line: Array[Vector2i] = [at + Vector2i(-10, 0), at + Vector2i(10, 0)]
	var made := Palisade.plan(sim, line, [] as Array[Vector2i], [line[0]] as Array[Vector2i])
	var covered := Palisade.full_cover(made)
	check(covered.has(at + Vector2i(2, 0)) and not covered.has(at + Vector2i(3, 0)), "as far as it reaches")
	var stretches := Palisade.stretches(made, covered)
	check(stretches.size() == 2 and stretches[0]["covered"] and not stretches[1]["covered"], "one stretch that it covers, and one that it doesn't: %s" % [stretches])
	check(stretches[1]["cells"].size() == 8 and stretches[1]["middle"].x > at.x + 2, "the rest is bare: %s" % stretches[1])
	_put_up(sim, made)
	made = Palisade.standing(sim)[0]
	check(Palisade.cover_now(sim, made).is_empty(), "with nobody there")
	var bulwark := Militia.bulwarks(sim)[0]
	check(Militia.wants_men(sim, bulwark), "it asks for men")
	_man(sim, 1)
	check(Palisade.cover_now(sim, made).has(at + Vector2i(-4, 0)) and not Palisade.cover_now(sim, made).has(at + Vector2i(-2, 0)), "one man covers half as much")
	_man(sim, 0)
	sim.war.arms = 4
	check(sim.apply_command({"type": "send_workers", "id": bulwark.id, "workers": _some(sim, 5)}) != "", "more men than matchlocks")
	_man(sim, 3)
	check_eq(Palisade.cover_now(sim, made).size(), covered.size(), "more than two don't cover more")
	check(not Militia.wants_men(sim, bulwark), "it has its men")
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.workers_at(bulwark.id).all(func(id: int) -> bool: return WorldMap.distance(sim.settler_by_id(id).cell(), bulwark.cell) < 2.0), "they stay there")
	Health.die(sim, sim.settler_by_id(sim.workers_at(bulwark.id)[0]), "sickness")
	check(Militia.wants_men(sim, bulwark), "one is lost, and it asks for another")


## Moving a corner takes down only what changes, and then puts up the new part.
func test_changing_a_wall() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var line: Array[Vector2i] = [at + Vector2i(-9, 0), at, at + Vector2i(9, 0)]
	_put_up(sim, Palisade.plan(sim, line, [] as Array[Vector2i], [line[1]] as Array[Vector2i]))
	var made := Palisade.standing(sim)[0]
	Rings.clear(sim, Palisade.plan(sim, [line[1], at + Vector2i(9, 6)] as Array[Vector2i]))
	var order := {"type": "modify_palisade", "id": made.id, "corners": [line[0], line[1], at + Vector2i(9, 6)] as Array[Vector2i], "gates": [] as Array[Vector2i], "bulwarks": [line[0]] as Array[Vector2i], "workers": _some(sim, 20)}
	var ahead := Palisade.plan(sim, order["corners"], order["gates"], order["bulwarks"], made.id)
	check(ahead.falling.has(at + Vector2i(9, 0)) and ahead.falling.has(line[1]) and not ahead.falling.has(at + Vector2i(-4, 0)), "what has to come down")
	check_eq(made.up.size(), 19, "nothing is changed by planning it")
	check_eq(sim.apply_command(order), "", "changing it")
	check(not made.done and Militia.bulwarks(sim).size() == 1, "it isn't done at once")
	var fell := false
	for i in 20 * B.TICKS_PER_DAY:
		sim.tick()
		fell = fell or made.falling.is_empty() and not made.rising.is_empty()
		if made.done:
			break
	check(fell and made.done, "the old part comes down first, and then the new goes up")
	check(sim.map.is_walkable(at + Vector2i(9, 0)) and not sim.map.is_walkable(at + Vector2i(9, 6)), "it stands where it was moved to")
	check(Militia.bulwarks(sim).size() == 1 and Militia.bulwarks(sim)[0].cell == line[0], "and the bulwark too")
	var gate := at + Vector2i(-4, 0)
	order["gates"] = [gate] as Array[Vector2i]
	check_eq(sim.apply_command(order), "", "a gate in a wall that stands")
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(sim.map.is_walkable(gate) and made.done, "people go through it")


## Any number of sides, at any angle, and in as many stretches as the player likes.
func test_walls_join_up() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var tip := at + Vector2i(0, -10)
	var left := at + Vector2i(-10, 6)
	var right := at + Vector2i(10, 6)
	_put_up(sim, Palisade.plan(sim, [left, tip, right] as Array[Vector2i]))
	check(not Approach.is_behind(sim, at), "while there is a gap")
	var last := Palisade.plan(sim, [right, left] as Array[Vector2i])
	Rings.clear(sim, last)
	check_eq(Palisade.problem(sim, last), Palisade.NEEDS_GATE, "closing it with no gate")
	last = Rings.with_gates(sim, [right, left] as Array[Vector2i])
	check(last.gates.size() == 1, "a gate in the middle")
	check(Approach.lay_with(sim, last).is_behind(at), "what it would do can be seen first")
	_put_up(sim, last)
	check(Approach.is_behind(sim, at), "now it is a fort with three sides")
	check(not Approach.is_behind(sim, tip + Vector2i(-6, 0)), "and they can still walk to what is beyond it")
	check(sim.map.reachable(at, sim.map.town), "with a way out")
	Palisade.shut(sim, last.gates, true)
	check(not sim.map.reachable(at, sim.map.town), "but none past its walls")
	Palisade.shut(sim, last.gates, false)

	# One within the other. They come up against the outer one first.
	_put_up(sim, Rings.with_gates(sim, Rings.corners(Rect2i(at - Vector2i(3, 2), Vector2i(8, 8)))))
	var land := Approach.lay(sim)
	check(land.part_at(at) != land.part_at(at + Vector2i(0, 6)) if sim.map.is_walkable(at + Vector2i(0, 6)) else true, "a wall within a wall")
	check(land.between(land.beyond, land.part_at(at)).has(tip + Vector2i(0, 0)) and not land.beside[Palisade.standing(sim)[-1].gates[0]].has(land.beyond), "the outer one is in the way of both")


## A corner of a fort walled off, so that part of its wall is the old one.
func test_a_keep_in_the_corner() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var low := at - Vector2i(9, 9)
	var high := at + Vector2i(9, 9)
	_put_up(sim, Rings.with_gates(sim, Rings.corners(Rect2i(low, high - low + Vector2i.ONE))))
	var before := Approach.lay(sim).between(Approach.lay(sim).beyond, Approach.lay(sim).part_at(at)).size()
	var wall := _put_up(sim, Rings.with_gates(sim, [Vector2i(at.x, low.y), at, Vector2i(low.x, at.y)] as Array[Vector2i]))
	check(wall.gates.size() > 0, "there is a gate between the two")
	var land := Approach.lay(sim)
	var keep := land.part_at(low + Vector2i(3, 3))
	var whole := land.part_at(high - Vector2i(3, 3))
	check(keep != whole and not land.beside[wall.gates[0]].has(land.beyond), "one has to be got past to get to the other")
	check(absi(land.between(land.beyond, whole).size() - before) <= 1, "and the wall round both is held first")
	check(land.beside[low + Vector2i(3, 0)].has(keep) and land.beside[low + Vector2i(3, 0)].has(land.beyond), "part of its wall is the old one")


## The middle of level, empty ground with room for this much each way.
func _open_ground(sim: Colony, reach: int) -> Vector2i:
	for cell in Tasks.cells_around(sim, Rect2i(sim.map.start, Vector2i.ONE), 6000):
		if WorldMap.distance(cell, sim.map.start) < reach + 6:
			continue
		if WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(reach)).all(func(spot: Vector2i) -> bool: return sim.map.in_bounds(spot) and sim.map.is_walkable(spot) and not sim.map.is_water(spot)):
			return cell
	check(false, "no open ground")
	return sim.map.start


## Everyone gets in before the gates shut, and nobody gets in after, where men at the bulwarks keep all of
## the wall. Two hundred of them would climb it all the same if there were only two at each.
func test_shutting_the_gates() -> void:
	for size: int in [30, 200]:
		var sim := _at_peace(2)
		var made := _fort(sim, 5)
		check_eq(Approach.way_to(sim, sim.map.start), Approach.Way.HELD, "all of it is protected")
		sim.apply_command({"type": "dev_raid", "size": size})
		var was_shut := false
		var got_in := 0
		var alive := sim.settlers.size()
		for i in LONGEST:
			if sim.war.battle == null:
				break
			sim.tick()
			var fight := sim.war.battle
			if fight != null and fight.gates_shut:
				was_shut = true
				for foe in fight.foes:
					got_in += int(foe.does != Battle.Does.GONE and Approach.is_behind(sim, Vector2i(foe.pos.round())))
		check(was_shut, "the gates are shut")
		if size < 200:
			check_eq(got_in, 0, "nobody gets over a wall that is protected: %d" % size)
		check(alive - sim.settlers.size() <= 5, "200 can rush one bulwark, but few are killed: %d" % (alive - sim.settlers.size()))
		check(sim.war.battle == null, "it ends")
		check(sim.map.is_walkable(made.gates[0]), "they are opened again")


## Where nobody keeps them off it, they climb, or force a gate.
func test_climbing_over() -> void:
	for size: int in [30, 50]:
		var sim := _at_peace(2)
		_fort(sim, 0)
		for settler in sim.settlers.slice(3):
			settler.sick = 100
		sim.apply_command({"type": "dev_raid", "size": size})
		var over := 0
		for i in LONGEST:
			if sim.war.battle == null:
				break
			over = maxi(over, sim.war.battle.got_over + sim.war.battle.broke_in)
			sim.tick()
		check(sim.war.battle == null, "it ends")
		check(over > 0, "they get in: %d" % size)


## A great many of them climb a wall that is protected too, if there are too few who do it.
func test_a_rush() -> void:
	var over := 0
	for seed_value in 3:
		var sim := _at_peace(seed_value)
		_fort(sim, 2)
		for settler in sim.settlers:
			if settler.site == 0:
				settler.sick = 100
		sim.ship.at = Ship.At.SEA  # Its guns would end it first.
		sim.apply_command({"type": "dev_raid", "size": 200})
		for i in LONGEST:
			if sim.war.battle == null:
				break
			over += int(sim.war.battle.got_over + sim.war.battle.broke_in > 0)
			sim.tick()
		check(sim.war.battle == null, "it ends")
	check(over > 0, "they never climb it, or break in a gate")


## A wall with an end is walked round, if that isn't too far.
func test_going_round() -> void:
	var sim := _at_peace(2)
	var from := Fighting._out_of_the_woods(sim, sim.map.start, 20.0)
	var way := Vector2(from - sim.map.start).normalized()
	var spot := Colony.NOWHERE
	var line: Array[Vector2i] = []
	for far in range(6, 14):
		var middle := Vector2(sim.map.start) + way * far
		for wide: float in [7.0, 5.0]:
			line = [Vector2i((middle + way.orthogonal() * wide).round()), Vector2i((middle - way.orthogonal() * wide).round())] as Array[Vector2i]
			var made := Palisade.plan(sim, line)
			Rings.clear(sim, made)
			if spot == Colony.NOWHERE and Palisade.problem(sim, made) == "":
				spot = Vector2i(middle.round())
				_put_up(sim, made)
	check(spot != Colony.NOWHERE, "somewhere for it")
	sim.apply_command({"type": "dev_raid", "size": 30, "from": from})
	var over := 0
	var near := 0
	for i in LONGEST:
		if sim.war.battle == null:
			break
		over = sim.war.battle.got_over
		near += sim.war.battle.foes.filter(func(foe: Battle.Foe) -> bool: return (foe.pos - Vector2(spot)).dot(way) < -1.5).size()
		sim.tick()
	check(over == 0 and near > 0, "they go round it, and nobody climbs: %d, %d" % [over, near])


## A wall across the neck shuts them out by land, so they come in canoes.
func test_over_the_water() -> void:
	var sim := _at_peace()
	var cut := _across_the_neck(sim)
	check(cut != null, "a wall across the neck")
	_put_up(sim, cut)
	_man(sim, 3)
	check(Approach.is_behind(sim, sim.map.start), "it shuts off all of the island")
	check(Approach.way_to(sim, sim.map.start) == Approach.Way.WATER and not Approach.is_walled(sim), "but not the water")
	sim.apply_command({"type": "dev_raid", "size": 30})
	check(sim.war.battle != null and sim.war.battle.by_water, "they come by water")
	check(sim.map.reachable(sim.war.battle.from, sim.map.start), "and land on this side")
	_fight_out(sim)


## The shortest wall, of any slant, that shuts the camp off from the neighbors' town.
func _across_the_neck(sim: Colony) -> Building:
	var way := sim.map.find_path(sim.map.start, sim.map.town)
	var best: Building = null
	for step in way.size():
		for turn in 8:
			var along := Vector2.from_angle(PI * turn / 8.0)
			var ends: Array[Vector2i] = []
			for side: float in [-1.0, 1.0]:
				var far := 0.0
				var last := way[step]
				while far < 16.0:
					far += 0.5
					var cell := Vector2i((Vector2(way[step]) + along * far * side).round())
					if not sim.map.is_walkable(cell) or sim.map.is_water(cell):
						break
					last = cell
				ends.append(last)
			if best != null and WorldMap.distance(ends[0], ends[1]) >= Palisade.length(best) or WorldMap.distance(ends[0], ends[1]) < 1.0:
				continue
			var made := Palisade.plan(sim, ends, [] as Array[Vector2i], ends)
			Rings.clear(sim, made)
			if Palisade.wrong(sim, made).is_empty() and Approach.lay_with(sim, made).is_behind(sim.map.start):
				made = Rings.with_gates(sim, ends)
				if Palisade.problem(sim, made) == "":
					best = made
	return best


## They set fire to a building only when nobody is near to stop them, and one or two at most.
func test_torches() -> void:
	var lit := 0
	for seed_value in 3:
		var sim := _at_peace(seed_value)
		for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 3000):
			var is_on_their_side := WorldMap.distance(cell, sim.map.town) < WorldMap.distance(sim.map.start, sim.map.town)  # They burn what they come past.
			if is_on_their_side and WorldMap.distance(cell, sim.map.start) > 17.0 and sim.apply_command({"type": "place_building", "kind": Defs.BUNKHOUSE, "cell": cell, "workers": _some(sim, 6), "trees": [] as Array[Vector2i]}) == "":
				break
		sim.apply_command({"type": "dev_finish", "id": 0})
		var home: Building = sim.buildings.back()
		check_eq(home.kind, Defs.BUNKHOUSE, "somewhere to burn")
		var fires := sim.fires
		sim.apply_command({"type": "dev_raid", "size": 30})
		_fight_out(sim)
		if not sim.fire.is_empty():
			lit += 1
			check(sim.fire["by_raiders"] and sim.fire["first"] == home.id, "what burns")
			check_eq(sim.fires, fires, "it isn't the fire of the first winter")
			check_eq(_last(sim)["lit"], 1, "and the player is told")
			for i in 3 * B.TICKS_PER_DAY:
				sim.tick()
			check(sim.fire.is_empty() and sim.building_by_id(home.id) == null, "it burns down")
	check(lit > 0, "nothing was ever set alight")


## If they get over the outer wall, the gate in the one within is shut before they come to it.
func test_a_wall_within_a_wall() -> void:
	var shut := 0
	for seed_value in 4:  # It is down to luck how many get over.
		var sim := _at_peace(seed_value)
		var inner: Building = null
		for line: Array in [[Vector2i(67, 109), Vector2i(72, 97), Vector2i(72, 90), Vector2i(95, 90), Vector2i(95, 109)], [Vector2i(74, 109), Vector2i(74, 98), Vector2i(85, 98), Vector2i(85, 108)]]:
			var corners: Array[Vector2i] = []
			corners.assign(line)
			inner = _put_up(sim, Rings.with_gates(sim, corners))
		for settler in sim.settlers.slice(5):
			settler.sick = 100
		sim.apply_command({"type": "dev_raid", "size": 200})
		var gate := inner.gates[0]
		var is_front: bool = Approach.lay(sim).beside[gate].has(Approach.lay(sim).beyond)
		for i in LONGEST:
			if sim.war.battle == null:
				break
			var fight := sim.war.battle
			if not is_front and fight.shut.has(gate):
				shut += 1
				check(fight.got_over + fight.broke_in > 0, "it was shut before anyone got past the outer one")
			sim.tick()
		check(sim.war.battle == null and sim.map.is_walkable(gate), "it ends, and the gate is open again")
	check(shut > 0, "nobody ever shut the inner gate")


## With a wall through the middle of the colony, they go for the half that they can walk to, and people hide.
func test_a_divided_town() -> void:
	var sim := _at_peace()
	var made := Rings.round_the_camp(sim)
	_put_up(sim, made)
	_man(sim, 2)
	var out: Array[Building] = []
	for kind: String in [Defs.STOREHOUSE, Defs.BUNKHOUSE]:
		for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 4000):
			if not Approach.is_behind(sim, cell) and sim.apply_command({"type": "place_building", "kind": kind, "cell": cell, "workers": _some(sim, 10), "trees": [] as Array[Vector2i]}) == "":
				break
		sim.apply_command({"type": "dev_finish", "id": 0})
		out.append(sim.buildings.back())
	check(out[0].kind == Defs.STOREHOUSE and out[1].kind == Defs.BUNKHOUSE and not Approach.is_behind(sim, out[0].cell), "a store and a bunkhouse that they can walk to")
	out[0].add(B.Good.FOOD, 60)
	sim.buildings[0].add(B.Good.FOOD, 90)
	sim.apply_command({"type": "dev_raid", "size": 30})
	check_eq(sim.war.battle.target, out[0].id, "they go for the store in the open, though there is more in the other")
	_fight_out(sim)
	sim.war.last_raid = -100
	out[0].stock.clear()
	sim.buildings[0].add(B.Good.FOOD, 200)
	Housing.house_people(sim)
	sim.apply_command({"type": "dev_raid", "size": 200})
	var fight := sim.war.battle
	check_eq(Approach.way_to(sim, fight.place), Approach.Way.WALK, "and so do two hundred")
	var most := 0
	while sim.war.battle != null and not fight.is_over:
		sim.tick()
		if fight.tick % 20 == 0:
			most = maxi(most, fight.foes.filter(func(foe: Battle.Foe) -> bool: return foe.pos.distance_to(Vector2(fight.place)) <= 12.0).size())
	check(most >= 100, "without stopping at the wall on the way: %d of them" % most)
	_fight_out(sim)


## Whoever has no gun runs for a roof that he can get to in time. Nobody can shoot him there, but fire drives him out.
func test_hiding() -> void:
	var sim := _at_peace()
	for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 900):
		if sim.apply_command({"type": "place_building", "kind": Defs.BUNKHOUSE, "cell": cell, "workers": _some(sim, 6), "trees": [] as Array[Vector2i]}) == "":
			break
	sim.apply_command({"type": "dev_finish", "id": 0})
	var home: Building = sim.buildings.back()
	sim.apply_command({"type": "dev_raid", "size": 30})
	var fight := sim.war.battle
	var those := fight.men.filter(func(man: Battle.Man) -> bool: return man.hides == home.id)
	check_eq(those.size(), 30, "as many as it has beds for")
	check(those.all(func(man: Battle.Man) -> bool: return man.weapon == Battle.Weapon.NONE), "and nobody with a gun")
	for i in 100:
		sim.tick()
	var hidden := fight.men.filter(func(man: Battle.Man) -> bool: return Fighting.is_hidden(sim, man))
	check(hidden.size() >= 25, "they are behind the door: %d" % hidden.size())
	var kept := Colony.new()
	kept.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(kept.to_json(), sim.to_json(), "it is saved")
	var field := Fighting._look_over(sim, fight)
	check(not hidden.is_empty() and hidden.all(func(man: Battle.Man) -> bool: return Fighting._closest_man(fight, field, sim.settler_by_id(man.id).pos, 0.1) != man.id), "nobody can see them")
	fight.lit.append(home.id)
	Fighting._drive_out(sim, fight, home.id)
	check(fight.men.all(func(man: Battle.Man) -> bool: return man.hides != home.id or man.is_hurt), "until it burns")
	_fight_out(sim)


## The guns that hunt aren't the guns for war, but a hunter who hears the alarm brings his.
func test_two_kinds_of_gun() -> void:
	var sim := _at_peace()
	sim.war.arms = 0
	var hunter := sim.settlers[5]
	hunter.tool = B.Good.MUSKET
	sim.apply_command({"type": "dev_raid", "size": 30})
	var armed := sim.war.battle.men.filter(func(each: Battle.Man) -> bool: return each.weapon == Battle.Weapon.MUSKET)
	check(armed.size() == 1 and armed[0].id == hunter.id, "the only one with a gun")


## They stay where they are, day and night, but go to eat, one at a time.
func test_guards_eat() -> void:
	var sim := _at_peace()
	_fort(sim, 3)
	sim.needs_off = false
	sim.buildings[0].add(B.Good.FOOD, 400)
	sim.apply_command({"type": "dev_hunger", "days": 11})
	var most := 0
	var there := 0
	for i in 4 * B.TICKS_PER_DAY:
		sim.tick()
		for bulwark in Militia.bulwarks(sim):
			var men := sim.settlers.filter(func(each: Settler) -> bool: return each.site == bulwark.id)
			most = maxi(most, men.filter(func(each: Settler) -> bool: return each.task == Settler.Task.EAT).size())
			there += men.filter(func(each: Settler) -> bool: return WorldMap.distance(each.cell(), bulwark.cell) < 2.0).size()
	check_eq(most, 1, "how many go at once")
	check(there > 4 * B.TICKS_PER_DAY * 3 * Militia.bulwarks(sim).size() / 2, "they are there most of the time: %d" % there)
	check(Militia.guards(sim).all(func(each: Settler) -> bool: return not each.is_starving()), "nobody starves for it")


## How the neighbors are in Survival is for the player to say.
func test_tempers() -> void:
	for temper: Place.Temper in [Place.Temper.FRIENDLY, Place.Temper.AGGRESSIVE]:
		var sim := Colony.new()
		var place := Place.survival(4)
		place.fighting = true
		place.temper = temper
		sim.setup(4, place)
		sim.needs_off = true
		for i in 60 * B.TICKS_PER_DAY:
			sim.tick()
		if temper == Place.Temper.FRIENDLY:
			check(sim.war.attacks == 0 and sim.war.notices.is_empty(), "friendly ones leave the colony be")
			check(not War.has_begun(sim), "and nobody thinks of walls")
			sim.neighbors.is_met = true
			check(War.has_begun(sim), "until they have met them")
		else:
			check(sim.war.notices.size() > 1 and sim.war.notices[0]["kind"] == WarState.Notice.WARNING, "the others tell it to go")
			check(sim.war.attacks >= 1, "and then they come")
			check(War.is_at_war(sim) and not sim.neighbors.is_about(), "and it goes on: %s" % sim.neighbors.visit)
			check(War.causes(sim).has(War.Cause.LAND), "but they want their land back")
		var again := Colony.new()
		again.from_dict(JSON.parse_string(sim.to_json()))
		check_eq(again.war.temper, temper, "it is saved")


## Training belongs to the bulwark: whoever serves there has it, on a march too, and nobody else.
func test_training() -> void:
	var sim := _at_peace()
	_fort(sim, 3)
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	var bulwark := Militia.bulwarks(sim)[0]
	check(sim.apply_command({"type": "train", "id": bulwark.id, "on": true}) != "", "it is there under the old rules")
	var man := sim.settler_by_id(sim.workers_at(bulwark.id)[0])
	check_eq(Training.skill_of(sim, man), W.UNTRAINED, "a man at a bulwark")
	sim.picks_work = true
	sim.buildings[0].add(B.Good.TIMBER, 40)
	var lumber := Construction.lumber_in_hand(sim)
	var food := Outposts.food_in_store(sim)
	check_eq(sim.apply_command({"type": "train", "id": bulwark.id, "on": true}), "", "putting up targets")
	check_eq(Construction.lumber_in_hand(sim), lumber - Training.PRICE["lumber"], "what it takes")
	check_eq(Outposts.food_in_store(sim), food - Training.PRICE["food"], "and the food")
	check_eq(sim.apply_command({"type": "train", "id": bulwark.id, "on": false}), "", "giving it up")
	check_eq([Construction.lumber_in_hand(sim), Outposts.food_in_store(sim)], [lumber, food], "and having it back")
	sim.apply_command({"type": "train", "id": bulwark.id, "on": true})
	bulwark.making = Training.TICKS
	Training.build(sim, sim.settlers[0], bulwark)
	check(bulwark.trained and not bulwark.training and not Training.may_begin(sim, bulwark), "it isn't done once")
	man.site = bulwark.id
	check_eq(Training.skill_of(sim, man), 100, "a man there now")
	man.site = 0
	check_eq(Training.skill_of(sim, man), 0, "once he has left")
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check(again.building_by_id(bulwark.id).trained, "it is saved")
	Repairs.burn(sim, bulwark)
	check(bulwark.trained, "it burns with the bulwark")


## It is worth building even before anyone attacks it again.
func test_a_wall_stops_the_arrows() -> void:
	var sim := _at_peace()
	sim.war.is_truce = false
	sim.war.snipes = W.SNIPES
	sim.war.next_snipe = sim.day() + 30
	_wall(sim)
	sim.apply_command({"type": "dev_finish", "id": 0})
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.war.snipes == 0 and War.is_at_war(sim), "they go on shooting, or the wall ends the war")


## Sends people to ask for peace, and has them get there.
func _send_envoys(sim: Colony) -> void:
	sim.buildings[0].add(B.Good.FOOD, 100)
	check_eq(sim.apply_command({"type": "send_envoys"}), "", "sending them")
	check_eq(sim.parties.back().members.size(), W.ENVOYS, "how many go")
	for i in 30 * B.TICKS_PER_DAY:
		if War.talks(sim) != null:
			return
		sim.tick()
	check(false, "they never get there")


func _come_home(sim: Colony) -> void:
	for i in 30 * B.TICKS_PER_DAY:
		if sim.parties.is_empty():
			return
		sim.tick()
	check(false, "they never come home")


## Nobody makes peace but those who go to their town to ask for it.
func test_asking_for_peace() -> void:
	var sim := _at_peace()
	check(sim.apply_command({"type": "send_envoys"}) != "", "there is nothing to ask for")
	for terms: War.Terms in War.Terms.values():
		sim = _at_peace()
		sim.neighbors.is_met = terms != War.Terms.WORD  # They can go to people they have only fought.
		sim.war.is_truce = false
		sim.war.attacks = 0
		check(sim.apply_command({"type": "send_envoys"}) != "", "before anyone has fought")
		sim.war.attacks = 1
		sim.war.last_raid = sim.day()
		sim.war.blood = 30
		sim.war.taken = 5
		sim.neighbors.regard = 10
		sim.copper = 100
		sim.buildings[0].add(B.Good.CORN, 40)
		check(sim.apply_command({"type": "offer_peace", "terms": terms}) != "", "nobody is there yet")
		_send_envoys(sim)
		var again := Colony.new()
		again.from_dict(JSON.parse_string(sim.to_json()))
		check_eq(again.to_json(), sim.to_json(), "what was saved")
		var price := War.peace_price(sim, terms)
		var corn := sim.total_stored(B.Good.CORN)
		check_eq(sim.apply_command({"type": "offer_peace", "terms": terms}), "", "offering %d" % terms)
		if terms == War.Terms.HALF and War.talks(sim) != null:
			check(sim.copper == 100 and War.is_at_war(sim), "they said no, and took it all the same")
			check(sim.apply_command({"type": "offer_peace", "terms": terms}) != "", "they can be asked again")
			sim.apply_command({"type": "leave_talks"})
		else:
			check(not War.is_at_war(sim) and sim.war.is_truce and sim.war.blood == 0, "there is no peace after %d" % terms)
			check(sim.neighbors.regard >= W.PEACE_REGARD, "what they think of the colony")
			match terms:
				War.Terms.CORN:
					check_eq([price, corn - sim.total_stored(B.Good.CORN)], [5, 5], "corn given back")
				War.Terms.WORD:
					check(not sim.war.word.is_empty() and sim.copper == 100, "their word is all they gave")
				_:
					check_eq(100 - sim.copper, price, "copper paid")
		check(War.talks(sim) == null, "they are still talking")
		_come_home(sim)
		check(not sim.reports.is_empty() and WarWords.march(sim, sim.reports.back()) != "", "they tell of it")


## With no peace they come again, and again.
func test_a_war_goes_on() -> void:
	var sim := _at_peace()
	sim.war.is_truce = false
	var raids := 0
	for i in 160 * B.TICKS_PER_DAY:
		var before := sim.war.attacks
		sim.tick()
		raids += sim.war.attacks - before
	check(raids >= 2, "they came %d times" % raids)


## There is always a reason for it, and a warning.
func test_raids_have_reasons() -> void:
	var sim := _at_peace()
	check_eq(War.anger(sim), 0, "at first")
	check(not War.may_raid(sim), "nobody comes for nothing")
	for i in 60 * B.TICKS_PER_DAY:
		sim.tick()
	check_eq(sim.war.attacks, 1, "in two months of peace")
	sim.neighbors.regard = 5
	sim.war.blood = 60
	check_eq(War.main_cause(sim), War.Cause.BLOOD, "what they hold against the colony most")
	check(War.may_raid(sim), "now they would")
	var warned := -1
	for i in 60 * B.TICKS_PER_DAY:
		sim.tick()
		if warned < 0 and not sim.war.notices.is_empty() and _last(sim)["kind"] == WarState.Notice.STRANGERS:
			warned = sim.day()
		if sim.war.attacks > 1:
			break
	check(warned >= 0, "someone sees them first")
	check(sim.war.attacks == 2 and sim.day() - warned in range(W.SIGNS_FIRST.x, W.SIGNS_FIRST.y + 1), "and then they come")
	_fight_out(sim)


func test_marching_for_corn() -> void:
	for aim: Expedition.Aim in [Expedition.Aim.DEMAND, Expedition.Aim.SEIZE]:
		var won := 0
		for seed_value in 12:  # They win it four times in ten.
			if won > 0:
				break
			var sim := _at_peace(seed_value)
			check(War.march_problem(sim, 18) != "", "without a guard")
			_fort(sim, 5)
			sim.buildings[0].add(B.Good.FOOD, 200)
			var regard := sim.neighbors.regard
			check_eq(sim.apply_command({"type": "march", "aim": aim, "count": 18}), "", "marching")
			var corn := sim.total_stored(B.Good.CORN)
			for i in 40 * B.TICKS_PER_DAY:
				sim.tick()
				if sim.parties.is_empty():
					break
			check(sim.parties.is_empty() and sim.war.battle == null, "they come home")
			check(sim.neighbors.regard < regard and sim.war.blood > 0, "it is held against the colony")
			var got := sim.total_stored(B.Good.CORN) - corn
			check_eq(got, sim.reports.back()["food"], "what they bring")
			won += int(got > 0)
			check(sim.settlers.all(func(each: Settler) -> bool: return each.site >= 0), "nobody is left out there")
		check(won > 0, "they never get any corn: %d" % aim)


## A raid can be sent from any side, to try things out. From the river, they come in canoes.
func test_raids_from_every_side() -> void:
	for side: Vector2i in WorldMap.ORTHOGONAL:
		var sim := _at_peace()
		var from := (sim.map.landing + side * 50).clamp(WorldMap.WHOLE.position, WorldMap.WHOLE.end - Vector2i.ONE)
		check_eq(sim.apply_command({"type": "dev_raid", "size": 30, "from": from}), "", "they come from %s" % side)
		check(sim.war.battle != null and sim.map.is_walkable(sim.war.battle.from), "and can walk from there")
		check_eq(sim.war.battle.by_water, side == Vector2i.DOWN, "in canoes, if that is over the James")


## A wall that shuts in nothing but an empty corner is no reason to leave the camp to them.
func test_a_wall_that_shuts_in_nothing() -> void:
	var sim := _at_peace()
	var made := Rings.with_gates(sim, [Vector2i(98, 92), Vector2i(98, 109)] as Array[Vector2i])
	Rings.clear(sim, made)
	_put_up(sim, made)
	check(not Approach.is_walled(sim), "they can walk to the camp")
	sim.apply_command({"type": "dev_raid", "size": 30})
	check_eq(Fighting.guarded(sim), Approach.Way.WALK, "so there is no wall to stand at")
	_fight_out(sim)
	check(_last(sim)["down"] >= 3, "and shoot at them: %s" % _last(sim))


## They come to take the food, and not to burn it. A colony that lost all of it in its first month would be done for.
func test_stores_are_not_burned() -> void:
	for seed_value in 4:
		var sim := _at_peace(seed_value)
		for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 900):
			if sim.apply_command({"type": "place_building", "kind": Defs.STOREHOUSE, "cell": cell, "workers": _some(sim, 10), "trees": [] as Array[Vector2i]}) == "":
				break
		sim.apply_command({"type": "dev_finish", "id": 0})
		var store: Building = sim.buildings.back()
		check_eq(store.kind, Defs.STOREHOUSE, "a storehouse")
		sim.apply_command({"type": "dev_raid", "size": 200})
		_fight_out(sim)
		check_eq(_last(sim)["lit"], 0, "nothing else is there to burn")
		check(sim.building_by_id(store.id) != null, "and it still stands")


## A guard who has been at his post for a while stays there, and isn't seen to leave it for a moment.
func test_guards_keep_still() -> void:
	var sim := _at_peace()
	_fort(sim, 4)
	var men := Militia.guards(sim)
	check(men.size() >= 4, "nobody is on guard")
	for i in 5 * B.TICKS_PER_DAY:
		sim.tick()
		if men.all(func(man: Settler) -> bool: return man.task == Settler.Task.GUARD and man.path.is_empty()):
			break
	var left := 0
	for i in W.GUARD_STINT * 3:
		sim.tick()
		left += men.filter(func(man: Settler) -> bool: return man.task != Settler.Task.GUARD or not man.path.is_empty()).size()
	check_eq(left, 0, "times that one of them was away from his post")


## The gates can be shut with nobody at the bulwarks, whatever the raiders are after.
func test_gates_can_be_shut_without_guards() -> void:
	var sim := _at_peace()
	_fort(sim, 0)
	check(Palisade.has_gate(sim), "there is no gate to test with")
	check_eq(sim.apply_command({"type": "dev_raid", "size": 30}), "", "a raid")
	sim.war.battle.place = sim.war.battle.from  # Something outside the wall.
