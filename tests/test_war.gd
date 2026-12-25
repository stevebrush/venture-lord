extends "res://tests/test_case.gd"
## Fighting: the switch for it, the first attack as it was in 1607, the palisade and the guard,
## and marching on the neighbors' town.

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
const Forts := preload("res://scripts/sim/forts.gd")
const Militia := preload("res://scripts/sim/militia.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Place := preload("res://scripts/sim/place.gd")
const Rings := preload("res://tools/rings.gd")
const Settler := preload("res://scripts/sim/settler.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const Trading := preload("res://scripts/sim/trading.gd")
const W := preload("res://scripts/sim/war_balance.gd")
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


func _guard(sim: Colony, count := 12) -> Building:
	for cell in Tasks.cells_around(sim, sim.buildings[0].rect(), 900):
		var ids := _some(sim, count)
		var problem := sim.apply_command({"type": "place_building", "kind": Defs.GUARDHOUSE, "cell": cell, "workers": ids, "trees": [] as Array[Vector2i]})
		if problem == "":
			sim.apply_command({"type": "dev_finish", "id": 0})
			return sim.buildings.back()
	check(false, "nowhere to put a guardhouse")
	return null


func _wall(sim: Colony) -> Building:
	var made := Rings.round_the_camp(sim)
	check(made != null, "somewhere for a palisade")
	check_eq(_raise(sim, made), "", "starting it")
	return Palisade.standing(sim)[0]


func _raise(sim: Colony, made: Building, count := 20) -> String:
	return sim.apply_command({"type": "raise_palisade", "corners": made.corners, "gates": made.gates, "workers": _some(sim, count)})


## A wall through these places, up at once, with gates where the game would put them.
func _put_up(sim: Colony, corners: Array[Vector2i]) -> Building:
	var made := Palisade.plan(sim, corners)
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
	return sim.war.notices.back()


func test_there_is_none_unless_it_is_turned_on() -> void:
	var sim := _jamestown(1, false)
	sim.unlock_all = true
	for kind in Defs.FOR_WAR:
		check(Construction.waits_for(sim, kind) != Defs.Unlock.NONE, "%s can be built" % kind)
	for i in 40 * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.war.notices.is_empty() and sim.war.attacks == 0 and sim.war.battle == null, "nothing happens")
	check_eq(sim.apply_command({"type": "drill", "on": true}), "Unknown command.", "orders to do with it")
	var data: Dictionary = JSON.parse_string(sim.to_json())
	data.erase("war")
	var old := Colony.new()
	old.from_dict(data)
	check(not old.war.is_on, "a game saved before there was any")


## As in 1607: a visit that ends badly in the middle of May, two hundred men about the 26th, some
## arrows after that, and peace in June.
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
	var last := Calendar.text(days.get(WarState.Notice.TRUCE, 0))
	check(days.get(WarState.Notice.QUARREL, 0) in range(6, 14), "when it begins: %s" % days)
	check(days.get("attack", 0) in range(16, 32), "when they attack: %s" % days)
	check(last.ends_with("June 1607"), "when they make peace: %s" % last)
	check(sim.war.attacks == 1 and sim.war.is_truce, "how it stands then")
	check(sim.war.snipes == 0, "they stop shooting")


func test_everything_waits_for_a_fight() -> void:
	var sim := _at_peace()
	check_eq(sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.STORES}), "", "a raid")
	check_eq(Fighting.choices(sim).size(), 3, "what can be done")
	var now := sim.tick_count
	check_eq(sim.apply_command({"type": "alarm", "order": Battle.Order.MEET}), "", "going out")
	check(sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT}) != "", "it is too late to choose again")
	_fight_out(sim)
	check_eq(sim.tick_count, now, "the time")
	check_eq(_last(sim)["kind"], WarState.Notice.RESULT, "the player is told")
	check(sim.settlers.all(func(each: Settler) -> bool: return each.task not in [Settler.Task.FIGHT, Settler.Task.SHELTER]), "they go back to work")
	sim.tick()
	check_eq(sim.tick_count, now + 1, "time goes on")


func test_a_fight_can_be_saved() -> void:
	var sim := _at_peace(3)
	_wall(sim)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.ATTACK})
	sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT})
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


