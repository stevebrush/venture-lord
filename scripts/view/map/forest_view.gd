extends Node3D
## The trees, stumps and grass: a few models, repeated many times over. Each square of
## the map is drawn in one go for each kind of tree, so thousands cost little.

const LandView := preload("res://scripts/view/map/land_view.gd")
const TreeModels := preload("res://scripts/view/map/tree_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const CHUNK := 16  ## Cells along the side of each square.
const VARIANTS := 3
const BARE := WorldMap.TREE_KINDS + 1  ## Those that were girdled, after all the kinds of tree.
const TUFTS := 5  ## For each cell of open grass, at most.
const CLAIMED := 0.8  ## The same while a new camp is being placed, when there are no others to tell them from.
const HIDES_BEHIND := 6  ## Cells that a tree hides behind it.
const TAKEN := 0.35  ## How strongly trees that another camp has are marked.

var _land: LandView
var _leaves: ShaderMaterial
var _grass: ShaderMaterial
var _materials: Array[ShaderMaterial] = []
var _trees: Array[Array] = []  ## For each kind of tree, its variants.
var _stump: ArrayMesh
var _tufts: Dictionary[String, ArrayMesh] = {}
var _chunks: Dictionary[Vector2i, Array] = {}  ## What is drawn in each square.
var _tuft_chunks: Dictionary[Vector2i, Array] = {}
var _places: Dictionary[Vector2i, Array] = {}  ## Where a tree is: its MultiMesh, and which in it.
var _shown: Dictionary[Vector2i, int] = {}  ## The trees drawn now.
var _stumps: Dictionary[Vector2i, bool] = {}
var _girdled: Dictionary[Vector2i, bool] = {}
var _built_on: Dictionary[Vector2i, bool] = {}
var _parted: Dictionary[Vector2i, bool] = {}  ## See part_for().
var _shaken: Dictionary[Vector2i, float] = {}  ## How far each that is being cut leans just now, for its height.
var marked: Dictionary[Vector2i, float] = {}  ## How strongly, from 0 to 1.


func setup(land: LandView) -> void:
	_land = land
	_leaves = _material(TreeModels.leaf_picture(false))
	_leaves.set_shader_parameter("twigs", TreeModels.twig_picture())
	_grass = _material(null)
	_grass.set_shader_parameter("is_grass", true)
	var needles := _material(TreeModels.leaf_picture(true))
	needles.set_shader_parameter("is_evergreen", true)
	for kind in BARE + 1:
		var variants := []
		for i in VARIANTS:
			var dice := RandomNumberGenerator.new()
			dice.seed = kind * 100 + i
			match kind:
				0:
					variants.append(TreeModels.broadleaf(dice, _leaves, 1.0, Color(0.255, 0.345, 0.115)))
				1:
					variants.append(TreeModels.pine(dice, needles))
				BARE:
					variants.append(TreeModels.bare(dice, _leaves))
				2:
					variants.append(TreeModels.broadleaf(dice, _leaves, 0.88, Color(0.355, 0.405, 0.145)))
				_:
					variants.append(TreeModels.broadleaf(dice, _leaves, 1.4, Color(0.215, 0.300, 0.105)))
		_trees.append(variants)
	_stump = TreeModels.stump(_leaves)
	_tufts["grass"] = TreeModels.tuft(_grass, 7, 0.17, Color(0.27, 0.31, 0.115))
	_tufts["reeds"] = TreeModels.tuft(_grass, 9, 0.38, Color(0.33, 0.32, 0.15))
	_tufts["ferns"] = TreeModels.tuft(_grass, 11, 0.26, Color(0.155, 0.31, 0.085))
	for chunk in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE / CHUNK, WorldMap.SIZE / CHUNK)):
		_draw_tufts(chunk)


## Leaves out whatever grows where nobody has been. Otherwise treetops would stand out of
## the mist. `explored` has a dot for each cell.
func hide_unexplored(explored: Texture2D) -> void:
	for material in _materials:
		material.set_shader_parameter("explored", explored)
		material.set_shader_parameter("size", float(WorldMap.SIZE))


## Draws again whichever parts have changed. `built_on` is every cell under a building,
## where nothing grows.
func refresh(built_on: Dictionary[Vector2i, bool]) -> void:
	var map := _land.map
	var stale: Dictionary[Vector2i, bool] = {}
	_find_changes(map.trees, _shown, stale)
	_find_changes(map.stumps, _stumps, stale)
	_find_changes(map.girdled, _girdled, stale)
	_shown = map.trees.duplicate()
	_stumps = map.stumps.duplicate()
	_girdled = map.girdled.duplicate()
	for chunk in stale:
		_draw_chunk(chunk)
	stale.clear()
	_find_changes(built_on, _built_on, stale)
	_built_on = built_on
	for chunk in stale:
		_draw_tufts(chunk)


## Marks these trees, and no others.
func mark(cells: Dictionary[Vector2i, float]) -> void:
	var before := marked
	marked = cells
	for cell in before:
		if not cells.has(cell):
			_show_state(cell)
	for cell in cells:
		if before.get(cell, 0.0) != cells[cell]:
			_show_state(cell)


