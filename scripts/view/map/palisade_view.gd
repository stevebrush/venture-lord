extends Node3D
## The palisade, going up a post at a time, and where it would go while the player draws it.

const Building := preload("res://scripts/sim/building.gd")
const BuildingModels := preload("res://scripts/view/map/building_models.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Eye := preload("res://scripts/view/map/eye.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")
const Maker := preload("res://scripts/view/map/maker.gd")
const Palisade := preload("res://scripts/sim/palisade.gd")
const WarModels := preload("res://scripts/view/map/war_models.gd")
const WorldMap := preload("res://scripts/sim/world_map.gd")

const VARIANTS := 4
const SWINGS := 3.0  ## How fast the gates turn.
const LOADS_PER_LOG := 4.0

var _land: LandView
var _models: BuildingModels
var _parts: Dictionary[String, MultiMeshInstance3D] = {}
var _leaves: Array[MeshInstance3D] = []  ## Two for each gate.
var _lumber := MeshInstance3D.new()
var _logs := -1
var _shown := ""
var _shut := 0.0  ## How far the gates have swung to.
var _plan := MultiMeshInstance3D.new()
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
	var maker := Maker.new()
	WarModels.wall(maker, 1)
	_plan.multimesh = _many(maker)
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plan.material_override = _look
	_plan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plan.hide()
	add_child(_plan)
	add_child(_lumber)


func _many(maker: Maker) -> MultiMesh:
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _models.wood)
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.mesh = mesh
	return made


func show_state(sim: Colony, delta: float) -> void:
	var standing := Palisade.standing(sim)
	var made: Building = standing[0] if not standing.is_empty() else null
	var look := "" if made == null else "%d %d %s" % [made.id, Palisade.posts_up(made), made.dismantling]
	if look != _shown:
		_shown = look
		_raise(made)
	var is_shut := sim.war.battle != null and sim.war.battle.gates_shut
	_shut = move_toward(_shut, float(is_shut), delta * SWINGS)
	for i in _leaves.size():
		var open := 1.75 * (1.0 - _shut)
		_leaves[i].rotation.y = _leaves[i].get_meta("facing") + (-open if i % 2 == 0 else PI + open)
	var logs := 0 if made == null else mini(ceili(made.timber_unused() / LOADS_PER_LOG), 9)
	if logs != _logs:
		_logs = logs
		_lumber.mesh = _models.pile(true, false, logs) if logs > 0 else null
		if logs > 0:
			_lumber.position = _land.place(Vector2(made.gates[0]) - Vector2(Palisade.outward(made.ring, made.gates[0])) * 1.5)


## Which way a part of it faces, as a turn.
static func _turn(ring: Rect2i, cell: Vector2i) -> float:
	var out := Palisade.outward(ring, cell)
	return atan2(out.x, out.y)


func _raise(made: Building) -> void:
	var spots: Dictionary[String, Array] = {}
	for name in _parts:
		spots[name] = []
	for leaf in _leaves:
		leaf.queue_free()
	_leaves.clear()
	if made != null:
		var up := Palisade.posts_up(made)
		for i in made.posts.size():
			var cell := made.posts[i]
			var name := "trench"
			if i < up:
				name = "corner" if Palisade.is_corner(made.ring, cell) else "wall%d" % (absi(hash(cell)) % VARIANTS)
			spots[name].append(Transform3D(Basis(Vector3.UP, _turn(made.ring, cell)), _land.place(Vector2(cell))))
		for cell in made.gates:
			if up > 0:
				_hang_gate(made.ring, cell, spots["gate"], made.done and not made.dismantling)
	for name in _parts:
		_fill(_parts[name].multimesh, spots[name])


func _hang_gate(ring: Rect2i, cell: Vector2i, frames: Array, has_leaves: bool) -> void:
	var facing := _turn(ring, cell)
	var at := _land.place(Vector2(cell))
	frames.append(Transform3D(Basis(Vector3.UP, facing), at))
	if not has_leaves:
		return
	var maker := Maker.new()
	WarModels.gate_leaf(maker)
	var mesh := ArrayMesh.new()
	maker.finish(mesh, _models.wood)
	for side: float in [-1.0, 1.0]:
		var leaf := MeshInstance3D.new()
		leaf.mesh = mesh
		leaf.position = at + Basis(Vector3.UP, facing) * Vector3(side * 0.42, 0, 0)
		leaf.set_meta("facing", facing)
		add_child(leaf)
		_leaves.append(leaf)


static func _fill(many: MultiMesh, places: Array) -> void:
	many.instance_count = places.size()
	for i in places.size():
		many.set_instance_transform(i, places[i])


## Shows where it would go, or hides that again with null.
func show_plan(made: Building, color: Color) -> void:
	_plan.visible = made != null
	if made == null:
		_planned = ""
		return
	_look.albedo_color = color
	var look := "%s" % made.ring
	if look == _planned:
		return
	_planned = look
	_fill(_plan.multimesh, made.posts.map(func(cell: Vector2i) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, _turn(made.ring, cell)), _land.place(Vector2(cell)))
	))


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
