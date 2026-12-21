extends Node3D
## Everyone in the colony, each with a skeleton. They share one body and one set of
## movements. What they wear and carry is put on it.

const B := preload("res://scripts/sim/balance.gd")
const Colony := preload("res://scripts/sim/colony.gd")
const Defs := preload("res://scripts/sim/building_defs.gd")
const Houses := preload("houses.gd")
const Land := preload("land.gd")
const Maker := preload("maker.gd")
const Settler := preload("res://scripts/sim/settler.gd")

const TALL := 0.74  ## In tiles. The body below is made one unit tall.
const BLEND := 0.18  ## Seconds to go from one movement to another.
const TURNS := 9.0  ## How quickly they face a new way.
const STRIDES := 1.55  ## Steps of the walk for each tile, so feet don't slide.

const SKIN := Color(0.62, 0.37, 0.235)
const LINEN := Color(0.74, 0.69, 0.58)
const BREECHES := Color(0.125, 0.10, 0.078)
const HOSE := Color(0.34, 0.31, 0.255)
const LEATHER := Color(0.055, 0.038, 0.026)
const FELT := Color(0.040, 0.033, 0.030)
const IRON := Color(0.30, 0.31, 0.33)
const IDLE := [
	Color(0.34, 0.30, 0.22), Color(0.26, 0.24, 0.205), Color(0.29, 0.21, 0.13), Color(0.21, 0.235, 0.215), Color(0.38, 0.33, 0.255),
]
const WOODCUTTER := Color(0.33, 0.062, 0.040)
const BUILDER := Color(0.46, 0.265, 0.060)
const SICK := Color(0.55, 0.55, 0.42)

## Each bone, what it hangs from and where it is when standing. Left is +X, and
## they face +Z.
const BONES := {
	"Hips": ["", Vector3(0, 0.50, 0)],
	"Spine": ["Hips", Vector3(0, 0.56, 0)],
	"Head": ["Spine", Vector3(0, 0.815, 0)],
	"ArmL": ["Spine", Vector3(0.140, 0.765, 0)],
	"ForeL": ["ArmL", Vector3(0.160, 0.620, 0)],
	"ArmR": ["Spine", Vector3(-0.140, 0.765, 0)],
	"ForeR": ["ArmR", Vector3(-0.160, 0.620, 0)],
	"LegL": ["Hips", Vector3(0.062, 0.49, 0)],
	"ShinL": ["LegL", Vector3(0.066, 0.265, 0)],
	"LegR": ["Hips", Vector3(-0.062, 0.49, 0)],
	"ShinR": ["LegR", Vector3(-0.066, 0.265, 0)],
}


## One person as drawn.
class Figure:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var player := AnimationPlayer.new()
	var axe: Node3D
	var hammer: Node3D
	var load: MeshInstance3D
	var cloth := StandardMaterial3D.new()
	var before := Vector2.ZERO
	var good := -1


var _land: Land
var _body := ArrayMesh.new()
var _loads: Dictionary[int, ArrayMesh] = {}
var _axe := ArrayMesh.new()
var _hammer := ArrayMesh.new()
var _moves := AnimationLibrary.new()
var _figures: Dictionary[int, Figure] = {}


func setup(land: Land) -> void:
	_land = land
	_make_body()
	_make_tools()
	_make_moves()


func remember_positions(sim: Colony) -> void:
	for settler in sim.settlers:
		if _figures.has(settler.id):
			_figures[settler.id].before = settler.pos


## `between` is how far it is from the last tick to the next. `speed` is that of the
## game.
func show_state(sim: Colony, between: float, delta: float, speed: float) -> void:
	var there: Dictionary[int, bool] = {}
	for settler in sim.settlers:
		there[settler.id] = true
		if not _figures.has(settler.id):
			_figures[settler.id] = _new_figure(settler)
		_show(sim, settler, _figures[settler.id], between, delta, speed)
	for id: int in _figures.keys():
		if not there.has(id):
			_figures[id].root.queue_free()
			_figures.erase(id)


## Whoever is closest to a place on the screen, or null.
func near(sim: Colony, camera: Camera3D, at: Vector2, reach: float) -> Settler:
	var best: Settler = null
	for settler in sim.settlers:
		if not _figures.has(settler.id):
			continue
		var gap := at.distance_to(camera.unproject_position(middle_of(settler.id)))
		if gap < reach:
			best = settler
			reach = gap
	return best


