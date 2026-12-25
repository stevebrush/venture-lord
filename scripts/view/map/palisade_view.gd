extends Node3D
## The palisades, going up a post at a time, and where one would go while the player draws it.

const Building := preload("res://scripts/sim/building.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const Forts := preload("res://scripts/sim/forts.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const Tasks := preload("res://scripts/sim/tasks.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const VARIANTS := 4
const SWINGS := 3.0  ## How fast the gates turn.
const LOADS_PER_LOG := 4.0

var _land: LandView
var _models: BuildingModels
var _parts: Dictionary[String, MultiMeshInstance3D] = {}
var _leaves: Array[MeshInstance3D] = []  ## Two for each gate, which know their gate's "cell" and how far it is "shut".
var _leaf: ArrayMesh = null
var _piles: Dictionary[int, MeshInstance3D] = {}  ## Lumber waiting, by the wall's id.
var _piles_at: Dictionary[int, Vector2] = {}
var _shown := ""
var _plan := MultiMeshInstance3D.new()
var _plan_gates := MultiMeshInstance3D.new()
var _planned := ""
var _look := StandardMaterial3D.new()


func setup(land: LandView, models: BuildingModels) -> void:
	_land = land
	_models = models
	for name: String in ["wall0", "wall1", "wall2", "wall3", "corner", "gate", "trench"]:
		var maker := Maker.new()
		match name:
			"corner":
				WarModels.corner(maker)
			"gate":
				WarModels.gate_frame(maker)
			"trench":
				WarModels.trench(maker)
			_:
				WarModels.wall(maker, name.right(1).to_int())
		var part := MultiMeshInstance3D.new()
		part.multimesh = _many(maker)
		add_child(part)
		_parts[name] = part
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for part: MultiMeshInstance3D in [_plan, _plan_gates]:
		var maker := Maker.new()
		if part == _plan:
			WarModels.wall(maker, 1)
		else:
			WarModels.gate(maker)
		part.multimesh = _many(maker)
		part.material_override = _look
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.hide()
		add_child(part)


func _many(maker: Maker) -> MultiMesh:
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _models.wood)
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.mesh = mesh
	return made


func show_state(sim: Colony, delta: float) -> void:
	var look := ""
	for made in Palisade.standing(sim):
		look += "%d %d %s %s;" % [made.id, Palisade.posts_up(made), made.gates, made.dismantling]
	for site in sim.buildings:
		if site.kind == Defs.GATE:
			look += "%d %s;" % [site.id, site.progress() > 0.0]
	if look != _shown:
		_shown = look
		_raise(sim)
	var shut: Array[Vector2i] = []
	if sim.war.battle != null:
		shut = sim.war.battle.shut
	for leaf in _leaves:
		var swung: float = move_toward(leaf.get_meta("shut"), float(shut.has(leaf.get_meta("cell"))), delta * SWINGS)
		leaf.set_meta("shut", swung)
		var open := 1.75 * (1.0 - swung)
		leaf.rotation.y = leaf.get_meta("facing") + (-open if leaf.get_meta("side") < 0.0 else PI + open)
	_show_lumber(sim)


## What is still to be put up lies behind the wall.
func _show_lumber(sim: Colony) -> void:
	var there: Dictionary[int, bool] = {}
	for made in Palisade.standing(sim):
		var logs := mini(ceili(made.timber_unused() / LOADS_PER_LOG), 9)
		if logs == 0 or not _piles_at.has(made.id):
			continue
		there[made.id] = true
		if not _piles.has(made.id):
			_piles[made.id] = MeshInstance3D.new()
			_piles[made.id].position = _land.place(_piles_at[made.id])
			_piles[made.id].set_meta("logs", 0)
			add_child(_piles[made.id])
		if _piles[made.id].get_meta("logs") != logs:
			_piles[made.id].set_meta("logs", logs)
			_piles[made.id].mesh = _models.pile(true, false, logs)
	for id: int in _piles.keys():
		if not there.has(id):
			_piles[id].queue_free()
			_piles.erase(id)


## Which way is out at each part of a wall, as a unit across its line: away from the yard it goes
## round, or else from the camp.
static func ways_out(sim: Colony, made: Building, land: Forts.Lay) -> Dictionary[Vector2i, Vector2]:
	var found: Dictionary[Vector2i, Vector2] = {}
	for piece in Palisade.pieces(made.corners):
		var across := piece.along.orthogonal()
		var out := piece.at - Vector2(Tasks.gathering_cell(sim))
		for id in land.yards:
			if land.yards[id].posts.has(piece.cell):
				out = Vector2(land.yards[id].posts[piece.cell][1] - land.yards[id].posts[piece.cell][0])
		found[piece.cell] = across if across.dot(out) >= 0.0 else -across
	return found


