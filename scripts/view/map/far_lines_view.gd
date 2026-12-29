extends MeshInstance3D
## On trial: thin red lines from where a place of work would go to the closest of whatever it would be too far from.

const LandView := preload("res://scripts/view/map/land_view.gd")

const COLOR := Color(0.95, 0.16, 0.10, 0.9)

var _land: LandView
var _shown := 0


func setup(land: LandView) -> void:
	_land = land
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


## From one point to each of the others, in cells. `wide` is how thick a line is.
func show_lines(from: Vector2, to: Array[Vector2], wide: float) -> void:
	visible = not to.is_empty()
	var now := hash([from, to, snappedf(wide, 0.01)])
	if not visible or now == _shown:
		return
	_shown = now
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = COLOR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = true  # Seen through trees.
	material.render_priority = 60
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for end in to:
		var side := (end - from).normalized().orthogonal() * wide / 2.0
		var steps := maxi(1, ceili(from.distance_to(end)))
		for i in steps:  # A cell at a time, to lie along the hills.
			var a := from.lerp(end, i / float(steps))
			var b := from.lerp(end, (i + 1) / float(steps))
			for at: Vector2 in [a - side, a + side, b + side, a - side, b + side, b - side]:
				lines.surface_add_vertex(Vector3(at.x, maxf(_land.height_at(at), LandView.SEA_LEVEL) + 0.06, at.y))
	lines.surface_end()
	mesh = lines