func test_a_palisade() -> void:
	var sim := _at_peace()
	check(Palisade.problem(sim, Palisade.plan(sim, [sim.map.start] as Array[Vector2i])) != "", "a single corner")
	var made := _wall(sim)
	check_eq(int(made.def()["timber"]), ceili((made.posts.size() + made.gates.size()) / W.CELLS_A_LOAD), "what it costs")
	check(not made.gates.is_empty() and made.gates.size() <= W.GATES_MOST, "its gates")
	var middle := Fighting.middle(sim)
	check_eq(Forts.camp(sim), Forts.OUTSIDE, "it is no use until it is up")
	check(sim.map.is_walkable(made.posts[0]), "nobody is in the way until it is up")
	for i in 25 * B.TICKS_PER_DAY:
		sim.tick()
		if made.done:
			break
	check(made.done, "they build it: %d of %d" % [made.work, made.def()["work"]])
	check(made.posts.all(func(cell: Vector2i) -> bool: return not sim.map.is_walkable(cell)), "it stands in the way")
	var yard := Forts.lay(sim).yards[Forts.camp(sim)]
	var beside := yard.posts[made.gates[0]]
	check(sim.map.reachable(beside[0], beside[1]), "the gates stand open")
	Palisade.shut(sim, made.gates, true)
	check(not sim.map.is_walkable(made.gates[0]), "until they are shut")
	check(not sim.map.reachable(beside[0], beside[1]), "and then nobody gets in")
	Palisade.shut(sim, made.gates, false)
	check(Construction.placement_problem(sim, Defs.WELL, made.posts[1]) != "", "building on the wall")
	var again := Colony.new()
	again.from_dict(JSON.parse_string(sim.to_json()))
	check_eq(Palisade.standing(again)[0].def()["timber"], made.def()["timber"], "it is saved")
	check_eq(Forts.lay(again).yards.size(), Forts.lay(sim).yards.size(), "and what it holds")
	check_eq(sim.apply_command({"type": "dismantle", "id": made.id}), "", "taking it down")
	sim.apply_command({"type": "dev_finish", "id": 0})
	check(Palisade.standing(sim).is_empty() and sim.map.is_walkable(made.posts[0]), "it is gone")
	check(sim.map.is_walkable(middle) and Forts.camp(sim) == Forts.OUTSIDE, "and the camp is as it was")


## Any number of sides, at any angle, and in as many stretches as the player likes.
func test_walls_join_up() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var tip := at + Vector2i(0, -10)
	var left := at + Vector2i(-10, 6)
	var right := at + Vector2i(10, 6)
	var first := _put_up(sim, [left, tip, right] as Array[Vector2i])
	check_eq(first.gates.size(), 0, "a wall that shuts nothing in needs no gate")
	check_eq(Forts.yard_at(sim, at), Forts.OUTSIDE, "while there is a gap")
	var last := Palisade.plan(sim, [right, left] as Array[Vector2i], [] as Array[Vector2i])
	check_eq(Palisade.problem(sim, last), Palisade.NEEDS_GATE, "closing it with no gate")
	last = Palisade.plan(sim, [right, left] as Array[Vector2i])
	check(last.gates.size() > 0, "one is put where it is needed")
	var gate := last.gates[0]
	check(Palisade.turn_gate(sim, last, gate).gates.is_empty(), "it can be taken out again")
	check(not Forts.lay_with(sim, last).yards.is_empty(), "what it would hold can be seen first")
	_put_up(sim, [right, left] as Array[Vector2i])
	var yard := Forts.yard_at(sim, at)
	check(yard != Forts.OUTSIDE, "now it is a fort with three sides")
	check(Forts.yard_at(sim, tip + Vector2i(-6, 0)) == Forts.OUTSIDE, "and what is beyond it is outside")
	check(sim.map.reachable(at, sim.map.town), "with a way out")
	Palisade.shut(sim, Forts.lay(sim).yards[yard].gates, true)
	check(not sim.map.reachable(at, sim.map.town), "but none past its walls")
	Palisade.shut(sim, Forts.lay(sim).yards[yard].gates, false)

	# One inside the other.
	_put_up(sim, Rings.corners(Rect2i(at - Vector2i(2, 1), Vector2i(6, 6))))
	var land := Forts.lay(sim)
	var inner := land.yard_at(at)
	check(inner != Forts.OUTSIDE and land.yards.size() == 2 and land.yards[inner].depth == 2, "a yard inside a yard")
	check_eq(land.heart(land.yards[inner].parent), inner, "which is where they would fall back to")
	check(land.holds(land.yards[inner].parent, at), "and is inside both")


