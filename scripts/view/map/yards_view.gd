extends Node3D
## The open ground round finished buildings: paths worn from door to door, and what people
## leave by their walls. It is only for looks. It takes no room, people walk through it,
## and it gives way to anything that is built or put down there.

const Building := preload("res://scripts/sim/building.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")
const YardModels := preload("res://scripts/view/map/yard_models.gd")

const Thing := YardModels.Thing

## What lies by each kind of building, and in which cell, from its middle before it is
## turned. Its front is toward y.
const THINGS := {
	Defs.STOREHOUSE: {Vector2(-2, 0.5): Thing.BARRELS, Vector2(-1, -1.5): Thing.CHESTS},
	Defs.BUNKHOUSE: {
		Vector2(-1.5, 1.5): Thing.WOODPILE, Vector2(0.5, 1.5): Thing.BENCH,
		Vector2(-2.5, 0.5): Thing.BLOCK, Vector2(-0.5, -1.5): Thing.WASHING,
	},
	Defs.HUT: {Vector2(-0.5, 1.5): Thing.WOODPILE, Vector2(-1.5, 0.5): Thing.BLOCK, Vector2(0.5, -1.5): Thing.WASHING},
	Defs.HOUSE: {Vector2(-0.5, 1.5): Thing.WASHING, Vector2(0.5, 1.5): Thing.CAT, Vector2(-1.5, 0.5): Thing.WOODPILE},
	Defs.KITCHEN: {Vector2(0, 1.5): Thing.TABLE, Vector2(2, -0.5): Thing.WOODPILE, Vector2(-1, -1.5): Thing.BLOCK},
	Defs.PUBLIC_HOUSE: {Vector2(-1, 1.5): Thing.TABLE, Vector2(0, 1.5): Thing.BENCH, Vector2(-2, 0.5): Thing.BARRELS, Vector2(0, -1.5): Thing.WOODPILE},
	Defs.SICK_HOUSE: {Vector2(-1, -1.5): Thing.WASHING, Vector2(1, -1.5): Thing.WASHING, Vector2(0, 1.5): Thing.BENCH},
	Defs.SICK_TENT: {Vector2(-1, -1.5): Thing.WASHING, Vector2(1, 1.5): Thing.BENCH},
	Defs.CHAPEL: {Vector2(-1, 1.5): Thing.BENCH, Vector2(1, 1.5): Thing.BENCH},
	Defs.WELL: {Vector2(1.5, 0.5): Thing.TROUGH},
	Defs.WATER_HOUSE: {Vector2(-1.5, 0): Thing.TROUGH},
	Defs.WATCH_HOUSE: {Vector2(0.5, -1.5): Thing.WOODPILE, Vector2(1.5, -0.5): Thing.BENCH},
	Defs.SMOKEHOUSE: {Vector2(-1.5, 0.5): Thing.BLOCK, Vector2(0.5, -1.5): Thing.BARRELS},
	Defs.TAR_KILN: {Vector2(-1.5, 0.5): Thing.WOODPILE, Vector2(-0.5, -1.5): Thing.WOODPILE},
	Defs.WORKSHOP: {Vector2(-2, 0.5): Thing.SAWHORSE, Vector2(-1, -1.5): Thing.WOODPILE, Vector2(1, -1.5): Thing.CHESTS},
	Defs.COOPERAGE: {Vector2(-1.5, 0.5): Thing.SAWHORSE, Vector2(1.5, -0.5): Thing.BARRELS, Vector2(-0.5, -1.5): Thing.WOODPILE},
	Defs.HUNTING_CAMP: {Vector2(-0.5, -1.5): Thing.WOODPILE},
	Defs.COOK_FIRE: {Vector2(0, -1.5): Thing.BENCH, Vector2(1, 1.5): Thing.BENCH, Vector2(-2, 0.5): Thing.WOODPILE},
	Defs.LUMBER_CAMP: {Vector2(1.5, 0.5): Thing.SAWHORSE, Vector2(-1.5, 0.5): Thing.BLOCK},
}
## The side the way in is on, before it is turned. The rest are open at the front.
const DOORS := {
	Defs.STOREHOUSE: Vector2(1, 0), Defs.BUNKHOUSE: Vector2(1, 0), Defs.HUT: Vector2(1, 0), Defs.HOUSE: Vector2(1, 0), Defs.SMOKEHOUSE: Vector2(1, 0),
	Defs.SICK_TENT: Vector2(1, 0), Defs.SICK_HOUSE: Vector2(1, 0), Defs.PUBLIC_HOUSE: Vector2(1, 0), Defs.WATCH_HOUSE: Vector2(1, 0), Defs.CHAPEL: Vector2(-1, 0), Defs.MEETING_HOUSE: Vector2(-1, 0), Defs.KITCHEN: Vector2(-1, 0),
}
const FARTHEST := 25  ## Cells from one building to the next that a path is worn between.
const HALF_WIDE := 0.30
const LIFT := 0.02  ## Off the ground, so that it shows.
const FADES := 0.6  ## Cells over which a path begins and ends.

