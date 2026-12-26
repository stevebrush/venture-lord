extends RefCounted
## The hundred armed men who come with the neighbors' leader when he first comes to see who has
## landed at Jamestown. They follow him out of the woods in a column, close in round the camp
## while he speaks, and go home after him. The sim only knows how many there are: see
## Neighbors.party_size(). The leader himself, and the two with him, are in people_view.gd.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Neighbors := preload("res://scripts/sim/neighbors.gd")
const PeopleView := preload("res://scripts/view/map/people_view.gd")
const Sight := preload("res://scripts/sim/sight.gd")
const Trading := preload("res://scripts/sim/trading.gd")

const ABREAST := 3
const FIRST_ROW := 1.6  ## Tiles behind their leader.
const ROWS := 0.62  ## Tiles from one to the next.
const LANES := 0.55
const STEP := 0.15  ## Tiles between the places kept of the way he came.
const JUMP := 3.0  ## Farther than this at once, and he wasn't walking.
const PACE := 2.4  ## Tiles a second, to surround the camp. The game stands still meanwhile.
const CATCHES_UP := 2.2  ## The same on the way home, for each second at normal speed.
const MADE_AT_ONCE := 5  ## So that the game doesn't stumble when they set out.
const LOOKS_EVERY := 20  ## Frames between asking whether anyone can see each man.
const RING := Vector2(5.0, 9.0)  ## The nearest they stand to the middle of the camp, as big as it is.
const FARTHEST := 22.0
const RANKS := 0.85  ## Tiles from one rank to the next, and from man to man.
const FROM_TENTS := 1.0


class Man:
	var figure: PeopleView.Figure
	var at := Vector2.ZERO
	var along := -1.0  ## How far he has come along the way his leader took. Less than 0 if not yet.
	var leaves := 0.0  ## Where he turns off it, for his place round the camp.
	var spot := Vector2.INF
	var is_seen := false
	var is_in_line := false  ## Whether he has caught up with the column, on the way home.


var men: Array[Man] = []
var _people: PeopleView
var _land: LandView
var _way := PackedVector2Array()  ## The way the leader has come, or gone since he turned for home.
var _ahead := 0.0  ## How far he is past the last of those places, so that nobody moves by jerks.
var _visit := Neighbors.Visit.AWAY
var _middle := Vector2.ZERO
var _frame := 0


func _init(people: PeopleView, land: LandView) -> void:
	_people = people
	_land = land


## Call after people_view.gd's. `tents` are those of the camp, by cell, and `between` is how
## far it is from the last tick to the next.
func show_state(sim: Colony, tents: Dictionary, between: float, delta: float, speed: float) -> void:
	var near := sim.neighbors
	var count := near.party_size() - _people.visitors.size() if near.is_about() else 0
	if count <= 0:
		_send_away()
		return
	for i in mini(MADE_AT_ONCE, count - men.size()):
		_add()
	_frame += 1
	# Not where he is drawn, as he isn't when nobody can see him.
	var before := _people.visitors[0].before
	var leader := before.lerp(near.pos, between) if before.distance_to(near.pos) < JUMP else near.pos
	if near.visit != _visit:
		_visit = near.visit
		if _visit == Neighbors.Visit.GOING:
			_way = PackedVector2Array([leader])
			for man in men:
				man.is_in_line = false
		elif _visit == Neighbors.Visit.HERE:
			_surround(sim, tents)
	if _way.is_empty() or _way[-1].distance_to(leader) > JUMP:
		_way = PackedVector2Array([leader])
	while _way[-1].distance_to(leader) >= STEP:
		_way.append(_way[-1].move_toward(leader, STEP))
	_ahead = _way[-1].distance_to(leader)
	for i in men.size():
		var man := men[i]
		var was := man.at
		if _visit == Neighbors.Visit.HERE:
			_close_in(man, i, delta)
		else:
			_follow(man, i, delta * speed)
		if (_frame + i) % LOOKS_EVERY == 0 or (_visit == Neighbors.Visit.HERE and not man.is_seen):
			man.is_seen = _visit == Neighbors.Visit.HERE or Sight.can_see(sim, Vector2i(man.at.round()))
		_draw(man, was, delta, speed)


func _add() -> void:
	var man := Man.new()
	man.figure = _people.new_figure(3000 + men.size(), _people.armed_body)
	man.figure.tools["bow"].visible = true
	man.figure.root.visible = false
	_people.others.append(man.figure)
	men.append(man)


func _send_away() -> void:
	_visit = Neighbors.Visit.AWAY
	_way.clear()
	for man in men:
		_people.others.erase(man.figure)
		man.figure.root.queue_free()
	men.clear()


# --- Where they go -----------------------------------------------------------


func _length() -> float:
	return (_way.size() - 1) * STEP + _ahead