## A corner of a fort walled off, so that part of its wall is the old one.
func test_a_keep_in_the_corner() -> void:
	var sim := _at_peace()
	var at := _open_ground(sim, 11)
	var low := at - Vector2i(9, 9)
	var high := at + Vector2i(9, 9)
	_put_up(sim, Rings.corners(Rect2i(low, high - low + Vector2i.ONE)))
	var before := Forts.lay(sim).yards[Forts.yard_at(sim, at)].posts.size()
	var wall := _put_up(sim, [Vector2i(at.x, low.y), at, Vector2i(low.x, at.y)] as Array[Vector2i])
	check(wall.gates.size() > 0, "there is a gate between the two")
	var land := Forts.lay(sim)
	var keep := land.yard_at(low + Vector2i(3, 3))
	var whole := land.yard_at(high - Vector2i(3, 3))
	check(land.yards.size() == 2 and land.yards[keep].parent == whole and land.heart(whole) == keep, "the smaller is where they fall back to")
	check_eq(land.yards[whole].posts.size(), before, "and the wall round both is held first")
	check(land.yards[keep].posts.has(low + Vector2i(3, 0)) and land.yards[keep].posts.has(wall.gates[0]), "its own wall is partly the old one")


func test_gates_in_a_wall_that_stands() -> void:
	var sim := _at_peace()
	var made := _wall(sim)
	var before := made.gates.size()
	var spot := Vector2i.ZERO
	for post in made.posts:
		if Construction.placement_problem(sim, Defs.GATE, post) == "":
			spot = post
	check(Construction.placement_problem(sim, Defs.GATE, made.gates[0]) != "", "where there is one")
	check(Construction.placement_problem(sim, Defs.GATE, sim.map.town) != "", "where there is no wall")
	check_eq(sim.apply_command({"type": "place_building", "kind": Defs.GATE, "cell": spot, "workers": [] as Array[int], "trees": [] as Array[Vector2i]}), "", "in a wall that is going up")
	check_eq(made.gates.size(), before + 1, "it is only left out")
	sim.apply_command({"type": "dev_finish", "id": 0})
	for post in made.posts:
		if Construction.placement_problem(sim, Defs.GATE, post) == "":
			spot = post
	check(not sim.map.is_walkable(spot), "the wall is up")
	check_eq(sim.apply_command({"type": "place_building", "kind": Defs.GATE, "cell": spot, "workers": _some(sim, 4), "trees": [] as Array[Vector2i]}), "", "cutting one into it")
	for i in 8 * B.TICKS_PER_DAY:
		sim.tick()
		if made.gates.has(spot):
			break
	check(made.gates.has(spot) and not made.posts.has(spot) and sim.map.is_walkable(spot), "people go through it")
	check(not sim.buildings.any(func(each: Building) -> bool: return each.kind == Defs.GATE), "it is part of the wall now")


## The middle of level, empty ground with room for this much each way.
func _open_ground(sim: Colony, reach: int) -> Vector2i:
	for cell in Tasks.cells_around(sim, Rect2i(sim.map.start, Vector2i.ONE), 6000):
		if WorldMap.distance(cell, sim.map.start) < reach + 6:
			continue
		if WorldMap.cells_in(Rect2i(cell, Vector2i.ONE).grow(reach)).all(func(spot: Vector2i) -> bool: return sim.map.in_bounds(spot) and sim.map.is_walkable(spot) and not sim.map.is_water(spot)):
			return cell
	check(false, "no open ground")
	return sim.map.start


## Everyone gets in before the gates shut, and nobody gets in after.
func test_shutting_the_gates() -> void:
	var sim := _at_peace(2)
	var made := _wall(sim)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.ATTACK})
	sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT})
	var was_shut := false
	var got_in := 0
	for i in LONGEST:
		if sim.war.battle == null:
			break
		sim.tick()
		var fight := sim.war.battle
		if fight != null and fight.gates_shut:
			was_shut = true
			for foe in fight.foes:
				got_in += int(foe.does != Battle.Does.GONE and Forts.yard_at(sim, Vector2i(foe.pos.round())) != Forts.OUTSIDE)
	check(was_shut, "the gates are shut")
	check_eq(got_in, 0, "nobody gets over a wall that is watched")
	check(sim.map.is_walkable(made.gates[0]), "they are opened again")


## A long wall with few to watch it is no better than a fence.
func test_climbing_over() -> void:
	var sim := _at_peace(2)
	_wall(sim)
	sim.apply_command({"type": "dev_finish", "id": 0})
	sim.war.arms = 3
	for settler in sim.settlers.slice(5):
		settler.sick = 100
	sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.ATTACK})
	sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT})
	var over := 0
	for i in LONGEST:
		if sim.war.battle == null:
			break
		over = maxi(over, sim.war.battle.got_over)
		sim.tick()
	check(sim.war.battle == null, "it ends")
	check(over > 0, "they get over it")