var things: Dictionary[Vector2i, MeshInstance3D] = {}  ## By the cell each is in.
var trodden: Dictionary[Vector2i, bool] = {}  ## Cells that a path goes through.
var _land: LandView
var _models: YardModels
var _paths := MeshInstance3D.new()
var _worn: ShaderMaterial
var _seen_revision := -1
var _seen_buildings := 0


func setup(land: LandView, models: BuildingModels) -> void:
	_land = land
	_models = YardModels.new(models)
	_worn = models.bare.duplicate()
	_worn.set_shader_parameter("wear", 0.7)
	_paths.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_paths)


func show_state(sim: Colony) -> void:
	if sim.revision == _seen_revision:
		return
	_seen_revision = sim.revision
	var now := sim.map.road_changes + hash(sim.buildings.map(func(each: Building) -> Array: return [each.id, each.done]))
	if now != _seen_buildings:
		_seen_buildings = now
		_lay_out(sim)
	var covered: Dictionary[Vector2i, bool] = {}
	for key in sim.piles:
		covered[Vector2i(key.x, key.y)] = true
	for cell in things:
		things[cell].visible = not covered.has(cell)


func _lay_out(sim: Colony) -> void:
	for cell in things:
		things[cell].queue_free()
	things.clear()
	trodden.clear()
	var built_on: Dictionary[Vector2i, bool] = sim.map.roads.duplicate()
	for cell in sim.map.road_plan:
		built_on[cell] = true
	var finished: Array[Building] = []
	for building in sim.buildings:
		for cell in WorldMap.cells_in(building.rect()):
			built_on[cell] = true
		if building.done:
			finished.append(building)
	var ways: Array[PackedVector2Array] = []
	for i in range(1, finished.size()):
		ways.append_array(_way(sim, finished[i], finished.slice(0, i), built_on))
	_draw_paths(ways)
	for building in finished:
		_leave_things(sim, building, built_on)


## The cell beside a building that is closest to its way in, or (-1, -1) if there is no
## getting to it.
func _doorstep(sim: Colony, building: Building) -> Vector2i:
	var side: Vector2 = DOORS.get(building.kind, Vector2(0, 1))
	var size := Vector2(Defs.size_of(building.kind))
	var door := building.middle() + building.turned_round(side * (size + Vector2.ONE) / 2.0)
	var best := Vector2i(-1, -1)
	for cell in sim.map.cells_beside(building.rect()):
		if best.x < 0 or door.distance_squared_to(cell) < door.distance_squared_to(best):
			best = cell
	return best


## The path people wear from a building to the closest of those that were there before
## it, in pieces if there is something in the way, such as a ford.
func _way(sim: Colony, building: Building, others: Array[Building], built_on: Dictionary[Vector2i, bool]) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	var nearest: Building = others[0]
	for other in others:
		if building.middle().distance_squared_to(other.middle()) < building.middle().distance_squared_to(nearest.middle()):
			nearest = other
	var from := _doorstep(sim, building)
	var to := _doorstep(sim, nearest)
	if from.x < 0 or to.x < 0 or WorldMap.distance(from, to) > FARTHEST or not sim.map.reachable(from, to):
		return pieces
	var cells: Array[Vector2i] = [from]
	cells.append_array(sim.map.find_path(from, to))
	var piece := PackedVector2Array()
	for cell in cells:
		if built_on.has(cell) or sim.map.is_water(cell):
			pieces.append(piece)
			piece = PackedVector2Array()
		else:
			piece.append(Vector2(cell))
			trodden[cell] = true
	pieces.append(piece)
	return pieces.filter(func(each: PackedVector2Array) -> bool: return each.size() > 1)