func middle_of(id: int) -> Vector3:
	return _figures[id].root.position + Vector3.UP * TALL * 0.55 if _figures.has(id) else Vector3.ZERO


## For measuring what they cost.
func each_player(change: Callable) -> void:
	for figure: Figure in _figures.values():
		change.call(figure.player)


func each_body(change: Callable) -> void:
	for figure: Figure in _figures.values():
		change.call(figure.body)


func _show(sim: Colony, settler: Settler, figure: Figure, between: float, delta: float, speed: float) -> void:
	var at := figure.before.lerp(settler.pos, between)
	at += Vector2(settler.id * 7 % 15 - 7, settler.id * 5 % 13 - 6) * 0.018  # So that a crowd doesn't stack up.
	var way := settler.pos - figure.before
	var is_walking := way.length() > 0.001 and speed > 0.0
	figure.root.position = _land.place(at)
	var facing := figure.root.rotation.y
	if is_walking:
		facing = atan2(way.x, way.y)
	elif settler.is_working() or settler.meal > 0:
		var place := sim.building_by_id(settler.to_id)
		var middle := Vector2(settler.target)
		if settler.task != Settler.Task.CHOP and place != null:
			middle = Vector2(place.rect().position) + Vector2(place.rect().size - Vector2i.ONE) / 2.0
		facing = atan2(middle.x - at.x, middle.y - at.y)
	figure.root.rotation.y = lerp_angle(figure.root.rotation.y, facing, clampf(delta * TURNS * maxf(speed, 1.0), 0.0, 1.0))

	var is_loaded := settler.carrying != B.Good.NONE
	var move := "stand"
	var rate := 0.8 + settler.id % 7 * 0.07
	if settler.sick > 0 and not is_walking:
		move = "lie"
	elif is_walking:
		move = "carry" if is_loaded else "walk"
		rate = way.length() * B.TICKS_PER_DAY / 8.0 * STRIDES * speed
	elif settler.task == Settler.Task.CHOP and settler.is_working():
		move = "chop"
	elif settler.is_working():
		move = "hammer"
	figure.player.speed_scale = rate if speed > 0.0 else 0.0
	if figure.player.current_animation != move:
		figure.player.play(move, BLEND)

	var site := sim.building_by_id(settler.site)
	var color: Color = IDLE[settler.id % IDLE.size()]
	if settler.sick > 0:
		color = SICK
	elif site != null:
		color = WOODCUTTER if site.kind == Defs.LUMBER_CAMP else BUILDER
	figure.cloth.albedo_color = color.linear_to_srgb()  # Unlike those in the body, which are linear.
	figure.axe.visible = site != null and site.kind == Defs.LUMBER_CAMP and not is_loaded
	figure.hammer.visible = move == "hammer"
	if figure.good != settler.carrying:
		figure.good = settler.carrying
		figure.load.visible = is_loaded
		figure.load.mesh = _loads[B.Good.TIMBER if settler.carrying == B.Good.TIMBER else B.Good.FOOD]


func _new_figure(settler: Settler) -> Figure:
	var figure := Figure.new()
	figure.before = settler.pos
	var dice := hash(settler.id * 31 + 5)
	figure.root.scale = Vector3.ONE * TALL * (0.94 + dice % 100 * 0.0012)
	figure.root.rotation.y = dice % 628 * 0.01
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	for bone: String in BONES:
		var index := skeleton.add_bone(bone)
		var parent: String = BONES[bone][0]
		var rest: Vector3 = BONES[bone][1]
		if parent != "":
			skeleton.set_bone_parent(index, skeleton.find_bone(parent))
			rest -= BONES[parent][1]
		skeleton.set_bone_rest(index, Transform3D(Basis(), rest))
	skeleton.reset_bone_poses()
	figure.root.add_child(skeleton)
	figure.body.mesh = _body
	figure.body.skin = skeleton.create_skin_from_rest_transforms()
	figure.cloth.roughness = 1.0
	figure.body.set_surface_override_material(0, figure.cloth)
	skeleton.add_child(figure.body)
	figure.body.skeleton = NodePath("..")

	figure.axe = _hold(skeleton, _axe, "ForeR", Vector3(-0.005, -0.155, 0.02))
	figure.hammer = _hold(skeleton, _hammer, "ForeR", Vector3(-0.005, -0.155, 0.02))
	figure.load = _hold(skeleton, null, "Spine", Vector3(0, 0.20, 0.0))
	figure.root.add_child(figure.player)
	figure.player.add_animation_library("", _moves)
	add_child(figure.root)
	figure.player.play("stand")
	figure.player.seek(dice % 200 * 0.01)
	return figure