## If too many get over the outer wall, the few who hold it go to the one inside.
func test_falling_back() -> void:
	for seed_value in 8:  # It is down to luck how many get over.
		var sim := _at_peace(seed_value)
		for size: int in [22, 12]:
			_put_up(sim, Rings.round_the_camp(sim, size).corners)
		for settler in sim.settlers.slice(5):
			settler.sick = 100
		sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.ATTACK})
		sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT})
		var outer := Forts.camp(sim)
		var yard := outer
		var fell_back := false
		for i in LONGEST:
			if sim.war.battle == null:
				break
			fell_back = fell_back or sim.war.battle.fell_back
			yard = sim.war.battle.yard
			sim.tick()
		check(sim.war.battle == null, "it ends")
		if fell_back:
			check(yard == Forts.lay(sim).heart(outer) and yard != outer, "they hold the inner one")
			return
	check(false, "nobody ever fell back")


## The guns that hunt aren't the guns for war, but a hunter who hears the alarm brings his.
func test_two_kinds_of_gun() -> void:
	var sim := _at_peace()
	sim.war.arms = 0
	var hunter := sim.settlers[5]
	hunter.tool = B.Good.MUSKET
	sim.apply_command({"type": "dev_raid", "kind": Battle.Kind.STORES})
	sim.apply_command({"type": "alarm", "order": Battle.Order.SHUT})
	var armed := sim.war.battle.men.filter(func(each: Battle.Man) -> bool: return each.weapon == Battle.Weapon.MUSKET)
	check(armed.size() == 1 and armed[0].id == hunter.id, "the only one with a gun")


func test_guard_posts() -> void:
	var sim := _at_peace()
	var far := _open_ground(sim, 3)
	check_eq(sim.apply_command({"type": "place_building", "kind": Defs.GUARD_POST, "cell": far, "workers": _some(sim, 2), "trees": [] as Array[Vector2i]}), "", "two men are enough")
	sim.apply_command({"type": "dev_finish", "id": 0})
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	check_eq(Militia.guards(sim).size(), 2, "they keep watch")
	check(Militia.guards(sim, far).size() == 2 and Militia.has_arms_near(sim, far), "and have guns there")
	check(Militia.guardhouse(sim) == null, "but nobody can drill at one")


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
			check(sim.war.attacks == 1, "and then they come")
			check(sim.war.is_truce and sim.neighbors.is_met, "and then make their peace: %s" % sim.neighbors.visit)
			check(War.causes(sim).has(War.Cause.LAND), "but they want their land back")
		var again := Colony.new()
		again.from_dict(JSON.parse_string(sim.to_json()))
		check_eq(again.war.temper, temper, "it is saved")


func test_drill() -> void:
	var sim := _at_peace()
	check(sim.apply_command({"type": "drill", "on": true}) != "", "without a guardhouse")
	var house := _guard(sim)
	for i in 2 * B.TICKS_PER_DAY:
		sim.tick()
	check(Militia.guards(sim).size() >= 10, "the guard")
	check(sim.settlers.any(func(each: Settler) -> bool: return each.task == Settler.Task.GUARD), "they make their rounds")
	check_eq(sim.apply_command({"type": "drill", "on": true}), "", "drilling on Saturdays")
	while not Militia.is_drill_day(sim):
		sim.tick()
	for i in B.TICKS_PER_DAY / 2:
		sim.tick()
	var there := sim.settlers.filter(func(each: Settler) -> bool: return each.task == Settler.Task.DRILL)
	check(there.size() > 60, "who turns out: %d" % there.size())
	var before := Militia.average_skill(sim)
	for i in B.TICKS_PER_DAY:
		sim.tick()
	check(not sim.settlers.any(func(each: Settler) -> bool: return each.task == Settler.Task.DRILL), "they go back to work")
	check(Militia.average_skill(sim) > before, "they learn from it")
	check_eq(sim.workers_at(house.id).size(), 12, "the guard keep their place")


## It is worth building even before anyone attacks it again.
func test_a_wall_ends_the_first_war() -> void:
	var sim := _at_peace()
	sim.war.is_truce = false
	sim.war.snipes = W.SNIPES
	sim.war.next_snipe = sim.day() + 30
	_wall(sim)
	sim.apply_command({"type": "dev_finish", "id": 0})
	for i in (W.SUES_AFTER + 3) * B.TICKS_PER_DAY:
		sim.tick()
	check(sim.war.is_truce and sim.war.snipes == 0, "they come to terms once it is up")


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
	sim.copper = 200
	check_eq(sim.apply_command({"type": "make_peace", "in_corn": false}), "", "making peace")
	check_eq(sim.war.blood, 0, "what is owed")
	check(sim.neighbors.regard >= W.PEACE_REGARD, "what they think of the colony")


func test_marching_for_corn() -> void:
	for aim: Expedition.Aim in [Expedition.Aim.DEMAND, Expedition.Aim.SEIZE]:
		var won := 0
		for seed_value in 4:
			var sim := _at_peace(seed_value)
			check(War.march_problem(sim, 18) != "", "without a guardhouse")
			_guard(sim)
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
