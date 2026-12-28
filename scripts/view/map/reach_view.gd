extends MeshInstance3D
## A ring on the ground showing how far a building reaches: the stores a watch house
## guards, where a chapel comforts, the woods a hunter's camp hunts, how far people come to a kitchen. It lies along the
## hills, a little dashed, so the ground shows through.

const LandView := preload("res://scripts/view/map/land_view.gd")

const COLOR := Color(1.0, 0.93, 0.70, 0.85)
const OTHERS := Color(0.98, 0.62, 0.30, 0.75)  ## For others of the same kind.
const FOOD := Color(0.62, 0.92, 0.42, 0.85)  ## Round cook fires and kitchens, as far as people come to eat.
const WATER := Color(0.45, 0.78, 1.0, 0.85)  ## Round a well.
const SEGMENTS := 120
const WIDE := 0.09  ## Cells.

var color := COLOR

var _land: LandView
var _shown := Vector3(-1, -1, -1)  ## The middle and radius it was last drawn for.
var _wide := 0.0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 60  # Like the outlines, over the mist.
	material.no_depth_test = true  # Trees don't hide it: hunters' camps stand in the woods.
	material_override = material
	visible = false


## `middle` is in cells, and `wide` how thick the line is, to either side.
func show_ring(middle: Vector2, radius: float, wide := WIDE) -> void:
	visible = true
	var wanted := Vector3(middle.x, middle.y, radius)
	if wanted == _shown and is_equal_approx(wide, _wide):
		return
	_shown = wanted
	_wide = wide
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	lines.surface_set_color(color)
	for i in SEGMENTS:
		if i % 4 == 3:  # A gap now and then.
			continue
		var a := Vector2.from_angle(TAU * i / SEGMENTS)
		var b := Vector2.from_angle(TAU * (i + 1) / SEGMENTS)
		var points: Array[Vector3] = []
		for way: Vector2 in [a, b]:
			for out: float in [radius - wide, radius + wide]:
				var at := middle + way * out
				points.append(Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + 0.06, at.y))
		for j: int in [0, 1, 3, 0, 3, 2]:
			lines.surface_add_vertex(points[j])
	lines.surface_end()
	mesh = lines


func hide_ring() -> void:
	visible = false