func _hold(skeleton: Skeleton3D, mesh: Mesh, bone: String, at: Vector3) -> MeshInstance3D:
	var hand := BoneAttachment3D.new()
	skeleton.add_child(hand)
	hand.bone_name = bone
	var thing := MeshInstance3D.new()
	thing.mesh = mesh
	thing.position = at
	thing.visible = false
	hand.add_child(thing)
	return thing


# --- The body ----------------------------------------------------------------


func _make_body() -> void:
	var names := BONES.keys()
	var cloth := Maker.new()
	var rest := Maker.new()
	var on := func(maker: Maker, bone: String) -> Maker:
		maker.bone = names.find(bone)
		return maker

	on.call(cloth, "Spine").tube([
		[0.50, 0.098, 0.075], [0.57, 0.100, 0.078], [0.67, 0.122, 0.088], [0.755, 0.128, 0.082], [0.80, 0.085, 0.062], [0.815, 0.045, 0.045],
	], 10, Color.WHITE)
	on.call(cloth, "Hips").tube([[0.425, 0.135, 0.108], [0.50, 0.112, 0.090], [0.56, 0.100, 0.078]], 10, Color.WHITE)
	on.call(rest, "Hips").tube([[0.535, 0.106, 0.084], [0.565, 0.106, 0.084]], 10, LEATHER)
	on.call(rest, "Spine").tube([[0.785, 0.088, 0.076], [0.808, 0.100, 0.088], [0.822, 0.058, 0.056]], 10, LINEN)
	for side: String in ["L", "R"]:
		var x := 1.0 if side == "L" else -1.0
		on.call(cloth, "Arm" + side).tube([
			[0.60, 0.036, 0.038, 0.160 * x], [0.68, 0.043, 0.046, 0.153 * x], [0.765, 0.044, 0.046, 0.138 * x], [0.795, 0.020, 0.024, 0.118 * x],
		], 7, Color.WHITE)
		on.call(cloth, "Fore" + side).tube([[0.495, 0.031, 0.033, 0.166 * x, 0.008], [0.635, 0.037, 0.039, 0.160 * x]], 7, Color.WHITE)
		on.call(rest, "Fore" + side).tube([[0.483, 0.037, 0.039, 0.166 * x, 0.008], [0.505, 0.034, 0.036, 0.166 * x, 0.008]], 7, LINEN)
		rest.tube([[0.430, 0.018, 0.022, 0.166 * x, 0.012], [0.455, 0.028, 0.033, 0.166 * x, 0.012], [0.487, 0.026, 0.028, 0.166 * x, 0.010]], 6, SKIN)
		on.call(rest, "Leg" + side).tube([
			[0.245, 0.046, 0.050, 0.066 * x], [0.33, 0.066, 0.070, 0.066 * x], [0.43, 0.070, 0.078, 0.060 * x], [0.50, 0.050, 0.060, 0.055 * x],
		], 8, BREECHES)
		on.call(rest, "Shin" + side).tube([[0.04, 0.028, 0.030, 0.068 * x], [0.17, 0.040, 0.043, 0.067 * x, -0.006], [0.27, 0.038, 0.040, 0.066 * x]], 7, HOSE)
		rest.box(Vector3(0.069 * x, 0.024, 0.026), Vector3(0.066, 0.048, 0.138), LEATHER)
	on.call(rest, "Head").tube([
		[0.80, 0.036, 0.036], [0.835, 0.044, 0.050, 0, 0.004], [0.875, 0.058, 0.064, 0, 0.004], [0.925, 0.060, 0.066], [0.965, 0.040, 0.045],
	], 9, SKIN)
	rest.tube([[0.835, 0.052, 0.040, 0, -0.026], [0.90, 0.066, 0.056, 0, -0.018], [0.95, 0.064, 0.064, 0, -0.008]], 9, Color(0.10, 0.058, 0.030))
	rest.box(Vector3(0, 0.880, 0.070), Vector3(0.016, 0.026, 0.022), SKIN * 0.95)
	rest.tube([[0.838, 0.030, 0.022, 0, 0.046], [0.862, 0.040, 0.028, 0, 0.046]], 7, Color(0.13, 0.075, 0.038))  # A beard.
	rest.tube([[0.932, 0.122, 0.130], [0.945, 0.126, 0.134]], 14, FELT)
	rest.tube([[0.944, 0.074, 0.080], [1.045, 0.056, 0.060], [1.055, 0.040, 0.044]], 11, FELT)
	rest.tube([[0.946, 0.077, 0.083], [0.966, 0.074, 0.079]], 11, Color(0.17, 0.115, 0.06))

	cloth.finish(_body, StandardMaterial3D.new())
	rest.finish(_body, _painted())


