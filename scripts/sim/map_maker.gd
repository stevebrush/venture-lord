extends RefCounted
## Makes the land: where the sea is, then marsh and woods, a river, hollows and dark earth,
## the neighbors' town, and hills last.
##
## All of it is made as if the ships landed on an eastern shore, so in here x runs out
## to sea and y along the shore. The finished map is turned to face the right way.

const B := preload("res://scripts/sim/balance.gd")
const DrawnLand := preload("res://scripts/sim/drawn_land.gd")
const Hills := preload("res://scripts/sim/hills.gd")
const Place := preload("res://scripts/sim/place.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const SEA := 18.0  ## About how wide the sea is, along the far edge.
const BAY := 9.0  ## How far the shore can wander either way.
const BEACH := 2.5  ## Tiles of sand.
## Behind that is marsh, about this deep, with fingers of dry ground running through
## it. The higher DRY_WAYS, up to 1, the fewer of them.
const MARSH_DEPTH := 4.5
const MARSH_WANDERS := 2.0
const DRY_WAYS := 0.24
const NEAREST_WAY := Vector2i(6, 11)  ## Rows from the landing place to one there always is.
const THICKEST_AT := 30.0  ## Woods stop getting thicker this far inland.
const LANDING_SIZE := 2
const NOWHERE := Vector2i(-1, -1)
const BEHIND_SHORE := 3.0  ## How far inland the landing place is.
const APART := 1000.0  ## Between the parts of the noise that each shore uses.

var _map: WorldMap
## For each shore, how far out it is at each point along it. The first is the one that
## ships land on, and the others follow it round clockwise.
var _shores: Dictionary[int, PackedFloat64Array] = {}
var _island: Dictionary[Vector2i, bool] = {}  ## The landing place's island, if it is on one.
var _drawn: DrawnLand  ## The land as drawn, for a place that isn't made up.
var _turns := 0  ## Quarter turns, at the end.


func make(map: WorldMap, rng: RandomNumberGenerator, place: Place) -> void:
	_map = map
	_island.clear()
	_drawn = null
	_turns = place.sea[0]
	if place.land != null:
		_drawn = DrawnLand.new()
		_drawn.draw(place.land, rng.seed)
		_drawn.write(_map, _turns)
		_map.rebuild_paths()
		_find_island()
		var dice := RandomNumberGenerator.new()
		dice.seed = rng.seed * 113 + 5
		_keep_wood_near(dice)
	else:
		_lay_out(rng, place)
		_choose_landing(place)
		_make_dry_way(rng.seed)
		_map.river.clear()
		_map.course.clear()
		_map.creek.clear()
		_open_glade(rng.seed)
		if place.has_river:
			_carve_river(rng.seed, place)
		_map.rebuild_paths()
		_ford_where_cut_off()
		_sink_islets()
	_make_hollows(rng.seed, place.picks_work)
	_make_dark_earth(rng.seed, place.picks_work)
	if _drawn == null:
		_settle_town(rng.seed, place)
	else:
		var dice := RandomNumberGenerator.new()
		dice.seed = rng.seed * 71 + 13
		_build_town(_map.town, dice)
	_make_spring(rng.seed, _drawn.spring(_turns) if _drawn != null else NOWHERE)
	Hills.new().raise(_map, rng.seed, behind, func(cell: Vector2i) -> bool:
		return _drawn == null or not _drawn.is_far_before_turning(cell, _turns))
	for cell: Vector2i in _map.trees.keys():
		if _map.slope_at(cell) >= B.STEEP:
			_map.trees.erase(cell)
	_run_from_spring()
	for i in place.sea[0]:
		_turn()
	if _drawn != null:
		_clear_for_fort(place.land)
	for house in _map.houses:
		for cell in WorldMap.cells_in(house):
			_map.solid[cell] = true
	_map.solid[_map.spring] = true
	_map.rebuild_paths()
	_open_town()


## The ground that is marked out for a fort is dry, level and has no trees on it. The map is turned as it should be by now.
func _clear_for_fort(land: GDScript) -> void:
	_map.fort.assign(land.FORT)
	var ring := PackedVector2Array()
	for corner in _map.fort:
		ring.append(Vector2(corner))
	ring = Geometry2D.offset_polygon(ring, land.FORT_ROOM)[0]
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if not Geometry2D.is_point_in_polygon(Vector2(cell), ring) or _map.is_water(cell):
			continue
		_map.trees.erase(cell)
		if _map.terrain_at(cell) == WorldMap.Terrain.MARSH:
			_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.GRASS
		for corner: Vector2i in [cell, cell + Vector2i.RIGHT, cell + Vector2i.DOWN, cell + Vector2i.ONE]:
			_map.steps[corner.y * (WorldMap.SIZE + 1) + corner.x] = 0


## How far behind the landing place somewhere is, or behind another shore if that is
## closer. On drawn land, how far from any water.
func behind(x: float, y: float) -> float:
	if _drawn != null:
		return _drawn.gap_before_turning(x, y, _turns)
	var least := _map.landing.x - x
	for side in _shores:
		if side > 0:
			least = minf(least, _inland(side, x, y) - BEHIND_SHORE)
	return least


## How far in from a shore somewhere is. Less than 0 is out at sea.
func _inland(side: int, x: float, y: float) -> float:
	match side:
		Place.Coast.EAST:
			return _shores[side][int(y)] - x
		Place.Coast.SOUTH:
			return _shores[side][int(x)] - y
		Place.Coast.WEST:
			return _shores[side][int(y)] - (WorldMap.SIZE - 1 - x)
	return _shores[side][int(x)] - (WorldMap.SIZE - 1 - y)


func _lay_out(rng: RandomNumberGenerator, place: Place) -> void:
	var coast := _noise(rng, 0.05)
	var forest := _noise(rng, 0.09)
	var wet := _noise(rng, 0.07)
	var glades := _noise(rng, 0.028)  # Deep woods and open country, on a large scale.
	_map.terrain.resize(WorldMap.SIZE * WorldMap.SIZE)
	_map.trees.clear()
	for each in place.sea:
		var side := posmod(each - place.sea[0], Place.Coast.size())
		_shores[side] = PackedFloat64Array()
		for along in WorldMap.SIZE + 1:
			_shores[side].append(WorldMap.SIZE - SEA + coast.get_noise_1d(along + side * APART) * BAY)

	for y in WorldMap.SIZE:
		for x in WorldMap.SIZE:
			var cell := Vector2i(x, y)
			var inland := INF
			var along := 0.0  # The closest shore.
			for side in _shores:
				var far := _inland(side, x, y)
				if far < inland:
					inland = far
					along = (y if side % 2 == 0 else x) + side * APART
			var kind := WorldMap.Terrain.GRASS
			if inland < -3.0:
				kind = WorldMap.Terrain.DEEP
			elif inland < 0.0:
				kind = WorldMap.Terrain.SHALLOW
			elif inland < BEACH:
				kind = WorldMap.Terrain.SAND
			elif inland < BEACH + MARSH_DEPTH + forest.get_noise_2d(along, 900.0) * MARSH_WANDERS:
				# Stretched towards the land, so that what is dry runs right across.
				if wet.get_noise_2d(along, 500.0 + inland * 0.4) < DRY_WAYS:
					kind = WorldMap.Terrain.MARSH
			elif wet.get_noise_2d(x, y) > 0.34:
				kind = WorldMap.Terrain.MARSH
			_map.terrain[WorldMap.index_of(cell)] = kind

			# Woods thicken inland, with clearings where the noise is low.
			var density := clampf(0.3 + minf(inland, THICKEST_AT) * 0.015 + (
				forest.get_noise_2d(x, y) * 0.8 + glades.get_noise_2d(x, y) * 1.5
			), 0.0, 0.92)
			if inland < 5.0:
				density *= 0.3
			var roll := rng.randf()
			var tree_kind := rng.randi_range(0, WorldMap.TREE_KINDS - 1)
			if kind == WorldMap.Terrain.GRASS and roll < density:
				_map.trees[cell] = tree_kind
			elif kind == WorldMap.Terrain.MARSH and roll < density * 0.25:
				_map.trees[cell] = tree_kind


## The ships put in halfway along the shore, on a strip of open beach.
func _choose_landing(place: Place) -> void:
	var middle := WorldMap.SIZE / 2
	_map.landing = Vector2i(int(_shores[0][middle] - BEHIND_SHORE), middle - 1)
	_map.start = _map.landing + Vector2i.LEFT
	_map.seaward = Vector2i.RIGHT
	for y in range(-3, 5):
		for x in range(-3, 5):
			var cell := _map.landing + Vector2i(x, y)
			_map.trees.erase(cell)
			if Rect2i(-1, -1, 4, 4).has_point(Vector2i(x, y)):
				_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.SAND
	if place.is_deep_ashore:
		for cell in WorldMap.cells_in(Rect2i(_map.landing - Vector2i(0, 7), Vector2i(12, 15))):
			if _map.terrain_at(cell) == WorldMap.Terrain.SHALLOW and _shores[0][cell.y] - cell.x < -0.8:
				_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.DEEP


## Makes sure there is one way through the marsh close to the landing place.
func _make_dry_way(seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 17 + 3
	var row := _map.landing.y + dice.randi_range(NEAREST_WAY.x, NEAREST_WAY.y) * (1 if dice.randf() < 0.5 else -1)
	for x in range(_map.landing.x - int(MARSH_DEPTH + MARSH_WANDERS) - 6, WorldMap.SIZE):
		row += dice.randi_range(-1, 1) if x % 3 == 0 else 0
		for y in range(row - 1, row + 2):
			if _map.terrain_at(Vector2i(x, y)) == WorldMap.Terrain.MARSH:
				_map.terrain[WorldMap.index_of(Vector2i(x, y))] = WorldMap.Terrain.GRASS


## Leaves some level, open ground behind the landing place, so that there is somewhere to
## begin building before any trees are cut.
func _open_glade(seed_value: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 113 + 5
	_map.glade = _map.landing + Vector2i(-B.GLADE_INLAND, dice.randi_range(-3, 3))
	for cell in WorldMap.cells_in(Rect2i(_map.glade, Vector2i.ONE).grow(int(B.GLADE) + 1)):
		if (cell - _map.glade).length() > B.GLADE + dice.randf_range(-1.2, 0.2) or _map.landing.x - cell.x < BEACH + 1.0:
			continue
		if _map.terrain_at(cell) == WorldMap.Terrain.MARSH and _map.landing.x - cell.x > MARSH_DEPTH:
			_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.GRASS
		if dice.randi_range(0, 99) >= B.GLADE_TREES:
			_map.trees.erase(cell)
	_keep_wood_near(dice)


## Where the country is bare anyway, there still has to be wood within reach.
func _keep_wood_near(dice: RandomNumberGenerator) -> void:
	var near := WorldMap.cells_in(Rect2i(_map.landing, Vector2i.ONE).grow(B.WOOD_WITHIN)).filter(func(cell: Vector2i) -> bool:
		return WorldMap.distance(cell, _map.landing) < B.WOOD_WITHIN and not _map.is_water(cell)
	)
	var standing := near.filter(func(cell: Vector2i) -> bool: return _map.trees.has(cell)).size()
	for attempt in 2000:
		if standing >= B.LEAST_TREES:
			break
		var cell: Vector2i = near[dice.randi_range(0, near.size() - 1)]
		if not _map.trees.has(cell) and not _map.in_glade(cell) and _map.terrain_at(cell) == WorldMap.Terrain.GRASS:
			_map.trees[cell] = dice.randi_range(0, WorldMap.TREE_KINDS - 1)
			standing += 1


## Cuts a river from the shore up into the country, wide and salt at the mouth, and narrow
## and fresh further up. It is at the height of the sea all the way, and the hills come down
## to it. People can wade it at the fords, so it cuts nothing off.
func _carve_river(seed_value: int, place: Place) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 97 + 29
	var side := 1 if dice.randf() < 0.5 else -1
	if place.mouth_side != 0:
		side = place.mouth_side
	var row := _map.landing.y + side * dice.randi_range(place.mouth_away.x, place.mouth_away.y)
	if _from_other_shores(_map.landing.x - 30, row) < B.RIVER_NEEDS:
		side = -side
		row = 2 * _map.landing.y - row
		if _from_other_shores(_map.landing.x - 30, row) < B.RIVER_NEEDS:
			return
	var bends := FastNoiseLite.new()
	bends.seed = dice.randi() & 0x7fffffff
	bends.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	bends.frequency = 0.017
	var fords_at := dice.randi_range(B.FIRST_FORD.x, B.FIRST_FORD.y)
	var mouth := int(_shores[0][row]) + 1
	var before := float(row)
	for up in mouth + 1:
		var x := mouth - up
		var drift := (bends.get_noise_1d(up) - bends.get_noise_1d(0)) * B.RIVER_BENDS * 2.0 * smoothstep(0.0, 30.0, up)
		var middle := row + drift
		var off := maxf(B.RIVER_KEEPS_OFF, (middle - _map.landing.y) * side)
		if up < 45:
			middle = _map.landing.y + side * off
		middle = clampf(middle, 4.0, WorldMap.SIZE - 5.0)
		middle = clampf(middle, before - 1.4, before + 1.4)
		var lean := middle - before
		before = middle
		var room := _from_other_shores(x, middle)
		if room < B.RIVER_NEEDS - 8.0:  # It rises here, short of the next shore.
			break
		var half := lerpf(B.RIVER_WIDE.y, B.RIVER_WIDE.x, exp(-up / B.RIVER_NARROWS)) + bends.get_noise_2d(up * 3.0, 70.0) * 0.5
		half += B.RIVER_MOUTH * exp(-up / 5.0)
		half *= clampf((room - B.RIVER_NEEDS + 9.0) / 9.0, 0.45, 1.0)
		half *= sqrt(1.0 + lean * lean)
		var is_ford := up >= fords_at and up < fords_at + B.FORD_WIDE
		if up == fords_at + B.FORD_WIDE:
			fords_at = up + dice.randi_range(B.FORDS_APART.x, B.FORDS_APART.y)
		_map.course.append(Vector2i(x, roundi(middle)))
		var banks := int(half) + 4
		for y in range(maxi(0, roundi(middle) - banks), mini(WorldMap.SIZE, roundi(middle) + banks + 1)):
			var cell := Vector2i(x, y)
			var out := absf(y - middle)
			if out <= half:
				if _map.is_water(cell) and not _map.river.has(cell):
					if out < half - 1.3:  # The channel runs on through the shallows of the sea.
						_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.DEEP
					continue
				var kind := WorldMap.Terrain.DEEP if out < half - 1.3 and half > 2.0 else WorldMap.Terrain.SHALLOW
				_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.FORD if is_ford else kind
				_map.river[cell] = up >= B.TIDE_REACHES
				_map.trees.erase(cell)
			elif up < B.TIDE_REACHES and not is_ford and _map.terrain_at(cell) == WorldMap.Terrain.GRASS:
				if out < half + 1.6 + bends.get_noise_2d(up * 4.0, y * 4.0) * 2.2:
					_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.MARSH
	for x in range(mouth, mini(mouth + 6, WorldMap.SIZE)):
		for y in range(row - 4, row + 5):
			if _map.is_sea(Vector2i(x, y)):
				_map.terrain[WorldMap.index_of(Vector2i(x, y))] = WorldMap.Terrain.DEEP
	_map.rebuild_paths()


## Wherever the river leaves land on the far side with no way to it, there is another ford,
## at the first place up from the mouth where it would make a way.
func _ford_where_cut_off() -> void:
	for attempt in 6:
		var stranded := WorldMap.cells_in(WorldMap.WHOLE).filter(func(cell: Vector2i) -> bool:
			return _map.is_walkable(cell) and not _map.reachable(_map.start, cell)
		)
		if stranded.size() < 40 or _map.course.is_empty():
			return
		for i in range(B.FIRST_FORD.x, _map.course.size()):
			var x := _map.course[i].x
			var column := range(WorldMap.SIZE).map(func(y: int) -> Vector2i: return Vector2i(x, y)).filter(func(cell: Vector2i) -> bool:
				return _map.river.has(cell) and absi(cell.y - _map.course[i].y) < 8
			)
			if column.is_empty():
				continue
			var low: Vector2i = column.min() + Vector2i.UP
			var high: Vector2i = column.max() + Vector2i.DOWN
			if _map.is_walkable(low) and _map.is_walkable(high) and _map.reachable(_map.start, low) != _map.reachable(_map.start, high):
				for cell: Vector2i in column:
					for wide in B.FORD_WIDE:
						var at := cell + Vector2i(-wide, 0)
						if _map.river.has(at):
							_map.terrain[WorldMap.index_of(at)] = WorldMap.Terrain.FORD
				_map.rebuild_paths()
				break


## How far in from the closest shore that ships don't land on.
func _from_other_shores(x: float, y: float) -> float:
	var least := INF
	for side in _shores:
		if side > 0:
			least = minf(least, _inland(side, x, clampf(y, 0.0, WorldMap.SIZE - 1.0)))
	return least


## Where two shores meet, bits of land can be left out at sea.
func _sink_islets() -> void:
	var is_changed := false
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		if _map.is_walkable(cell) and not _map.reachable(_map.start, cell):
			_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.SHALLOW
			_map.trees.erase(cell)
			for step in WorldMap.ORTHOGONAL:  # Or in a bend of the river.
				if _map.river.has(cell + step):
					_map.river[cell] = _map.river[cell + step]
			is_changed = true
	if is_changed:
		_map.rebuild_paths()


## Scatters the green hollows inland, the first of them not too far from the
## landing place. They have their own dice, so the rest of a map doesn't depend on
## them. Nothing but ferns grows in one.
func _make_hollows(seed_value: int, are_many: bool) -> void:
	var most := B.MANY_HOLLOWS if are_many else B.HOLLOWS  # Where people choose their own work, wells go by them: see water_table.gd.
	var apart := B.MANY_APART if are_many else B.HOLLOWS_APART
	# There are none on an island, and on drawn land creeks count as the shore.
	var is_far := are_many and _drawn == null
	var first := B.ISLAND_HOLLOW if not _island.is_empty() else B.FAR_HOLLOW if is_far else B.FIRST_HOLLOW
	var least_off := B.FAR_HOLLOW.x if is_far else B.FIRST_HOLLOW.x
	var least_inland := B.HOLLOW_INLAND.x if _drawn == null else B.DRAWN_INLAND
	_map.hollows.clear()
	_map.greens.clear()
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 31 + 7
	var middles: Array[Vector2i] = []
	for attempt in 4000:
		if middles.size() >= most:
			break
		var middle := _somewhere(dice, 3, first.y if middles.is_empty() else WorldMap.SIZE)
		var inland := behind(middle.x, middle.y)
		if inland < least_inland or inland > B.HOLLOW_INLAND.y:
			continue
		var gap := WorldMap.distance(middle, _map.landing)
		if middles.is_empty() and (gap < first.x or gap > first.y):
			continue
		if _island.has(middle) or gap < least_off or not _map.reachable(_map.landing - Vector2i(1, 0), middle):
			continue
		if middles.any(func(other: Vector2i) -> bool: return WorldMap.distance(middle, other) < apart):
			continue
		var cells: Array[Vector2i] = []
		for cell in WorldMap.cells_in(Rect2i(middle - Vector2i(3, 3), Vector2i(7, 7))):
			var edge := B.HOLLOW_SIZE + dice.randf_range(-0.3, 0.3)
			if Vector2(cell - middle).length() <= edge:
				cells.append(cell)
		if cells.any(func(cell: Vector2i) -> bool: return _map.terrain_at(cell) != WorldMap.Terrain.GRASS):
			continue
		middles.append(middle)
		for cell in cells:
			_map.hollows[cell] = true
			_map.trees.erase(cell)
		_map.greens.append(middle)


## The one place where water comes up by itself all the year round, a long way from the landing place. `drawn` says
## where, if the land is drawn. It has its own dice, too.
func _make_spring(seed_value: int, drawn: Vector2i) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 97 + 3
	var best := drawn
	var least := INF
	var tries := 0 if drawn != NOWHERE else 3000
	for attempt in tries:
		var middle := _somewhere(dice, 6, WorldMap.SIZE)
		var gap := WorldMap.distance(middle, _map.landing)
		var off := maxf(0.0, maxf(B.SPRING_AWAY.x - gap, gap - B.SPRING_AWAY.y))
		if off >= least or behind(middle.x, middle.y) < B.HOLLOW_INLAND.x or WorldMap.distance(middle, _map.town) < B.SPRING_FROM_TOWN:
			continue
		if _damp_round(middle).any(func(cell: Vector2i) -> bool: return _map.terrain_at(cell) != WorldMap.Terrain.GRASS or _map.dark.has(cell)):
			continue
		if not _map.reachable(_map.landing - Vector2i(1, 0), middle):
			continue
		best = middle
		least = off
		if off <= 0.0:
			break
	if best == NOWHERE:  # There is always a green hollow.
		best = _map.greens.back()
	_map.spring = best
	for middle: Vector2i in _map.greens.duplicate():
		if WorldMap.distance(middle, best) < B.SPRING_ALONE:
			_map.greens.erase(middle)
			for cell in WorldMap.cells_in(Rect2i(middle - Vector2i(3, 3), Vector2i(7, 7))):
				_map.hollows.erase(cell)
	for cell in _damp_round(best):
		_map.hollows[cell] = true
		_map.dark.erase(cell)
	for cell in WorldMap.cells_in(Rect2i(best, Vector2i.ONE).grow(B.SPRING_OPEN)):  # Open ground round it, so that it can be seen.
		if WorldMap.distance(cell, best) <= B.SPRING_OPEN:
			_map.trees.erase(cell)


func _damp_round(middle: Vector2i) -> Array[Vector2i]:
	return WorldMap.cells_in(Rect2i(middle - Vector2i(3, 3), Vector2i(7, 7))).filter(func(cell: Vector2i) -> bool:
		return Vector2(cell - middle).length() <= B.HOLLOW_SIZE)


## Lets its water run off to lower ground, once there are hills.
func _run_from_spring() -> void:
	_map.rebuild_paths()
	_map.rill.clear()
	var best := NOWHERE
	var least := INF
	for cell in WorldMap.cells_in(Rect2i(_map.spring, Vector2i.ONE).grow(B.RILL)):
		var gap := WorldMap.distance(cell, _map.spring)
		if gap < B.RILL - 1.5 or gap > B.RILL or not _map.in_bounds(cell) or not _map.is_walkable(cell) or not _map.reachable(_map.spring, cell):
			continue
		var high := _map.step_at(cell) + _map.slope_at(cell) + absi(hash(cell)) % 100 * 0.001
		if high < least:
			least = high
			best = cell
	if best == NOWHERE:
		return
	_map.rill = _map.find_path(_map.spring, best)
	if _map.rill.is_empty() or _map.rill[0] != _map.spring:
		_map.rill.push_front(_map.spring)
	for cell in _map.rill:
		_map.trees.erase(cell)


## Scatters the patches of dark earth inland, the first of them near the closest
## hollow, so that every map has a good place for a town. Someone has farmed each
## of them before, and left the middle of it open.
func _make_dark_earth(seed_value: int, picks_work: bool) -> void:
	_map.dark.clear()
	_map.fields.clear()
	if _map.hollows.is_empty():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 53 + 11
	var first := B.FAR_DARK if picks_work and _drawn == null else B.FIRST_DARK
	var spring: Vector2i = _map.hollows.keys()[0]  # The first made is the closest.
	var least_inland := B.DARK_INLAND.x if _drawn == null else B.DRAWN_INLAND
	var middles: Array[Vector2i] = []
	for attempt in 8000:
		if middles.size() >= B.DARK_PATCHES:
			break
		var reach := first.y if attempt < 4000 else first.y * 2
		var middle := _somewhere(dice, 6, reach if middles.is_empty() else WorldMap.SIZE)
		var inland := behind(middle.x, middle.y)
		if inland < least_inland or inland > B.DARK_INLAND.y:
			continue
		var gap := WorldMap.distance(middle, spring)
		var off := WorldMap.distance(middle, _map.landing)
		if _island.has(middle):
			continue
		if WorldMap.distance(middle, _map.glade) < B.GLADE + B.DARK_SIZE - 1.0:  # Oaks grow on it.
			continue
		# Where there is no room for it there, the first goes wherever it fits.
		var is_fussy := middles.is_empty() and attempt < 4000
		if off < first.x or (is_fussy and (off > first.y or gap > B.DARK_BY_HOLLOW)):
			continue
		if middles.any(func(other: Vector2i) -> bool: return WorldMap.distance(middle, other) < B.DARK_APART):
			continue
		var cells: Array[Vector2i] = []
		var spoiled := 0
		for cell in WorldMap.cells_in(Rect2i(middle - Vector2i(6, 6), Vector2i(13, 13))):
			if Vector2(cell - middle).length() > B.DARK_SIZE + dice.randf_range(-0.4, 0.4):
				continue
			if not _map.in_bounds(cell) or _map.terrain_at(cell) != WorldMap.Terrain.GRASS or _map.hollows.has(cell):
				spoiled += 1
			else:
				cells.append(cell)
		if spoiled > 8 or not _map.reachable(_map.landing - Vector2i(1, 0), middle):
			continue
		middles.append(middle)
		_map.fields.append(middle)
		var old_field := Rect2i(middle - B.OLD_FIELD / 2, B.OLD_FIELD)
		for cell in cells:
			_map.dark[cell] = true
			if dice.randi_range(0, 99) < B.OAKS and not old_field.has_point(cell):
				_map.trees[cell] = WorldMap.OAK
			else:
				_map.trees.erase(cell)


## Finds the neighbors a level clearing some days' walk from the landing place, and puts
## up their houses round the edge of it. Where there is no good place, it is the best there
## is, drained.
func _settle_town(seed_value: int, place: Place) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_value * 71 + 13
	var best := Vector2i(-1, -1)
	var least_spoiled := 1000
	var away := B.TOWN_FAR_AWAY if place.picks_work else place.town_away
	for attempt in 9000:
		# On a small island they may have to live closer to the sea, or to the landing place.
		if attempt == 4000 and least_spoiled < 100:  # Only marsh, which can be drained.
			break
		var slack := 0 if attempt < 4000 else attempt / 300
		var middle := _somewhere(dice, B.TOWN_SIZE + 3, away.y + slack)
		var gap := WorldMap.distance(middle, _map.landing)
		if gap < away.x - slack / 2 or gap > away.y + slack:
			continue
		if behind(middle.x, middle.y) < place.town_inland - slack / 2:
			continue
		if place.town_side != 0 and ((middle.y - _map.landing.y) * place.town_side < gap / 2 or behind(middle.x, middle.y) > place.town_inland * 2.0 + 4):
			continue
		if not _map.reachable(_map.start, middle) or _is_across_river(middle):
			continue
		var spoiled := 0
		for cell in WorldMap.cells_in(Rect2i(middle, Vector2i.ONE).grow(B.TOWN_SIZE + 1)):
			if _map.hollows.has(cell) or _map.dark.has(cell) or _map.is_water(cell):
				spoiled += 100
			spoiled += int(_map.terrain_at(cell) != WorldMap.Terrain.GRASS)
		if spoiled < least_spoiled:
			least_spoiled = spoiled
			best = middle
		if spoiled == 0:
			break
	_build_town(best, dice)


## Clears the ground for the town, and puts the houses up round the edge of it.
func _build_town(best: Vector2i, dice: RandomNumberGenerator) -> void:
	_map.town = best
	for cell in WorldMap.cells_in(Rect2i(best, Vector2i.ONE).grow(B.TOWN_SIZE + 1)):
		if _map.in_town(cell):
			_map.terrain[WorldMap.index_of(cell)] = WorldMap.Terrain.GRASS
			_map.trees.erase(cell)
			_map.hollows.erase(cell)
			_map.dark.erase(cell)
	_map.houses.clear()
	for i in B.HOUSES_IN_TOWN:
		var way := Vector2.from_angle(TAU * (i + dice.randf_range(-0.12, 0.12)) / B.HOUSES_IN_TOWN + 0.4)
		# They lie across the way to the middle, so that a doorway end is never far.
		var size := Vector2i(2, 3) if absf(way.x) > absf(way.y) else Vector2i(3, 2)
		var house := Rect2i(best + Vector2i((way * (B.TOWN_SIZE - 1.9)).round()) - size / 2, size)
		if not _map.houses.any(func(other: Rect2i) -> bool: return other.grow(1).intersects(house)):
			_map.houses.append(house)


## Whether the river lies between somewhere and the landing place. Its course has one cell
## for each step inland.
func _is_across_river(cell: Vector2i) -> bool:
	if _map.course.is_empty():
		return false
	var beside := _map.course[clampi(_map.course[0].x - cell.x, 0, _map.course.size() - 1)]
	return signi(cell.y - beside.y) == signi(_map.course[0].y - _map.landing.y)


## Takes away any house that shuts in a bit of ground, against a bluff or another house.
func _open_town() -> void:
	for cell in WorldMap.cells_in(Rect2i(_map.town, Vector2i.ONE).grow(B.TOWN_SIZE + 5)):
		while _map.is_walkable(cell) and not _map.reachable(_map.start, cell) and not _map.houses.is_empty():
			var closest := 0
			for i in _map.houses.size():
				if WorldMap.distance(cell, _map.houses[i].get_center()) < WorldMap.distance(cell, _map.houses[closest].get_center()):
					closest = i
			_map.unblock(_map.houses.pop_at(closest))


## Picks a cell no further than `reach` from the landing place, and with a margin round
## the edge of the map.
func _somewhere(dice: RandomNumberGenerator, margin: int, reach: int) -> Vector2i:
	var last := WorldMap.SIZE - 1 - margin
	return Vector2i(
		dice.randi_range(maxi(margin, _map.landing.x - reach), last),
		dice.randi_range(maxi(margin, _map.landing.y - reach), mini(last, _map.landing.y + reach))
	)


## Turns the whole map a quarter, clockwise.
func _turn() -> void:
	const LAST := WorldMap.SIZE - 1
	var turned := func(cell: Vector2i) -> Vector2i: return Vector2i(LAST - cell.y, cell.x)
	var terrain := _map.terrain.duplicate()
	for cell in WorldMap.cells_in(WorldMap.WHOLE):
		_map.terrain[WorldMap.index_of(turned.call(cell))] = terrain[WorldMap.index_of(cell)]
	const CORNERS := WorldMap.SIZE + 1
	var steps := _map.steps.duplicate()
	for y in CORNERS:
		for x in CORNERS:
			_map.steps[x * CORNERS + CORNERS - 1 - y] = steps[y * CORNERS + x]
	for cells: Dictionary in [_map.trees, _map.hollows, _map.dark, _map.river, _map.creek]:
		var before := cells.duplicate()
		cells.clear()
		for cell: Vector2i in before:
			cells[turned.call(cell)] = before[cell]
	# The corner of the landing place that was at the bottom left is now at the top left.
	_map.landing = turned.call(_map.landing + Vector2i(0, LANDING_SIZE - 1))
	_map.start = turned.call(_map.start)
	for cells: Array[Vector2i] in [_map.course, _map.fields, _map.greens, _map.rill]:
		for i in cells.size():
			cells[i] = turned.call(cells[i])
	_map.town = turned.call(_map.town)
	_map.spring = turned.call(_map.spring)
	for i in _map.houses.size():
		var house := _map.houses[i]
		var corner: Vector2i = turned.call(Vector2i(house.position.x, house.end.y - 1))
		_map.houses[i] = Rect2i(corner, Vector2i(house.size.y, house.size.x))
	_map.seaward = Vector2i(-_map.seaward.y, _map.seaward.x)


func _noise(rng: RandomNumberGenerator, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi() & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise


static func _noise_seeded(seed_value: int, frequency: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value & 0x7fffffff
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	return noise


## Whatever can be reached from the landing place without wading or swimming.
func _find_island() -> void:
	_island.clear()
	var queue: Array[Vector2i] = [_map.start]
	_island[_map.start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step in WorldMap.ORTHOGONAL:
			var next := cell + step
			if _map.in_bounds(next) and not _island.has(next) and not _map.is_water(next):
				_island[next] = true
				queue.append(next)
	if _island.size() > WorldMap.SIZE * WorldMap.SIZE / 4:  # It is the mainland.
		_island.clear()
