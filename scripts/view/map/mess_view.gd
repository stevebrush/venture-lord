extends MultiMeshInstance3D
## What the sick have brought up, which lies on the ground for about three days, so that the player sees how
## things are. Only for show: the sim knows nothing of it.

const B := preload("res://scripts/sim/balance.gd")
const LandView := preload("res://scripts/view/map/land_view.gd")

const LASTS := 3 * B.TICKS_PER_DAY
const MOST := 240
const FRESH := Color(0.90, 0.85, 0.30)  ## Far yellower than any grass.
const DRY := Color(0.66, 0.57, 0.20)
const EDGE := Color(0.74, 0.70, 0.55)  ## Darker round the rim, so that it stands out on sand too.
const OFF_THE_GROUND := 0.022

var _land: LandView
var _spots: Array[Dictionary] = []  ## Each with "at", "turn", "size" and "since", the oldest first.
var _seen := -1


func setup(land: LandView) -> void:
	_land = land
	var made := MultiMesh.new()
	made.transform_format = MultiMesh.TRANSFORM_3D
	made.use_colors = true
	made.mesh = _splash()
	made.instance_count = MOST
	made.visible_instance_count = 0
	multimesh = made
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-10, -10, -10), Vector3(400, 60, 400))


## A puddle with an uneven edge, and drops round it.
static func _splash() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RIM: Array[float] = [1.0, 0.72, 0.95, 0.62, 0.88, 1.08, 0.70, 0.92, 0.66, 1.02, 0.78, 0.9]
	for blob: Array in [[Vector2.ZERO, 0.22], [Vector2(0.27, 0.09), 0.06], [Vector2(-0.15, 0.25), 0.07], [Vector2(0.08, -0.28), 0.05]]:
		for i in RIM.size():
			tool.set_normal(Vector3.UP)
			var one: Vector2 = blob[0] + Vector2.from_angle(TAU * i / RIM.size()) * RIM[i] * float(blob[1])
			var two: Vector2 = blob[0] + Vector2.from_angle(TAU * (i + 1) / RIM.size()) * RIM[(i + 1) % RIM.size()] * float(blob[1])
			for point: Vector2 in [blob[0], one, two]:
				tool.set_color(Color.WHITE if point == blob[0] else EDGE)
				tool.add_vertex(Vector3(point.x, 0, point.y))
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.35
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tool.set_material(material)
	return tool.commit()


func leave(at: Vector2, tick: int) -> void:
	_spots.append({"at": at, "turn": randf() * TAU, "size": randf_range(0.8, 1.25), "since": tick})
	if _spots.size() > MOST:
		_spots.pop_front()
	_seen = -1


func count() -> int:
	return _spots.size()


## Dries, and fades in its last day.
func show_state(tick: int) -> void:
	if _seen >= 0 and tick - _seen < 8 and tick >= _seen:
		return
	_seen = tick
	_spots = _spots.filter(func(each: Dictionary) -> bool: return tick >= each["since"] and tick - int(each["since"]) < LASTS)
	for i in _spots.size():
		var spot := _spots[i]
		var part := (tick - int(spot["since"])) / float(LASTS)
		var place := Transform3D(Basis(Vector3.UP, spot["turn"]).scaled(Vector3.ONE * float(spot["size"])), _land.place(spot["at"]) + Vector3.UP * OFF_THE_GROUND)
		multimesh.set_instance_transform(i, place)
		multimesh.set_instance_color(i, Color(FRESH.lerp(DRY, part), 0.95 * clampf((1.0 - part) * 3.0, 0.0, 1.0)))
	multimesh.visible_instance_count = _spots.size()