## A place in the column, for whoever is this far along the way.
func _on_the_way(along: float, i: int) -> Vector2:
	var at := clampf(along / STEP, 0.0, _way.size() - 1)
	var from := _way[floori(at)]
	var to := _way[mini(floori(at) + 1, _way.size() - 1)]
	var ahead := _way[mini(floori(at) + 5, _way.size() - 1)] - _way[maxi(floori(at) - 5, 0)]
	return from.lerp(to, at - floorf(at)) + ahead.normalized().orthogonal() * (i % ABREAST - (ABREAST - 1) / 2.0) * LANES


## In the column. On the way home, each waits until those before him have gone.
func _follow(man: Man, i: int, time: float) -> void:
	var place := _length() - FIRST_ROW - i / ABREAST * ROWS
	if place < 0.0:
		return
	if _visit == Neighbors.Visit.COMING or man.is_in_line:
		man.along = place
		man.at = _on_the_way(place, i)
		return
	man.at = man.at.move_toward(_on_the_way(place, i), CATCHES_UP * time)
	if man.at.distance_to(_on_the_way(place, i)) < STEP:
		man.is_in_line = true


## Up the way the others came, and then to his place.
func _close_in(man: Man, i: int, delta: float) -> void:
	if man.along < man.leaves:
		man.along = minf(man.leaves, man.along + PACE * delta)
		if man.along >= 0.0:
			man.at = _on_the_way(man.along, i)
	else:
		man.at = man.at.move_toward(man.spot, PACE * delta)


## Gives each his place, in ranks round the outside of the camp.
func _surround(sim: Colony, tents: Dictionary) -> void:
	_middle = Rect2(Trading.meeting_place(sim).rect()).get_center() - Vector2.ONE / 2.0
	while men.size() < sim.neighbors.party_size() - _people.visitors.size():
		_add()
	var spots := places_round(sim, tents, _middle, men.size())
	var came_far := _length() > FIRST_ROW  # Otherwise the game was loaded when they were here already.
	for i in men.size():
		var man := men[i]
		man.spot = spots[i % spots.size()]
		man.leaves = 0.0
		if not came_far:
			man.along = 0.0
			man.at = man.spot
			continue
		man.along = _length() - FIRST_ROW - i / ABREAST * ROWS
		var best := INF
		for j in range(0, _way.size(), 3):
			var gap := _way[j].distance_squared_to(man.spot)
			if gap < best:
				best = gap
				man.leaves = j * STEP
		man.along = minf(man.along, man.leaves)


## Dry, open places round a camp, the nearest to it first, but outside its tents.
static func places_round(sim: Colony, tents: Dictionary, middle: Vector2, count: int) -> Array[Vector2]:
	var reach := RING.x
	for tent: Vector2i in tents:
		reach = maxf(reach, middle.distance_to(tent) + FROM_TENTS)
	reach = minf(reach, RING.y)
	var from := Vector2i(sim.neighbors.pos.round())
	var spots: Array[Vector2] = []
	while spots.size() < count and reach < FARTHEST:
		var around := int(TAU * reach / RANKS)
		for i in around:
			var spot := middle + Vector2.from_angle(TAU * i / around + reach) * reach
			if spots.size() < count and _is_open(sim, tents, spot) and sim.map.reachable(from, Vector2i(spot.round())):
				spots.append(spot)
		reach += RANKS
	return spots if not spots.is_empty() else ([sim.neighbors.pos] as Array[Vector2])


static func _is_open(sim: Colony, tents: Dictionary, spot: Vector2) -> bool:
	var cell := Vector2i(spot.round())
	if not sim.map.is_walkable(cell) or sim.map.is_water(cell) or sim.map.trees.has(cell):
		return false
	for x in range(-1, 2):
		for y in range(-1, 2):
			var beside := cell + Vector2i(x, y)
			if tents.has(beside) and spot.distance_to(beside) < FROM_TENTS:
				return false
	return true


func _draw(man: Man, was: Vector2, delta: float, speed: float) -> void:
	var figure := man.figure
	figure.root.visible = man.is_seen and man.along >= 0.0
	if not figure.root.visible:
		return
	var way := man.at - was
	var is_walking := way.length() > 0.001
	var facing := way if is_walking else (_middle - man.at if _visit == Neighbors.Visit.HERE else Vector2.ZERO)
	figure.root.position = _land.place(man.at)
	_people.look_for_hiders(figure)
	if facing != Vector2.ZERO:
		figure.root.rotation.y = lerp_angle(figure.root.rotation.y, atan2(facing.x, facing.y), clampf(delta * PeopleView.TURNS, 0.0, 1.0))
	if is_walking:
		_people.move(figure, "walk", minf(4.0, way.length() / maxf(delta, 0.001) * PeopleView.STRIDES))
	else:
		_people.move(figure, "stand", 0.9 if speed > 0.0 or _visit == Neighbors.Visit.HERE else 0.0)