## Puts each thing where it belongs, or if there is something there, somewhere else along
## the walls.
func _leave_things(sim: Colony, building: Building, built_on: Dictionary[Vector2i, bool]) -> void:
	var yard: Dictionary = THINGS.get(building.kind, {})
	for from_middle: Vector2 in yard:
		var best := Vector2i((building.middle() + building.turned_round(from_middle)).round())
		if not _has_room(sim, best, built_on):
			var others := sim.map.cells_beside(building.rect()).filter(func(cell: Vector2i) -> bool: return _has_room(sim, cell, built_on))
			if others.is_empty():
				return
			best = others[absi(hash(from_middle)) % others.size()]
		var rect := building.rect()
		var out := Vector2(1, 0) if best.x >= rect.end.x else Vector2(-1, 0)
		if best.x >= rect.position.x and best.x < rect.end.x:
			out = Vector2(0, 1) if best.y >= rect.end.y else Vector2(0, -1)
		var thing := MeshInstance3D.new()
		thing.mesh = _models.mesh_of(yard[from_middle])
		thing.position = _land.place(Vector2(best) - out * 0.12)
		thing.rotation.y = atan2(out.x, out.y) + (absi(hash(best)) % 5 - 2) * 0.03
		add_child(thing)
		things[best] = thing


func _has_room(sim: Colony, cell: Vector2i, built_on: Dictionary[Vector2i, bool]) -> bool:
	if built_on.has(cell) or trodden.has(cell) or things.has(cell) or not sim.map.is_walkable(cell):
		return false
	return not (sim.map.is_water(cell) or sim.map.slope_at(cell) > 0 or sim.map.trees.has(cell) or sim.map.stumps.has(cell))


## Ribbons laid over the ground.
func _draw_paths(ways: Array[PackedVector2Array]) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for way in ways:
		var line := _rounded(_rounded(way))
		var long := 0.0
		for i in range(1, line.size()):
			long += line[i].distance_to(line[i - 1])
		var gone := 0.0
		var before: Array[Vector3] = []
		var before_v := 0.0
		for i in line.size():
			var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			if i > 0:
				gone += line[i].distance_to(line[i - 1])
			var v := clampf(minf(gone, long - gone) / FADES, 0.0, 1.0) * 0.5
			var row: Array[Vector3] = []
			for part in 5:
				var across := (part - 2) / 2.0 * HALF_WIDE
				row.append(_land.place(line[i] + along.orthogonal() * across) + Vector3.UP * LIFT)
			for part in 4 if i > 0 else 0:
				var at := [before[part], before[part + 1], row[part + 1], row[part]]
				var uv := [Vector2(part / 4.0, before_v), Vector2((part + 1) / 4.0, before_v), Vector2((part + 1) / 4.0, v), Vector2(part / 4.0, v)]
				var order := [0, 1, 2, 0, 2, 3]
				if (at[2] - at[0]).cross(at[1] - at[0]).y < 0.0:
					order = [0, 2, 1, 0, 3, 2]
				for corner: int in order:
					points.append(at[corner])
					normals.append(Vector3.UP)
					uvs.append(uv[corner])
			before = row
			before_v = v
	_paths.mesh = null
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _worn)
	_paths.mesh = mesh


## A line with its corners cut off.
static func _rounded(line: PackedVector2Array) -> PackedVector2Array:
	var made := PackedVector2Array([line[0]])
	for i in line.size() - 1:
		made.append(line[i].lerp(line[i + 1], 0.25))
		made.append(line[i].lerp(line[i + 1], 0.75))
	made.append(line[-1])
	return made