## Has the trees that hide a building that is chosen let the eye through, and no others. `toward` is the way to the camera.
func part_for(rect: Rect2i, toward: Vector2) -> void:
	var before := _parted
	_parted = {}
	if rect.has_area():
		for cell in WorldMap.cells_in(rect.grow(1)):
			for i in HIDES_BEHIND:
				var at := Vector2i((Vector2(cell) + toward * i).round())
				if _shown.has(at):
					_parted[at] = true
	for cell in before:
		if not _parted.has(cell):
			_show_state(cell)
	for cell in _parted:
		if not before.has(cell):
			_show_state(cell)


## Has these trees lean so far, and no others. Call each frame.
func shake(cells: Dictionary[Vector2i, float]) -> void:
	var before := _shaken
	_shaken = cells.duplicate()
	for cell in before:
		if not cells.has(cell):
			_show_state(cell)
	for cell in cells:
		_show_state(cell)


func top_of(cell: Vector2i) -> Vector3:
	return _land.place(Vector2(cell)) + Vector3.UP * 1.3


func _find_changes(now: Dictionary, before: Dictionary, stale: Dictionary[Vector2i, bool]) -> void:
	for cell: Vector2i in now:
		if not before.has(cell):
			stale[cell / CHUNK] = true
	for cell: Vector2i in before:
		if not now.has(cell):
			stale[cell / CHUNK] = true


func _show_state(cell: Vector2i) -> void:
	if _places.has(cell):
		_places[cell][0].set_instance_custom_data(_places[cell][1], _state_of(cell))


func _state_of(cell: Vector2i) -> Color:
	return Color(marked.get(cell, 0.0), float(_parted.has(cell)), _shaken.get(cell, 0.0), 0.0)


func _draw_chunk(chunk: Vector2i) -> void:
	for old: Node in _chunks.get(chunk, []):
		old.queue_free()
	_chunks[chunk] = []
	var cells: Dictionary[Vector2i, Array] = {}  # For each (kind, variant).
	var stumps := []
	for cell in WorldMap.cells_in(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)):
		_places.erase(cell)
		if _stumps.has(cell):
			stumps.append(Transform3D(Basis(Vector3.UP, absi(hash(cell)) % 628 * 0.01), _land.place(Vector2(cell))))
		if _shown.has(cell):
			var which := Vector2i(BARE if _girdled.has(cell) else _shown[cell], absi(hash(cell)) % VARIANTS)
			if not cells.has(which):
				cells[which] = []
			cells[which].append(cell)
	for which in cells:
		var spots := cells[which].map(_stands_at)
		var drawn := _repeat(_trees[which.x][which.y], spots, true)
		for i in cells[which].size():
			_places[cells[which][i]] = [drawn.multimesh, i]
			drawn.multimesh.set_instance_custom_data(i, _state_of(cells[which][i]))
		_chunks[chunk].append(drawn)
	if not stumps.is_empty():
		_chunks[chunk].append(_repeat(_stump, stumps))


## Each is turned, sized and moved a little, so that woods don't look planted in rows.
func _stands_at(cell: Vector2i) -> Transform3D:
	var dice := absi(hash(cell))
	var aside := Vector2((dice >> 4) % 100 - 50, (dice >> 11) % 100 - 50) * 0.005
	var size := 0.82 + (dice >> 18) % 100 * 0.0040
	var turned := Basis(Vector3.UP, (dice >> 8) % 628 * 0.01)
	return Transform3D(turned.scaled(Vector3(size, size * (0.92 + dice % 17 * 0.012), size)), _land.place(Vector2(cell) + aside))


func _repeat(mesh: Mesh, places: Array, has_state := false) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = has_state
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		var dice := absi(hash(places[i].origin))
		many.set_instance_color(i, Color(
			0.88 + dice % 100 * 0.0026, 0.90 + (dice >> 7) % 100 * 0.0020, 0.85 + (dice >> 14) % 100 * 0.002
		))
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = many
	add_child(drawn)
	return drawn


## Tufts of grass on open ground, reeds in the marsh and ferns in the hollows.
func _draw_tufts(chunk: Vector2i) -> void:
	for old: Node in _tuft_chunks.get(chunk, []):
		old.queue_free()
	_tuft_chunks[chunk] = []
	var map := _land.map
	var places := {"grass": [], "reeds": [], "ferns": []}
	for cell in WorldMap.cells_in(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)):
		var kind := map.terrain_at(cell)
		if kind < WorldMap.Terrain.GRASS or _built_on.has(cell) or cell == map.spring or map.rill.has(cell) or (map.dark.has(cell) and absi(hash(cell)) % 3 > 0):
			continue
		var what := "reeds" if kind == WorldMap.Terrain.MARSH else ("ferns" if map.hollows.has(cell) else "grass")
		for i in TUFTS:
			var dice := absi(hash(Vector3i(cell.x, cell.y, i)))
			if dice % 100 > (75 if what != "reeds" else 45):
				continue
			var at := Vector2(cell) + Vector2((dice >> 5) % 100 - 50, (dice >> 13) % 100 - 50) * 0.01
			var size := 0.6 + (dice >> 20) % 100 * 0.008
			places[what].append(Transform3D(Basis(Vector3.UP, dice % 628 * 0.01).scaled(Vector3.ONE * size), _land.place(at)))
	for what: String in places:
		if not places[what].is_empty():
			var drawn := _repeat(_tufts[what], places[what])
			drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tuft_chunks[chunk].append(drawn)


func _material(picture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/view/map/leaves.gdshader")
	material.set_shader_parameter("picture", picture)
	_materials.append(material)
	return material