## How a piece is set down: turned to face out, and as long as the line is through its cell.
func _set_down(piece: Palisade.Piece, out: Vector2) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.y)) * Basis.from_scale(Vector3(piece.long, 1, 1)), _land.place(piece.at))


func _raise(sim: Colony) -> void:
	var spots: Dictionary[String, Array] = {}
	for name in _parts:
		spots[name] = []
	var were_shut: Dictionary[Vector2i, float] = {}
	for leaf in _leaves:
		were_shut[leaf.get_meta("cell")] = leaf.get_meta("shut")
		leaf.queue_free()
	_leaves.clear()
	_piles_at.clear()
	var land := Forts.lay_with(sim, null)
	var all := Palisade.standing(sim)
	for made in all:
		var up := Palisade.posts_up(made)
		var outs := ways_out(sim, made, land)
		for piece in Palisade.pieces(made.corners):
			var place := made.posts.find(piece.cell)
			var at := _set_down(piece, outs[piece.cell])
			if place >= 0:
				var is_round := piece.is_corner or piece.is_end and all.any(func(other: Building) -> bool: return other != made and _touches(other, piece.cell))
				var name := "wall%d" % (absi(hash(piece.cell)) % VARIANTS)
				if place >= up:
					name = "trench"
				elif is_round:
					name = "corner"
					at.basis = Basis()
				spots[name].append(at)
				if place == made.posts.size() / 2:
					_piles_at[made.id] = piece.at - outs[piece.cell] * 1.5
				if sim.building_at(piece.cell) != null and sim.building_at(piece.cell).kind == Defs.GATE:
					spots["gate"].append(at)
			elif made.gates.has(piece.cell) and up > 0:
				spots["gate"].append(at)
				if made.done and not made.dismantling:
					_hang_leaves(piece, at, outs[piece.cell], were_shut.get(piece.cell, 0.0))
	for name in _parts:
		_fill(_parts[name].multimesh, spots[name])


## Whether another wall comes right up to a cell.
static func _touches(other: Building, cell: Vector2i) -> bool:
	return other.posts.any(func(post: Vector2i) -> bool: return maxi(absi(post.x - cell.x), absi(post.y - cell.y)) <= 1)


func _hang_leaves(piece: Palisade.Piece, at: Transform3D, out: Vector2, shut: float) -> void:
	if _leaf == null:
		var maker := Maker.new()
		WarModels.gate_leaf(maker)
		_leaf = ArrayMesh.new()
		maker.finish(_leaf, _models.wood)
	for side: float in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		leaf.mesh = _leaf
		leaf.position = at * Vector3(side * 0.42, 0, 0)
		leaf.scale.x = piece.long
		leaf.set_meta("facing", atan2(out.x, out.y))
		leaf.set_meta("side", side)
		leaf.set_meta("cell", piece.cell)
		leaf.set_meta("shut", shut)
		add_child(leaf)
		_leaves.append(leaf)


static func _fill(many: MultiMesh, places: Array) -> void:
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])


## Shows where it would go, or hides that again with null. `made` can be a wall that stands, with only
## the gate that would be hung in it.
func show_plan(sim: Colony, made: Building, color: Color) -> void:
	_plan.visible = made != null
	_plan_gates.visible = made != null
	if made == null:
		_planned = ""
		return
	_look.albedo_color = color
	var look := "%s %s %d" % [made.corners, made.gates, made.posts.size()]
	if look == _planned:
		return
	_planned = look
	var walls := []
	var gates := []
	var outs := ways_out(sim, made, Forts.lay_with(sim, made))
	for piece in Palisade.pieces(made.corners):
		if made.posts.has(piece.cell):
			walls.append(_set_down(piece, outs[piece.cell]))
		elif made.gates.has(piece.cell):
			gates.append(_set_down(piece, outs[piece.cell]))
	_fill(_plan.multimesh, walls)
	_fill(_plan_gates.multimesh, gates)


## Whether the wall is what someone sees at this place on the ground, or it hides that from
## them. `toward` is the way to the camera, along the ground.
static func is_at(made: Building, at: Vector2, toward: Vector2) -> bool:
	var far := WarModels.TALL / tan(deg_to_rad(Eye.PITCH)) if made.done else 0.0
	var step := 0.0
	while step <= far:
		var cell := Vector2i((at + toward * step).round())
		if made.posts.has(cell) or made.gates.has(cell):
			return true
		step += 0.4
	return false