func _painted() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	return material


func _make_tools() -> void:
	var maker := Maker.new()
	# Held across the hand, so it points forward when the arm hangs down.
	maker.box(Vector3(0, 0, 0.17), Vector3(0.022, 0.026, 0.46), Houses.CUT_WOOD * 0.7)
	maker.box(Vector3(0, -0.045, 0.375), Vector3(0.018, 0.12, 0.075), IRON)
	maker.finish(_axe, _painted())
	maker.box(Vector3(0, 0, 0.07), Vector3(0.02, 0.022, 0.24), Houses.CUT_WOOD * 0.7)
	maker.box(Vector3(0, -0.012, 0.18), Vector3(0.045, 0.10, 0.045), IRON * 0.7)
	maker.finish(_hammer, _painted())
	var log := ArrayMesh.new()
	Houses._log(maker, Vector3(0.0, 0.10, 0.0), 1.15, 0.065)
	for i in maker.points.size():  # On the shoulder, pointing the way they go.
		var point := maker.points[i]
		maker.points[i] = Vector3(0.125 + point.z, point.y + 0.03, point.x)
		maker.normals[i] = Vector3(maker.normals[i].z, maker.normals[i].y, maker.normals[i].x)
	for i in range(0, maker.points.size(), 3):  # That turned every face inside out.
		var kept := maker.points[i]
		maker.points[i] = maker.points[i + 1]
		maker.points[i + 1] = kept
		var normal := maker.normals[i]
		maker.normals[i] = maker.normals[i + 1]
		maker.normals[i + 1] = normal
	maker.finish(log, _painted())
	_loads[B.Good.TIMBER] = log
	var barrel := ArrayMesh.new()
	Houses.barrel(maker, Vector3(0, -0.17, 0.22))
	maker.finish(barrel, _painted())
	_loads[B.Good.FOOD] = barrel


# --- Movements ---------------------------------------------------------------


