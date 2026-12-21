extends Node3D
## The trees, a few models repeated many times over. Each square of forest is drawn
## in one go for each kind of tree, so thousands cost little.

const Land := preload("land.gd")
const Shapes := preload("shapes.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const CHUNK := 16
const VARIANTS := 3
const TUFTS := 5  ## For each tile of open grass, at most.

var _land: Land
var _meshes: Array[Array] = []  ## For each kind of tree, its variants.
var _chunks: Dictionary[Vector2i, Array] = {}  ## The MultiMeshInstance3Ds in each.
var _shown: Dictionary[Vector2i, int] = {}  ## The trees drawn now.


func setup(land: Land) -> void:
	_land = land
	var leaves := _material(Shapes.leaf_picture(false))
	var needles := _material(Shapes.leaf_picture(true))
	for kind in WorldMap.TREE_KINDS + 1:
		var variants := []
		for i in VARIANTS:
			var dice := RandomNumberGenerator.new()
			dice.seed = kind * 100 + i
			match kind:
				0:
					variants.append(Shapes.broadleaf(dice, leaves, 1.0, Color(0.255, 0.345, 0.115)))
				1:
					variants.append(Shapes.pine(dice, needles))
				2:
					variants.append(Shapes.broadleaf(dice, leaves, 0.88, Color(0.355, 0.405, 0.145)))
				_:
					variants.append(Shapes.broadleaf(dice, leaves, 1.4, Color(0.215, 0.300, 0.105)))
		_meshes.append(variants)
	refresh()
	_add_tufts(leaves)


func count() -> int:
	return _shown.size()


## Draws again whichever parts of the forest have changed.
func refresh() -> void:
	var trees := _land.map.trees
	var stale: Dictionary[Vector2i, bool] = {}
	for cell in trees:
		if not _shown.has(cell):
			stale[cell / CHUNK] = true
	for cell in _shown:
		if not trees.has(cell):
			stale[cell / CHUNK] = true
	_shown = trees.duplicate()
	for chunk in stale:
		_draw_chunk(chunk)


func _draw_chunk(chunk: Vector2i) -> void:
	for old: Node in _chunks.get(chunk, []):
		old.queue_free()
	_chunks[chunk] = []
	var places: Dictionary[Vector2i, Array] = {}  # (kind, variant) to transforms.
	for cell in WorldMap.cells_in(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)):
		if not _shown.has(cell):
			continue
		var dice := hash(cell)
		var which := Vector2i(_shown[cell], dice % VARIANTS)
		var aside := Vector2((dice >> 4) % 100 - 50, (dice >> 11) % 100 - 50) * 0.005
		var size := 0.82 + (dice >> 18) % 100 * 0.0040
		var turned := Basis(Vector3.UP, (dice >> 8) % 628 * 0.01).scaled(Vector3(size, size * (0.92 + dice % 17 * 0.012), size))
		if not places.has(which):
			places[which] = []
		places[which].append(Transform3D(turned, _land.place(Vector2(cell) + aside)))
	for which in places:
		_chunks[chunk].append(_repeat(_meshes[which.x][which.y], places[which]))


func _repeat(mesh: Mesh, places: Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])
		var dice := hash(places[i].origin)
		many.set_instance_color(i, Color(
			0.88 + dice % 100 * 0.0026, 0.90 + (dice >> 7) % 100 * 0.0020, 0.85 + (dice >> 14) % 100 * 0.002
		))
	var drawn := MultiMeshInstance3D.new()
	drawn.multimesh = many
	add_child(drawn)
	return drawn


## Tufts of grass on open ground, reeds in the marsh and ferns in the hollows.
func _add_tufts(leaves: ShaderMaterial) -> void:
	var map := _land.map
	var kinds := {
		"grass": Shapes.tuft(leaves, 7, 0.17, Color(0.27, 0.31, 0.115)),
		"reeds": Shapes.tuft(leaves, 9, 0.38, Color(0.33, 0.32, 0.15)),
		"ferns": Shapes.tuft(leaves, 11, 0.26, Color(0.155, 0.31, 0.085)),
	}
	for chunk in WorldMap.cells_in(Rect2i(0, 0, WorldMap.SIZE / CHUNK, WorldMap.SIZE / CHUNK)):
		var places := {"grass": [], "reeds": [], "ferns": []}
		for cell in WorldMap.cells_in(Rect2i(chunk * CHUNK, Vector2i.ONE * CHUNK)):
			var kind := map.terrain_at(cell)
			if kind < WorldMap.Terrain.GRASS or (map.dark.has(cell) and hash(cell) % 3 > 0):
				continue
			var what := "reeds" if kind == WorldMap.Terrain.MARSH else ("ferns" if map.hollows.has(cell) else "grass")
			for i in TUFTS:
				var dice := hash(Vector3i(cell.x, cell.y, i))
				if dice % 100 > (75 if what != "reeds" else 45):
					continue
				var at := Vector2(cell) + Vector2((dice >> 5) % 100 - 50, (dice >> 13) % 100 - 50) * 0.01
				var size := 0.6 + (dice >> 20) % 100 * 0.008
				places[what].append(Transform3D(Basis(Vector3.UP, dice % 628 * 0.01).scaled(Vector3.ONE * size), _land.place(at)))
		for what: String in places:
			if not places[what].is_empty():
				var drawn := _repeat(kinds[what], places[what])
				drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _material(picture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("leaves.gdshader")
	material.set_shader_parameter("picture", picture)
	return material
