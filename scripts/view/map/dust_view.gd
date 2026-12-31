extends Node3D
## Dust that is thrown up round a new site as its pegs are driven in. It goes by the player's time, as the game's stands still while
## something is only marked out.

const LandView := preload("res://scripts/view/map/land_view.gd")

const LASTS := 1.1  ## Seconds.
const EACH_CELL := 10  ## Puffs along each cell of the edge.
const COLOR := Color(0.50, 0.40, 0.27)

var _puff := QuadMesh.new()


func _init() -> void:
	var spot := GradientTexture2D.new()
	spot.width = 32
	spot.height = 32
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(1.0, 0.5)
	spot.gradient = Gradient.new()
	spot.gradient.set_color(0, Color.WHITE)
	spot.gradient.set_color(1, Color(1, 1, 1, 0))
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.vertex_color_use_as_albedo = true
	haze.render_priority = 1  # After the sea, which would be drawn over it.
	haze.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	haze.albedo_texture = spot
	_puff.size = Vector2(0.5, 0.5)
	_puff.material = haze


## All round the edge of an area, and outwards.
func rise(rect: Rect2i, land: LandView) -> void:
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var half := Vector2(rect.size) / 2.0
	var middle := Vector2(rect.position) + half - Vector2(0.5, 0.5)
	for side in 4:
		var out := Vector2.RIGHT.rotated(side * PI / 2.0).round()
		var along := Vector2(-out.y, out.x)
		for i in roundi(absf(along.dot(half)) * 2.0) * EACH_CELL:
			var at := out * half + along * randf_range(-1.0, 1.0) * absf(along.dot(half))
			points.append(land.place(middle + at) + Vector3.UP * 0.06)
			ways.append(Vector3(out.x, randf_range(0.25, 0.9), out.y).normalized())
	var cloud := CPUParticles3D.new()
	cloud.mesh = _puff
	cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.amount = points.size()
	cloud.lifetime = LASTS
	cloud.one_shot = true
	cloud.explosiveness = 1.0
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	cloud.emission_points = points
	cloud.emission_normals = ways
	cloud.direction = Vector3.BACK  # Along each of the ways.
	cloud.spread = 14.0
	cloud.gravity = Vector3(0, -0.25, 0)
	cloud.initial_velocity_min = 0.5
	cloud.initial_velocity_max = 1.5
	cloud.damping_min = 1.2
	cloud.damping_max = 1.8
	var growing := Curve.new()
	growing.max_value = 3.0
	growing.add_point(Vector2(0.0, 0.5))
	growing.add_point(Vector2(0.3, 1.5))
	growing.add_point(Vector2(1.0, 2.3))
	cloud.scale_amount_curve = growing
	cloud.scale_amount_min = 0.6
	var fading := Gradient.new()
	fading.set_color(0, Color(COLOR, 0.42))
	fading.set_color(1, Color(COLOR, 0.0))
	cloud.color_ramp = fading
	add_child(cloud)
	cloud.emitting = true
	cloud.finished.connect(cloud.queue_free)