func _make_moves() -> void:
	var legs := {
		"LegL": [0.55, 0.0, -0.55, 0.0, 0.55], "LegR": [-0.55, 0.0, 0.55, 0.0, -0.55],
		"ShinL": [0.15, 0.95, 0.10, 0.10, 0.15], "ShinR": [0.10, 0.10, 0.15, 0.95, 0.10],
	}
	var walk := legs.duplicate()
	walk.merge({
		"ArmL": [-0.45, 0.0, 0.45, 0.0, -0.45], "ArmR": [0.45, 0.0, -0.45, 0.0, 0.45],
		"ForeL": [-0.45, -0.25, -0.15, -0.25, -0.45], "ForeR": [-0.15, -0.25, -0.45, -0.25, -0.15],
		"Spine": [0.06, 0.04, 0.06, 0.04, 0.06],
	})
	_add_move("walk", 1.0, walk, [0.0, 0.022, 0.0, 0.022, 0.0])
	var carry := legs.duplicate()
	carry.merge({
		"ArmL": [-1.15, -1.10, -1.15, -1.10, -1.15], "ArmR": [-0.95, -0.90, -0.95, -0.90, -0.95],
		"ForeL": [-1.25, -1.25, -1.25, -1.25, -1.25], "ForeR": [-1.0, -1.0, -1.0, -1.0, -1.0],
		"Spine": [0.12, 0.10, 0.12, 0.10, 0.12],
	})
	_add_move("carry", 1.0, carry, [0.0, 0.016, 0.0, 0.016, 0.0])
	_add_move("stand", 4.0, {
		"Spine": [0.0, 0.025, 0.0], "Head": [0.0, -0.05, 0.0], "ArmL": [0.04, 0.09, 0.04], "ArmR": [0.05, 0.01, 0.05],
		"ForeL": [-0.18, -0.24, -0.18], "ForeR": [-0.24, -0.18, -0.24], "LegL": [0.05, 0.05, 0.05], "LegR": [-0.05, -0.05, -0.05],
		"ShinL": [0.0, 0.0, 0.0], "ShinR": [0.05, 0.05, 0.05],
	}, [0.0, -0.004, 0.0])
	# Up slowly over the shoulder, and down fast.
	_add_move("chop", 1.5, {
		"ArmL": [-0.9, -2.2, -2.7, -0.75, -0.9], "ArmR": [-0.9, -2.2, -2.7, -0.75, -0.9],
		"ForeL": [-0.35, -0.9, -1.1, -0.15, -0.35], "ForeR": [-0.35, -0.9, -1.1, -0.15, -0.35],
		"Spine": [0.35, -0.05, -0.15, 0.50, 0.35], "Head": [-0.1, 0.05, 0.1, -0.2, -0.1],
		"LegL": [-0.30, -0.18, -0.15, -0.35, -0.30], "LegR": [0.32, 0.25, 0.22, 0.36, 0.32],
		"ShinL": [0.32, 0.16, 0.12, 0.42, 0.32], "ShinR": [0.10, 0.05, 0.05, 0.12, 0.10],
	}, [-0.02, 0.0, 0.0, -0.035, -0.02], [0.0, 0.55, 0.95, 1.10, 1.5])
	_add_move("hammer", 0.8, {
		"ArmR": [-1.0, -1.9, -0.95, -1.0], "ForeR": [-0.5, -1.35, -0.3, -0.5], "ArmL": [-1.0, -1.0, -1.05, -1.0],
		"ForeL": [-0.7, -0.7, -0.65, -0.7], "Spine": [0.16, 0.08, 0.22, 0.16], "Head": [0.1, 0.1, 0.1, 0.1],
		"LegL": [-0.15, -0.15, -0.15, -0.15], "LegR": [0.18, 0.18, 0.18, 0.18], "ShinL": [0.15, 0.15, 0.15, 0.15], "ShinR": [0.05, 0.05, 0.05, 0.05],
	}, [0.0, 0.0, -0.01, 0.0], [0.0, 0.45, 0.58, 0.8])
	_add_move("lie", 4.0, {"Hips": [-1.5, -1.5], "ArmL": [0.0, 0.0], "ArmR": [-0.6, -0.6], "ForeR": [-1.4, -1.4]}, [-0.42, -0.42])


## `bends` is how far each bone is bent forward or back at each moment, and `lift`
## how much higher the hips are. The moments are evenly spaced unless given.
func _add_move(title: String, length: float, bends: Dictionary, lift: Array, moments: Array = []) -> void:
	var move := Animation.new()
	move.length = length
	move.loop_mode = Animation.LOOP_LINEAR
	for bone: String in bends:
		var track := move.add_track(Animation.TYPE_ROTATION_3D)
		move.track_set_path(track, NodePath("Skeleton:" + bone))
		move.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if moments.is_empty() else Animation.INTERPOLATION_LINEAR)
		for i in bends[bone].size():
			var when: float = moments[i] if moments else length * i / (bends[bone].size() - 1)
			move.rotation_track_insert_key(track, when, Quaternion(Vector3.RIGHT, bends[bone][i]))
	var hips := move.add_track(Animation.TYPE_POSITION_3D)
	move.track_set_path(hips, NodePath("Skeleton:Hips"))
	for i in lift.size():
		var when: float = moments[i] if moments else length * i / (lift.size() - 1)
		move.position_track_insert_key(hips, when, BONES["Hips"][1] + Vector3.UP * lift[i])
	_moves.add_animation(title, move)
